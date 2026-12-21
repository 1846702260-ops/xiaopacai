#import "AppDelegate.h"
#import "Runner-Swift.h"
#import <UserNotifications/UserNotifications.h>
#import "GeneratedPluginRegistrant.h"
#import <AVFoundation/AVFoundation.h>
#import <PhotosUI/PhotosUI.h>
#import <Photos/Photos.h>
#import <Security/Security.h>
#import <Speech/Speech.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
@interface AppDelegate () <NSURLSessionDataDelegate,
                           AVSpeechSynthesizerDelegate,
                           PHPickerViewControllerDelegate, UIDocumentPickerDelegate,
                           UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@property(nonatomic,copy) FlutterResult artworkCallback;
- (OSStatus)save:(NSDictionary *)entry;
@end
@implementation AppDelegate {
  FlutterMethodChannel *channel;
  NSURLSessionDataTask *task;
  NSURLSession *session;
  AVSpeechSynthesizer *speaker;
  AVAudioEngine *engine;
  SFSpeechRecognizer *recognizer;
  SFSpeechRecognitionTask *listening;
  NSUInteger generation;
  NSMutableData *buffer;
  NSMutableString *accumulated;
}

- (BOOL)application:(UIApplication *)app
    didFinishLaunchingWithOptions:(NSDictionary *)options {
  [GeneratedPluginRegistrant registerWithRegistry:self];
  FlutterViewController *vc =
      (FlutterViewController *)self.window.rootViewController;
  channel = [FlutterMethodChannel methodChannelWithName:@"pocket"
                                        binaryMessenger:vc.binaryMessenger];
  for (NSNotificationName name in @[NSProcessInfoPowerStateDidChangeNotification,
                                    NSProcessInfoThermalStateDidChangeNotification,
                                    UIApplicationDidBecomeActiveNotification]) {
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(powerChanged:) name:name object:nil];
  }
  __weak AppDelegate *weakSelf = self;
  [channel
      setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
#if TARGET_OS_SIMULATOR
        if ([call.method isEqual:@"testContainer"]) {
          result(NSHomeDirectory());
          return;
        }
#endif
        if ([call.method isEqual:@"legacyChats"]) {
          [PacaiCore importLegacy:call.arguments[@"id"] completion:^(NSDictionary *rows){ result(rows); }];
          return;
        }
        if ([call.method isEqual:@"deadline"]) {
          result([PacaiCore deadline:call.arguments]);return;
        }
        if ([call.method isEqual:@"parseReply"]) {
          result([PacaiCore parseReply:call.arguments]);return;
        }
        if ([call.method isEqual:@"recents"]) {
          [weakSelf recentMedia:result request:[call.arguments[@"request"] boolValue]];
          return;
        }
        if ([call.method isEqual:@"saveProfile"]) {
          NSMutableDictionary *row = [call.arguments mutableCopy];
          row[@"action"] = @"save";
          OSStatus status = [weakSelf save:row];
          if (status == errSecSuccess) {
            result(@"ok");
          } else if (status == errSecMissingEntitlement) {
            result(@"签名未授予钥匙串权限，请检查签名团队与应用标识后重新签名");
          } else if (status == errSecInteractionNotAllowed) {
            result(@"请解锁设备后重新保存");
          } else {
            result([NSString stringWithFormat:@"钥匙串写入失败 (%d)，请检查签名或移除不用的连接", (int)status]);
          }
          return;
        }
        if ([call.method isEqual:@"artwork"]) {
          if (weakSelf.artworkCallback) { result(nil); return; }
          weakSelf.artworkCallback=result;
          [weakSelf handle:@{@"action":@"artwork"}];
          return;
        }
        if ([call.method isEqual:@"daily"]) {
          UNUserNotificationCenter *center=UNUserNotificationCenter.currentNotificationCenter;
          NSInteger minute=[call.arguments integerValue];
          NSString *key=@"pacai.daily";
          if (minute<0) {
            [center removePendingNotificationRequestsWithIdentifiers:@[key]];
            result(@YES); return;
          }
          [center requestAuthorizationWithOptions:UNAuthorizationOptionAlert|UNAuthorizationOptionSound
            completionHandler:^(BOOL granted,NSError *error){
              if(!granted){dispatch_async(dispatch_get_main_queue(),^{result(@NO);});return;}
              NSDateComponents *date=[NSDateComponents new];date.hour=minute/60;date.minute=minute%60;
              UNMutableNotificationContent *content=[UNMutableNotificationContent new];
              content.title=@"小趴菜";content.body=@"今天过得怎么样？来聊聊你的目标和新想法吧。";
              UNNotificationRequest *request=[UNNotificationRequest requestWithIdentifier:key content:content trigger:[UNCalendarNotificationTrigger triggerWithDateMatchingComponents:date repeats:YES]];
              [center addNotificationRequest:request withCompletionHandler:^(NSError *err){
                dispatch_async(dispatch_get_main_queue(),^{result(@(err==nil));});
              }];
            }];
          return;
        }
        if ([call.method isEqual:@"share"]) {
          UIActivityViewController *vc = [[UIActivityViewController alloc]
              initWithActivityItems:@[ call.arguments ]
              applicationActivities:nil];
          [weakSelf.window.rootViewController presentViewController:vc
                                                           animated:YES
                                                         completion:nil];
          result(nil);
          return;
        }
        if ([call.method isEqual:@"profileKey"]) {
          for (NSDictionary *row in weakSelf.profiles) {
            if ([row[@"id"] isEqual:call.arguments[@"id"]] &&
                [row[@"url"] isEqual:call.arguments[@"url"]] &&
                [row[@"mode"] isEqual:call.arguments[@"mode"]]) {
              result(row[@"key"]);
              return;
            }
          }
          result(nil);
          return;
        }
        [weakSelf handle:call.arguments];
        result(nil);
      }];
  speaker = [AVSpeechSynthesizer new];
  speaker.delegate = self;
  session =
      [NSURLSession sessionWithConfiguration:NSURLSessionConfiguration
                                                 .ephemeralSessionConfiguration
                                    delegate:self
                               delegateQueue:NSOperationQueue.mainQueue];
  return [super application:app didFinishLaunchingWithOptions:options];
}
- (NSString *)path {
  return [NSSearchPathForDirectoriesInDomains(NSLibraryDirectory,
                                              NSUserDomainMask, YES)
              .firstObject stringByAppendingPathComponent:@"pacai-v2.json"];
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
  NSURL *url = urls.firstObject;
  if (!url) return;
  NSNumber *size;
  if (![url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] || size.unsignedLongLongValue > 65536) {
    [self emit:@"notice" value:@"请选择不超过 64 KB 的文本文件"];
    return;
  }
  NSString *text = [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil];
  if (!text.length) {
    [self emit:@"notice" value:@"未读到文字，请选择 UTF-8 文件"];
    return;
  }
  [self emit:@"file" value:[NSString stringWithFormat:@"%@\n%@", url.lastPathComponent, text]];
}
- (void)sendImage:(UIImage *)img {
  if (!img || !img.size.width || !img.size.height) {
    [self emit:@"notice" value:@"图片读取失败"];
    return;
  }
  CGSize size = img.size;
  CGFloat scale = MIN(1, 1024 / MAX(size.width, size.height));
  size = CGSizeMake(size.width * scale, size.height * scale);
  UIGraphicsImageRendererFormat *format =
      [UIGraphicsImageRendererFormat defaultFormat];
  format.scale = 1;
  UIGraphicsImageRenderer *renderer =
      [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
  NSData *data = [renderer
      JPEGDataWithCompressionQuality:.76
                             actions:^(
                                 UIGraphicsImageRendererContext *ctx) {
                               [img drawInRect:(CGRect){CGPointZero,
                                                        size}];
                             }];
  [self emit:@"photo" value:[data base64EncodedStringWithOptions:0]];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
  [picker dismissViewControllerAnimated:YES completion:nil];
}
- (void)imagePickerController:(UIImagePickerController *)picker
    didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey,id> *)info {
  [picker dismissViewControllerAnimated:YES completion:nil];
  UIImage *image = info[UIImagePickerControllerOriginalImage];
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
    [self sendImage:image];
  });
}
- (void)recentMedia:(FlutterResult)result request:(BOOL)request {
  PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
  if (status == PHAuthorizationStatusNotDetermined && request) {
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite handler:^(PHAuthorizationStatus value) {
      dispatch_async(dispatch_get_main_queue(), ^{ [self recentMedia:result request:NO]; });
    }];
    return;
  }
  if (status == PHAuthorizationStatusNotDetermined) {
    result(@[@{@"prompt":@YES}]);
    return;
  }
  if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
    result(@[]);
    return;
  }
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0), ^{
    PHFetchOptions *options = [PHFetchOptions new];
    options.fetchLimit = 16;
    options.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
    options.predicate = [NSPredicate predicateWithFormat:@"mediaType == %d OR mediaType == %d", (int)PHAssetMediaTypeImage, (int)PHAssetMediaTypeVideo];
    PHImageRequestOptions *thumb = [PHImageRequestOptions new];
    thumb.synchronous = YES;
    thumb.deliveryMode = PHImageRequestOptionsDeliveryModeFastFormat;
    thumb.resizeMode = PHImageRequestOptionsResizeModeFast;
    NSMutableArray *rows = [NSMutableArray array];
    for (PHAsset *asset in [PHAsset fetchAssetsWithOptions:options]) {
      @autoreleasepool {
        [PHImageManager.defaultManager requestImageForAsset:asset targetSize:CGSizeMake(200,200)
          contentMode:PHImageContentModeAspectFill options:thumb resultHandler:^(UIImage *img, NSDictionary *info) {
            NSData *bytes = img ? UIImageJPEGRepresentation(img,.74) : nil;
            if (bytes) [rows addObject:@{@"id":asset.localIdentifier,@"thumb": [FlutterStandardTypedData typedDataWithBytes:bytes],@"duration":@(ceil(asset.duration))}];
          }];
      }
    }
    dispatch_async(dispatch_get_main_queue(), ^{ result(rows); });
  });
}
- (void)videoPreview:(AVAsset *)asset {
  if (!asset) {
    [self emit:@"notice" value:@"无法读取视频，请先下载到本机"];
    return;
  }
  double seconds = CMTimeGetSeconds(asset.duration);
  if (!isfinite(seconds) || seconds <= 0) {
    [self emit:@"notice" value:@"无法读取视频时长，请换一个视频"];
    return;
  }
  AVAssetImageGenerator *generator = [AVAssetImageGenerator assetImageGeneratorWithAsset:asset];
  generator.appliesPreferredTrackTransform = YES;
  generator.maximumSize = CGSizeMake(512, 512);
  generator.requestedTimeToleranceBefore = generator.requestedTimeToleranceAfter =
      CMTimeMakeWithSeconds(MIN(.12, seconds / 16), 600);
  NSMutableArray<UIImage *> *frames = [NSMutableArray array];
  for (int i=0; i<4; i++) {
    CMTime time = CMTimeMakeWithSeconds(seconds * (i+.5) / 4, 600);
    CGImageRef frame = [generator copyCGImageAtTime:time actualTime:NULL error:nil];
    if (!frame) {
      [self emit:@"notice" value:@"视频取帧失败，请换一个视频"];
      return;
    }
    [frames addObject:[UIImage imageWithCGImage:frame]];
    CGImageRelease(frame);
  }
  CGSize cell = frames.firstObject.size;
  UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
  format.scale = 1;
  UIGraphicsImageRenderer *grid = [[UIGraphicsImageRenderer alloc]
      initWithSize:CGSizeMake(cell.width*2,cell.height*2) format:format];
  [self sendImage:[grid imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
    for (int i=0; i<4; i++) {
      [frames[i] drawInRect:CGRectMake((i%2)*cell.width,(i/2)*cell.height,cell.width,cell.height)];
    }
  }]];
}
- (void)loadPhotos:(NSArray<PHPickerResult *> *)results index:(NSUInteger)index {
  if (index >= results.count) return;
  [results[index].itemProvider loadObjectOfClass:UIImage.class completionHandler:^(id image, NSError *error) {
    [self sendImage:image];
    [self loadPhotos:results index:index + 1];
  }];
}
- (void)picker:(PHPickerViewController *)picker
    didFinishPicking:(NSArray<PHPickerResult *> *)results {
  [picker dismissViewControllerAnimated:YES completion:nil];
  if ([picker.restorationIdentifier isEqual:@"pacai.artwork"]) {
    FlutterResult callback=self.artworkCallback;
    self.artworkCallback=nil;
    if(!callback)return;
    if(!results.count){callback(nil);return;}
    [results.firstObject.itemProvider loadObjectOfClass:UIImage.class completionHandler:^(id image,NSError *error){
      UIImage *img=image;
      if(!img || !img.size.width || !img.size.height){dispatch_async(dispatch_get_main_queue(),^{callback(nil);});return;}
      CGFloat scale=MIN(1,1280/MAX(img.size.width,img.size.height));
      CGSize size=CGSizeMake(img.size.width*scale,img.size.height*scale);
      UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.scale=1;
      UIGraphicsImageRenderer *r=[[UIGraphicsImageRenderer alloc]initWithSize:size format:format];
      NSData *data=[r JPEGDataWithCompressionQuality:.82 actions:^(UIGraphicsImageRendererContext *ctx){[img drawInRect:(CGRect){CGPointZero,size}];}];
      dispatch_async(dispatch_get_main_queue(),^{callback([data base64EncodedStringWithOptions:0]);});
    }];
    return;
  }
  if (results.count > 1) {
    [self loadPhotos:results index:0];
    return;
  }
  NSItemProvider *provider = results.firstObject.itemProvider;
  if (!provider) return;
  if ([provider hasItemConformingToTypeIdentifier:UTTypeMovie.identifier]) {
    [self emit:@"notice" value:@"正在提取视频画面…"];
    [provider loadFileRepresentationForTypeIdentifier:UTTypeMovie.identifier
        completionHandler:^(NSURL *url, NSError *error) {
          if (url) [self videoPreview:[AVURLAsset URLAssetWithURL:url options:nil]];
          else [self emit:@"notice" value:@"无法读取视频，请先下载到本机"];
        }];
    return;
  }
  [provider loadObjectOfClass:UIImage.class completionHandler:^(id image, NSError *error) {
    [self sendImage:image];
  }];
}
- (void)URLSession:(NSURLSession *)s
                          task:(NSURLSessionTask *)t
    willPerformHTTPRedirection:(NSHTTPURLResponse *)r
                    newRequest:(NSURLRequest *)q
             completionHandler:(void (^)(NSURLRequest *))completion {
  completion(nil);
}

