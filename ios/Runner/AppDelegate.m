#import "AppDelegate.h"
#import "GeneratedPluginRegistrant.h"
#import <AVFoundation/AVFoundation.h>
#import <PhotosUI/PhotosUI.h>
#import <Security/Security.h>
#import <Speech/Speech.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
@interface AppDelegate () <NSURLSessionDataDelegate,
                           AVSpeechSynthesizerDelegate,
                           PHPickerViewControllerDelegate, UIDocumentPickerDelegate>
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
  __weak AppDelegate *weakSelf = self;
  [channel
      setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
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
        if ([call.method isEqual:@"gatewayKey"]) {
          NSDictionary *c = weakSelf.credentials;
          result([c[@"mode"] isEqual:@"hermes"] &&
                         [c[@"url"] isEqual:call.arguments]
                     ? c[@"key"]
                     : nil);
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
- (void)picker:(PHPickerViewController *)picker
    didFinishPicking:(NSArray<PHPickerResult *> *)results {
  [picker dismissViewControllerAnimated:YES completion:nil];
  [results.firstObject.itemProvider
      loadObjectOfClass:UIImage.class
      completionHandler:^(id image, NSError *error) {
        if (!image) {
          [self emit:@"notice" value:@"图片读取失败"];
          return;
        }
        UIImage *img = image;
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
      }];
}
- (void)URLSession:(NSURLSession *)s
                          task:(NSURLSessionTask *)t
    willPerformHTTPRedirection:(NSHTTPURLResponse *)r
                    newRequest:(NSURLRequest *)q
             completionHandler:(void (^)(NSURLRequest *))completion {
  completion(nil);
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
  if ([action isEqual:@"photo"]) {
    PHPickerConfiguration *config = [PHPickerConfiguration new];
    config.filter = PHPickerFilter.imagesFilter;
    PHPickerViewController *picker =
        [[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate = self;
    [self.window.rootViewController presentViewController:picker
                                                 animated:YES
                                               completion:nil];
    return;
  }
  if ([action isEqual:@"persist"]) {
    NSData *data = [p[@"json"] dataUsingEncoding:NSUTF8StringEncoding];
    if (![data writeToFile:self.path
                   options:NSDataWritingAtomic |
                           NSDataWritingFileProtectionComplete
                     error:nil])
      [self emit:@"notice" value:@"本地保存失败"];
    return;
  }
  if ([action isEqual:@"restore"]) {
    [self emit:@"history"
         value:[NSString stringWithContentsOfFile:self.path
                                         encoding:NSUTF8StringEncoding
                                            error:nil]
                   ?: @"{}"];
    return;
  }
  NSString *a = p[@"action"];
  if ([a isEqual:@"load"]) {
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
