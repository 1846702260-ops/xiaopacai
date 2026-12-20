#import <Flutter/Flutter.h>
#import <objc/runtime.h>
#import "MinisApp-Bridging-Header.h"

// A single live SwiftUI hierarchy. Never recreate it on tab or keyboard changes.
@interface PacaiSurface : NSObject <FlutterPlatformView>
@property(nonatomic,strong) UIViewController *child;
@end
@implementation PacaiSurface
- (UIView *)view { return self.child.view; }
- (void)dealloc {
    [_child willMoveToParentViewController:nil];
    [_child.view removeFromSuperview];
    [_child removeFromParentViewController];
}
@end

@interface PacaiBridge : NSObject <FlutterPlatformViewFactory>
@property(nonatomic,weak) FlutterViewController *parent;
@property(nonatomic,copy) PacaiContent content;
@property(nonatomic,strong) FlutterMethodChannel *channel;
@end
@implementation PacaiBridge
- (NSObject<FlutterPlatformView> *)createWithFrame:(CGRect)frame
                                 viewIdentifier:(int64_t)viewId arguments:(id)args {
    PacaiSurface *surface = [PacaiSurface new];
    surface.child = self.content();
    [self.parent addChildViewController:surface.child];
    surface.child.view.frame = frame;
    [surface.child didMoveToParentViewController:self.parent];
    return surface;
}
- (void)update:(NSNotification *)notification {
    [self.channel invokeMethod:@"state" arguments:notification.object];
}
- (void)power:(NSNotification *)notification {
    NSProcessInfo *info = NSProcessInfo.processInfo;
    BOOL save = info.lowPowerModeEnabled || info.thermalState != NSProcessInfoThermalStateNominal;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.channel invokeMethod:@"conserve" arguments:@(save)];
    });
}
@end

static char pacaiKey;
UIViewController *PacaiMakeController(PacaiContent content, PacaiHandler handle) {
    FlutterViewController *vc = [[FlutterViewController alloc] initWithProject:nil nibName:nil bundle:nil];
    PacaiBridge *bridge = [PacaiBridge new];
    bridge.parent = vc;
    bridge.content = content;
    NSObject<FlutterPluginRegistrar> *registrar = [vc registrarForPlugin:@"PacaiRoot"];
    [registrar registerViewFactory:bridge withId:@"pacai/content"];
    bridge.channel = [FlutterMethodChannel methodChannelWithName:@"pacai" binaryMessenger:vc.binaryMessenger];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:bridge selector:@selector(update:) name:@"PacaiState" object:nil];
    for (NSNotificationName event in @[NSProcessInfoPowerStateDidChangeNotification, NSProcessInfoThermalStateDidChangeNotification, UIApplicationDidBecomeActiveNotification]) {
        [center addObserver:bridge selector:@selector(power:) name:event object:nil];
    }
    __weak PacaiBridge *weakBridge = bridge;
    [bridge.channel setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
        if (![call.method isEqual:@"dispatch"] || ![call.arguments isKindOfClass:NSDictionary.class]) {
            result(FlutterMethodNotImplemented);
            return;
        }
        if ([call.arguments[@"action"] isEqual:@"load"]) [weakBridge power:nil];
        result(handle(call.arguments));
    }];
    objc_setAssociatedObject(vc, &pacaiKey, bridge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return vc;
}

void PacaiReleaseController(UIViewController *controller) {
    PacaiBridge *bridge = objc_getAssociatedObject(controller, &pacaiKey);
    [NSNotificationCenter.defaultCenter removeObserver:bridge];
    [bridge.channel setMethodCallHandler:nil];
    bridge.channel = nil;
    objc_setAssociatedObject(controller, &pacaiKey, nil, OBJC_ASSOCIATION_ASSIGN);
}