- (void)powerChanged:(NSNotification *)notification {
  NSProcessInfo *info = NSProcessInfo.processInfo;
  [self emit:@"performance" value:@{@"lowPower": @(info.lowPowerModeEnabled),
                                    @"thermal": @(info.thermalState)}];
}
- (void)emit:(NSString *)kind value:(id)value {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self->channel invokeMethod:kind arguments:value];
  });
}
- (NSDictionary *)keyQuery {
  return @{
    (__bridge id)kSecClass : (__bridge id)kSecClassGenericPassword,
    (__bridge id)kSecAttrService : @"Pocket.chat",
    (__bridge id)kSecAttrAccount : @"provider"
  };
}
- (NSDictionary *)vault {
  NSMutableDictionary *q = self.keyQuery.mutableCopy;
  q[(__bridge id)kSecReturnData] = @YES;
  CFTypeRef raw = NULL;
  if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &raw))
    return nil;
  return [NSJSONSerialization JSONObjectWithData:CFBridgingRelease(raw)
                                         options:0
                                           error:nil];
}
- (NSArray *)profiles {
  NSDictionary *old = self.vault;
  if (old[@"profiles"])
    return old[@"profiles"];
  if (!old[@"key"])
    return @[];
  NSMutableDictionary *entry = old.mutableCopy;
  entry[@"id"] = @"legacy";
  return @[ entry ];
}
- (NSDictionary *)credentials {
  return self.profiles.firstObject;
}
- (void)sendConfig {
  NSMutableArray *rows = [NSMutableArray array];
  for (NSDictionary *p in self.profiles) {
    NSMutableDictionary *row = p.mutableCopy;
    [row removeObjectForKey:@"key"];
    [rows addObject:row];
  }
  NSMutableDictionary *active =
      [rows.firstObject mutableCopy] ?: [NSMutableDictionary dictionary];
  active[@"profiles"] = rows;
  [self emit:@"config" value:active];
}
- (OSStatus)save:(NSDictionary *)entry {
  NSMutableArray *rows = self.profiles.mutableCopy;
  NSString *pid = entry[@"id"] ?: NSUUID.UUID.UUIDString;
  NSDictionary *selected = nil;
  for (NSDictionary *row in rows.copy) {
    if ([row[@"id"] isEqual:pid]) {
      selected = row;
      [rows removeObject:row];
    }
  }
  if ([entry[@"action"] isEqual:@"activate"]) {
    if (!selected) {
      return errSecItemNotFound;
    }
    [rows insertObject:selected atIndex:0];
  } else if (![entry[@"action"] isEqual:@"remove"]) {
    NSMutableDictionary *profile = entry.mutableCopy;
    profile[@"id"] = pid;
    [rows insertObject:profile atIndex:0];
  }
  NSDictionary *p = @{@"profiles" : rows};

  NSDictionary *q = self.keyQuery;
  NSDictionary *v = @{
    (__bridge id)kSecValueData : [NSJSONSerialization dataWithJSONObject:p
                                                                 options:0
                                                                   error:nil],
    (__bridge id)kSecAttrAccessible :
        (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly
  };
  OSStatus status =
      SecItemUpdate((__bridge CFDictionaryRef)q, (__bridge CFDictionaryRef)v);
  if (status == errSecItemNotFound) {
    NSMutableDictionary *a = q.mutableCopy;
    [a addEntriesFromDictionary:v];
    status = SecItemAdd((__bridge CFDictionaryRef)a, NULL);
  }
  return status;
}
- (void)chat:(NSDictionary *)p {
  NSDictionary *c = self.credentials;
  NSURL *url = [NSURL URLWithString:c[@"url"] ?: @""];
  if (![url.scheme.lowercaseString isEqual:@"https"] || !url.host.length ||
      ![c[@"key"] length]) {
    [self emit:@"error" value:@"请在设置中重新保存 HTTPS 接口与密钥"];
    return;
  }
  NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
  req.HTTPMethod = @"POST";
  req.timeoutInterval = 90;
  [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
  [req setValue:[@"Bearer " stringByAppendingString:c[@"key"]]
      forHTTPHeaderField:@"Authorization"];
  NSMutableDictionary *body =
      [@{@"model" : c[@"model"], @"messages" : p[@"messages"]} mutableCopy];
  if ([p[@"session"] isKindOfClass:NSString.class]) {
    NSMutableArray *messages = [body[@"messages"] mutableCopy];
    NSMutableDictionary *system = [messages.firstObject mutableCopy];
    if ([system[@"role"] isEqual:@"system"]) {
      system[@"content"] = [NSString stringWithFormat:@"%@\n%@",system[@"content"],[PacaiCore promptFor:p[@"session"]]];
      messages[0] = system;
      body[@"messages"] = messages;
    }
  }
  if ([p[@"options"] isKindOfClass:NSDictionary.class])
    [body addEntriesFromDictionary:p[@"options"]];
  if ([p[@"stream"] boolValue])
    body[@"stream"] = @YES;
  req.HTTPBody = [NSJSONSerialization dataWithJSONObject:body
                                                 options:0
                                                   error:nil];
  [task cancel];
  buffer = [NSMutableData data];
  accumulated = [NSMutableString string];
  task = [session dataTaskWithRequest:req];
  [task resume];
}
- (id)choice:(NSData *)data {
  id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  id list = [obj isKindOfClass:NSDictionary.class] ? obj[@"choices"] : nil;
  id first = [list isKindOfClass:NSArray.class] ? [list firstObject] : nil;
  return [first isKindOfClass:NSDictionary.class] ? first : nil;
}
- (void)parseLines {
  NSData *lf = [@"\n" dataUsingEncoding:NSUTF8StringEncoding];
  NSRange line;
  NSMutableString *delta = [NSMutableString string];
  while ((line = [buffer rangeOfData:lf
                             options:0
                               range:NSMakeRange(0, buffer.length)])
             .location != NSNotFound) {
    NSData *data = [buffer subdataWithRange:NSMakeRange(0, line.location)];
    [buffer replaceBytesInRange:NSMakeRange(0, line.location + 1)
                      withBytes:NULL
                         length:0];
    NSString *s = [[NSString alloc] initWithData:data
                                        encoding:NSUTF8StringEncoding];
    if (![s hasPrefix:@"data:"])
      continue;
    id chunk =
        [self choice:[[s substringFromIndex:5]
                         dataUsingEncoding:NSUTF8StringEncoding]][@"delta"];
    id part =
        [chunk isKindOfClass:NSDictionary.class] ? chunk[@"content"] : nil;
    if ([part isKindOfClass:NSString.class])
      [delta appendString:part];
  }
  if (delta.length) {
    [accumulated appendString:delta];
    [self emit:@"delta" value:delta];
  }
}
- (void)URLSession:(NSURLSession *)s
          dataTask:(NSURLSessionDataTask *)t
    didReceiveData:(NSData *)data {
  if (t != task)
    return;
  [buffer appendData:data];
  if ([t.response.MIMEType isEqual:@"text/event-stream"])
    [self parseLines];
}
- (void)URLSession:(NSURLSession *)s
                    task:(NSURLSessionTask *)t
    didCompleteWithError:(NSError *)err {
  if (t != task)
    return;
  NSInteger code = [(NSHTTPURLResponse *)t.response statusCode];
  if ([t.response.MIMEType isEqual:@"text/event-stream"]) {
    [buffer appendData:[@"\n" dataUsingEncoding:NSUTF8StringEncoding]];
    [self parseLines];
  }
  id msg = buffer.length ? [self choice:buffer][@"message"] : nil;
  id answer =
      accumulated.length
          ? accumulated
          : ([msg isKindOfClass:NSDictionary.class] ? msg[@"content"] : nil);
  if (!err && code == 200 && [answer isKindOfClass:NSString.class] &&
      [answer length])
    [self emit:@"answer" value:answer];
  else {
    NSString *detail;
    switch (code) {
      case 400: case 422: detail = @"请检查模型 ID、图片支持或将思考强度设为默认"; break;
      case 401: detail = @"密钥无效或已过期，请重新填写"; break;
      case 402: detail = @"账号余额不足，请检查服务商账单"; break;
      case 403: detail = @"当前密钥没有访问此模型的权限"; break;
      case 404: detail = @"未找到模型或接口，请重新获取模型并核对地址"; break;
      case 429: detail = @"已达限流或配额，请稍后重试"; break;
      case 200: detail = @"未收到文字，请确认选择了聊天模型或关闭流式输出"; break;
      default: detail = @"服务暂时不可用，请稍后重试";
    }
    [self emit:@"error" value:err.localizedDescription ?: [NSString stringWithFormat:@"%ld · %@", (long)code, detail]];
  }
  task = nil;
  buffer = nil;
  accumulated = nil;
}
- (void)speechSynthesizer:(AVSpeechSynthesizer *)s
    didFinishSpeechUtterance:(AVSpeechUtterance *)u {
  [self emit:@"spoken" value:nil];
}
- (void)stopMic {
  generation++;
  [listening cancel];
  listening = nil;
  if (engine) {
    [engine stop];
    [engine.inputNode removeTapOnBus:0];
    engine = nil;
  }
  [AVAudioSession.sharedInstance setActive:NO error:nil];
}
- (void)startMic {
  [speaker stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
  [self stopMic];
  NSUInteger token = generation;
  [SFSpeechRecognizer requestAuthorization:^(
                          SFSpeechRecognizerAuthorizationStatus status) {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (token != self->generation)
        return;
      if (status != SFSpeechRecognizerAuthorizationStatusAuthorized) {
        [self emit:@"micError" value:@"请开启语音识别权限"];
        return;
      }
      [AVAudioSession.sharedInstance requestRecordPermission:^(BOOL allowed) {
        dispatch_async(dispatch_get_main_queue(), ^{
          if (token != self->generation)
            return;
          if (allowed)
            [self record:token];
          else
            [self emit:@"micError" value:@"请开启麦克风权限"];
        });
      }];
    });
  }];
}
- (void)record:(NSUInteger)token {
  recognizer = [[SFSpeechRecognizer alloc]
      initWithLocale:[NSLocale localeWithLocaleIdentifier:@"zh-CN"]];
  AVAudioSession *s = AVAudioSession.sharedInstance;
  if (!recognizer.available ||
      ![s setCategory:AVAudioSessionCategoryPlayAndRecord
          withOptions:AVAudioSessionCategoryOptionDefaultToSpeaker
                error:nil] ||
      ![s setActive:YES error:nil]) {
    [self emit:@"micError" value:@"语音服务暂不可用"];
    return;
  }
  engine = [AVAudioEngine new];
  AVAudioFormat *fmt = [engine.inputNode outputFormatForBus:0];
  if (!fmt.channelCount || !fmt.sampleRate) {
    engine = nil;
    [self stopMic];
    [self emit:@"micError" value:@"没有可用的麦克风"];
    return;
  }
  SFSpeechAudioBufferRecognitionRequest *r =
      [SFSpeechAudioBufferRecognitionRequest new];
  [engine.inputNode installTapOnBus:0
                         bufferSize:1024
                             format:fmt
                              block:^(AVAudioPCMBuffer *b, AVAudioTime *t) {
                                [r appendAudioPCMBuffer:b];
                              }];
  if (![engine startAndReturnError:nil]) {
    [self stopMic];
    [self emit:@"micError" value:@"录音启动失败"];
    return;
  }
  listening = [recognizer
      recognitionTaskWithRequest:r
                   resultHandler:^(SFSpeechRecognitionResult *result,
                                   NSError *err) {
                     if (token != self->generation)
                       return;
                     if (result)
                       [self emit:@"dictation"
                            value:result.bestTranscription.formattedString];
                     if (err || result.final) {
                       [self stopMic];
                       [self emit:@"micEnd" value:nil];
                     }
                   }];
}

- (void)handle:(NSDictionary *)p {
  NSString *action = p[@"action"];
  if ([action isEqual:@"file"]) {
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypePlainText, UTTypeJSON, UTTypeCommaSeparatedText, [UTType typeWithFilenameExtension:@"md"] ?: UTTypeText] asCopy:YES];
    picker.delegate = self;
    [self.window.rootViewController presentViewController:picker animated:YES completion:nil];
    return;
  }
  if ([action isEqual:@"recent"]) {
    PHAsset *asset = [PHAsset fetchAssetsWithLocalIdentifiers:@[p[@"id"]] options:nil].firstObject;
    if (!asset) {
      [self emit:@"notice" value:@"资源已不可用，请重新选择"];
    } else if (asset.mediaType == PHAssetMediaTypeVideo) {
      [self emit:@"notice" value:@"正在提取视频画面…"];
      PHVideoRequestOptions *options = [PHVideoRequestOptions new];
      options.networkAccessAllowed = YES;
      [PHImageManager.defaultManager requestAVAssetForVideo:asset options:options resultHandler:^(AVAsset *video, AVAudioMix *mix, NSDictionary *info) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ [self videoPreview:video]; });
      }];
    } else {
      PHImageRequestOptions *options = [PHImageRequestOptions new];
      options.networkAccessAllowed = YES;
      options.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
      [PHImageManager.defaultManager requestImageForAsset:asset targetSize:CGSizeMake(1024,1024) contentMode:PHImageContentModeAspectFit options:options resultHandler:^(UIImage *image, NSDictionary *info) {
        [self sendImage:image];
      }];
    }
    return;
  }
  if ([action isEqual:@"camera"]) {
    AVAuthorizationStatus status = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo];
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) {
      [self emit:@"notice" value:@"此设备无法使用相机，请从相册选择"];
    } else if (status == AVAuthorizationStatusNotDetermined) {
      [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL granted) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self handle:p]; });
      }];
    } else if (status != AVAuthorizationStatusAuthorized) {
      [self emit:@"notice" value:@"请在系统设置中允许小趴菜使用相机"];
    } else {
      UIImagePickerController *camera = [UIImagePickerController new];
      camera.sourceType = UIImagePickerControllerSourceTypeCamera;
      camera.delegate = self;
      [self.window.rootViewController presentViewController:camera animated:YES completion:nil];
    }
    return;
  }
  if ([action isEqual:@"artwork"] || [action isEqual:@"photo"] || [action isEqual:@"video"]) {
    PHPickerConfiguration *config = [PHPickerConfiguration new];
    config.selectionLimit = [action isEqual:@"photo"] ? 6 : 1;
    if (config.selectionLimit > 1) config.selection = PHPickerConfigurationSelectionOrdered;
    config.filter = [action isEqual:@"video"] ? PHPickerFilter.videosFilter : PHPickerFilter.imagesFilter;
    PHPickerViewController *picker =
        [[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate = self;
    if([action isEqual:@"artwork"])picker.restorationIdentifier=@"pacai.artwork";
    [self.window.rootViewController presentViewController:picker
                                                 animated:YES
                                               completion:nil];
    return;
  }
  if ([action isEqual:@"persist"]) {
    [PacaiCore save:p[@"json"] completion:^(BOOL ok){
      if (!ok) [self emit:@"notice" value:@"无法写入本机数据库，请解锁并检查可用空间"];
    }];
    return;
  }
  if ([action isEqual:@"restore"]) {
    [PacaiCore restore:self.path completion:^(NSString *value){
      if (value) [self emit:@"history" value:value];
      else [self emit:@"notice" value:@"本机数据读取失败，已保护原始记录。请解锁后重启。"];
    }];
    return;
  }
  NSString *a = p[@"action"];
  if ([a isEqual:@"load"]) {
    [self powerChanged:nil];
    [self sendConfig];
  } else if ([a isEqual:@"save"] || [a isEqual:@"remove"] ||
             [a isEqual:@"activate"])
    [self emit:@"saved" value:@([self save:p] == errSecSuccess)];
  else if ([a isEqual:@"clear"]) {
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)self.keyQuery);
    if (status == errSecSuccess || status == errSecItemNotFound)
      [self emit:@"config" value:@{}];
    else
      [self emit:@"error" value:@"移除密钥失败，请重试"];
  } else if ([a isEqual:@"chat"])
    [self chat:p];
  else if ([a isEqual:@"cancel"]) {
    [task cancel];
    task = nil;
  } else if ([a isEqual:@"mic"])
    [self startMic];
  else if ([a isEqual:@"stopMic"])
    [self stopMic];
  else if ([a isEqual:@"copy"])
    UIPasteboard.generalPasteboard.string = p[@"text"];
  else if ([a isEqual:@"tap"])
    [[[UIImpactFeedbackGenerator alloc]
        initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
  else if ([a isEqual:@"speak"]) {
    [speaker stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    if ([p[@"text"] length]) {
      [AVAudioSession.sharedInstance setCategory:AVAudioSessionCategoryPlayback
                                           error:nil];
      AVSpeechUtterance *voice =
          [AVSpeechUtterance speechUtteranceWithString:p[@"text"]];
      if (p[@"rate"])
        voice.rate =
            AVSpeechUtteranceDefaultSpeechRate * [p[@"rate"] floatValue];
      voice.voice = [AVSpeechSynthesisVoice voiceWithLanguage:@"zh-CN"];
      [speaker speakUtterance:voice];
    }
  }
}
@end
