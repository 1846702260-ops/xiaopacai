#import <AVFoundation/AVFoundation.h>
#import <Security/Security.h>
#import <Speech/Speech.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>

@interface Pocket
    : UIViewController <WKScriptMessageHandler, NSURLSessionDataDelegate,
                        AVSpeechSynthesizerDelegate, WKNavigationDelegate>
@end
@implementation Pocket {
  WKWebView *web;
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
- (void)viewDidLoad {
  [super viewDidLoad];
  WKWebViewConfiguration *config = [WKWebViewConfiguration new];
  [config.userContentController addScriptMessageHandler:self name:@"pocket"];
  web = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:config];
  web.autoresizingMask =
      UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  web.scrollView.contentInsetAdjustmentBehavior =
      UIScrollViewContentInsetAdjustmentNever;
  web.scrollView.bounces = NO;
  web.opaque = NO;
  web.navigationDelegate = self;
  self.view.backgroundColor = UIColor.blackColor;
  [self.view addSubview:web];
  NSURL *page = [NSBundle.mainBundle URLForResource:@"index"
                                      withExtension:@"html"
                                       subdirectory:@"Web"];
  [web loadFileURL:page
      allowingReadAccessToURL:page.URLByDeletingLastPathComponent];
  speaker = [AVSpeechSynthesizer new];
  speaker.delegate = self;
  session =
      [NSURLSession sessionWithConfiguration:NSURLSessionConfiguration
                                                 .ephemeralSessionConfiguration
                                    delegate:self
                               delegateQueue:NSOperationQueue.mainQueue];
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)view {
  [task cancel];
  task = nil;
  [self stopMic];
  [speaker stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
  [view reload];
}
- (void)webView:(WKWebView *)view
    decidePolicyForNavigationAction:(WKNavigationAction *)action
                    decisionHandler:
                        (void (^)(WKNavigationActionPolicy))decision {
  decision(action.request.URL.isFileURL ? WKNavigationActionPolicyAllow
                                        : WKNavigationActionPolicyCancel);
}
- (void)URLSession:(NSURLSession *)s
                          task:(NSURLSessionTask *)t
    willPerformHTTPRedirection:(NSHTTPURLResponse *)r
                    newRequest:(NSURLRequest *)q
             completionHandler:(void (^)(NSURLRequest *))completion {
  completion(nil);
}
- (void)emit:(NSString *)kind value:(id)value {
  [web callAsyncJavaScript:@"window.receive(kind,value)"
                 arguments:@{@"kind" : kind, @"value" : value ?: @""}
                   inFrame:nil
            inContentWorld:WKContentWorld.pageWorld
         completionHandler:nil];
}
- (NSDictionary *)keyQuery {
  return @{
    (__bridge id)kSecClass : (__bridge id)kSecClassGenericPassword,
    (__bridge id)kSecAttrService : @"Pocket.chat",
    (__bridge id)kSecAttrAccount : @"provider"
  };
}
- (NSDictionary *)credentials {
  NSMutableDictionary *q = self.keyQuery.mutableCopy;
  q[(__bridge id)kSecReturnData] = @YES;
  CFTypeRef raw = NULL;
  if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &raw))
    return nil;
  return [NSJSONSerialization JSONObjectWithData:CFBridgingRelease(raw)
                                         options:0
                                           error:nil];
}
- (void)save:(NSDictionary *)p {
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
  [self emit:@"saved" value:@(status == 0)];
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
  else
    [self
         emit:@"error"
        value:err.localizedDescription
                  ?: [NSString stringWithFormat:
                                   @"接口返回 "
                                   @"%ld，请检查连接、额度或关闭流式输出重试。",
                                   (long)code]];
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
- (void)userContentController:(WKUserContentController *)u
      didReceiveScriptMessage:(WKScriptMessage *)m {
  if (!m.frameInfo.mainFrame)
    return;
  NSDictionary *p = m.body;
  NSString *a = p[@"action"];
  if ([a isEqual:@"load"]) {
    NSMutableDictionary *c = self.credentials.mutableCopy;
    [c removeObjectForKey:@"key"];
    [self emit:@"config" value:c ?: @{}];
  } else if ([a isEqual:@"save"])
    [self save:p];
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
      voice.voice = [AVSpeechSynthesisVoice voiceWithLanguage:@"zh-CN"];
      [speaker speakUtterance:voice];
    }
  }
}
@end
@interface App : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)a
    didFinishLaunchingWithOptions:(NSDictionary *)options {
  self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
  self.window.rootViewController = [Pocket new];
  [self.window makeKeyAndVisible];
  return YES;
}
@end
int main(int argc, char **argv) {
  @autoreleasepool {
    return UIApplicationMain(argc, argv, nil, NSStringFromClass(App.class));
  }
}
