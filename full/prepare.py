"""Apply the Pocket overlay to a clean, pinned upstream iOS checkout."""
import plistlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
overlay = root / 'full'
source = Path(sys.argv[1]).resolve()
assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=source,text=True).strip() == 'b5fe247f916ec0779dd750a808b393ad785a9240'
ios = source / 'android/src/ios'
native = ios / 'NanoMuse'
runner = root / 'ios/Runner'
old = 'io.github.nanomuse.app'
new = 'com.xiaopacai.pocket'

def change(path, before, after, times=1):
    path = ios / path
    s = path.read_text()
    assert s.count(before)==times, (path,before,s.count(before))
    path.write_text(s.replace(before,after))

# SwiftUI remains the owner of app lifecycle, share extension, notifications and native tasks.
change('MinisApp.swift','NanoMuseRoot() // nanoMuse:', 'PacaiHost() // nanoMuse:')
change('NanoMuse/NanoMuseShell.swift','private struct NanoMuseClassicCover:', 'struct NanoMuseClassicCover:')
change('NanoMuse/NanoMuseShell.swift','    @State private var tab: NanoMuseTab = .chat',
       '''    @Environment(\\.pacaiRoom) private var pacaiRoom
    @State private var pacaiRouted = false
    @State private var tab: NanoMuseTab = .chat''')
change('NanoMuse/NanoMuseShell.swift','            if main.chatId == nil { main.resolve() }',
       '''            if !pacaiRouted { tab = pacaiRoom; pacaiRouted = true }
            if main.chatId == nil { main.resolve() }''')
# The imported draft stays in memory until the user chooses a target composer.
change('NanoMuse/NanoMuseChatCards.swift','struct NanoMuseChatCardsHost: View {',
       '''struct NanoMuseChatCardsHost: View {
    @ObservedObject private var pacaiDraft = PacaiDraft.shared''')
change('NanoMuse/NanoMuseChatCards.swift','            if let pendingHandOver = handOver.pending, pendingHandOver.sessionKey == key {',
       r'''            if !pacaiDraft.text.isEmpty {
                HStack {
                    Button {
                        let incoming = pacaiDraft.text
                        guard !incoming.isEmpty else { return }
                        pacaiDraft.text = ""
                        vm.inputText += (vm.inputText.isEmpty ? "" : "\n") + incoming
                    } label: {
                        Label(vm.inputText.isEmpty ? "填入小趴菜草稿" : "追加小趴菜草稿", systemImage: "text.badge.plus")
                    }
                    Spacer()
                    Button { pacaiDraft.text = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .accessibilityLabel("取消带入")
                }
                .font(.subheadline).padding(12).background(.thinMaterial, in: Capsule())
            }
            if let pendingHandOver = handOver.pending, pendingHandOver.sessionKey == key {''')
# Unprovisioned App Groups return nil on self-signed phones. Never force unwrap.
for file, ident, count in [('Agent/Chat/AIChatViewModel+RequestBudget.swift','SharedContainerStore.appGroupID',2),
                           ('FileProvider/FileProviderExtension.swift',f'"group.{old}"',1)]:
    expr = 'FileManager.default.containerURL(\n            forSecurityApplicationGroupIdentifier: '+ident+'\n        )'
    change(file,expr+'!', '('+expr+' ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0])',count)
change('MinisApp.swift',f'let container = fm.containerURL(forSecurityApplicationGroupIdentifier: "group.{old}")!',
       f'let container = fm.containerURL(forSecurityApplicationGroupIdentifier: "group.{old}") ?? fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]')
change('MinisApp.swift','                    Self.registerFileProviderDomain()',
       '''                    if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedContainerStore.appGroupID) != nil {
                        Self.registerFileProviderDomain()
                    }''')
# Avoid logging full callback URLs (may contain OAuth codes) to the device log.
for f in [ios/'MinisApp.swift',ios/'AppDelegate.swift',ios/'Shared/DeepLinkRouter.swift']:
    text=f.read_text()
    f.write_text(''.join(line.replace('url.absoluteString','url.scheme ?? "-"') if '.info(' in line and 'url.absoluteString' in line else line for line in text.splitlines(True)))
# Do not import shared files through the alternate SceneDelegate path while locked.
change('AppDelegate.swift','                let coordinator = ShareCoordinator.shared',
       '''                if SessionLockStore.shared.appIsLocked {
                    NotificationCenter.default.post(name: Notification.Name("PacaiDeferURL"), object: url)
                    return
                }
                let coordinator = ShareCoordinator.shared''')
change('MinisApp.swift','                .onOpenURL { url in',
       '''                .onReceive(NotificationCenter.default.publisher(for: Notification.Name("PacaiDeferURL"))) { event in
                    if let url = event.object as? URL { pendingURLWhileLocked = url }
                }
                .onOpenURL { url in''')
change('NanoMuse/NanoMuseOwnScheme.swift','static let systemMCP = "nanomuse-mcp"', 'static let systemMCP = "xiaopacai-mcp"')
change('Info.plist','<string>nanomuse-mcp</string>', '<string>xiaopacai-mcp</string>')
change('NanoMuse/NanoMuseOwnScheme.swift','static let system = "nanomuse"', 'static let system = "xiaopacai"')
change('ShareExtension/ShareViewController.swift','nanomuse://share','xiaopacai://share',2)
change('Info.plist','<string>nanomuse</string>', '<string>xiaopacai</string>')
for f in ios.rglob('*'):
    if f.suffix not in ['.swift','.entitlements','.plist','.pbxproj','.m','.h']:continue
    s=f.read_text()
    if old in s:
        f.write_text(s.replace(old,new))
project='Minis.xcodeproj/project.pbxproj'
change(project,'INFOPLIST_KEY_CFBundleDisplayName = nanoMuse;', 'INFOPLIST_KEY_CFBundleDisplayName = "小趴菜";',2)
change(project,'FRAMEWORK_SEARCH_PATHS = (','FRAMEWORK_SEARCH_PATHS = (\n                    "$(SRCROOT)/PacaiKit",',2)
change(project,'OTHER_LDFLAGS = (','OTHER_LDFLAGS = (\n                    "-framework", Flutter,',2)
info=ios/'Info.plist'
data=plistlib.loads(info.read_bytes())
data.update(CFBundleDisplayName='小趴菜',CADisableMinimumFrameDurationOnPhone=True)
info.write_bytes(plistlib.dumps(data,sort_keys=False))
shutil.copyfile(ios/'Configs/ProviderCustomization.xcconfig.example',ios/'Configs/ProviderCustomization.xcconfig')
icons=ios/'Assets.xcassets/AppIcon.appiconset'
shutil.rmtree(icons)
shutil.copytree(runner/'Assets.xcassets/AppIcon.appiconset',icons)
for f in (native/'NanoMuseLaunch.xcassets/NanoMuseLaunchMark.imageset').glob('*.png'):
    shutil.copyfile(icons/'Icon-App-1024x1024@1x.png',f)
shutil.copyfile(overlay/'PacaiHost.swift',native/'PacaiHost.swift')
header=ios/'MinisApp-Bridging-Header.h'
header.write_text(header.read_text()+'\n'+(overlay/'Bridge.h').read_text())

# Reuse the same Keychain, attachments, speech and model transport code as the standalone build.
bridge = (runner/'AppDelegate.m').read_text()
bridge = bridge[bridge.index('#import <AVFoundation'):].replace('AppDelegate','PacaiBridge')
bridge = '#import <Flutter/Flutter.h>\n'+bridge.replace('@interface PacaiBridge ()', '@interface PacaiBridge : NSObject')
bridge = bridge.replace('- (OSStatus)save:(NSDictionary *)entry;','''@property(nonatomic,weak) FlutterViewController *controller;
@property(nonatomic,copy) void (^openNative)(NSString *);
- (void)connect:(FlutterViewController *)vc;
- (void)disconnect;
- (OSStatus)save:(NSDictionary *)entry;''')
bridge = bridge[:bridge.index('- (BOOL)application:')]+'''- (void)connect:(FlutterViewController *)vc {
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(entered:) name:@"PacaiEnter" object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(returned:) name:@"PacaiReturn" object:nil];
  '''+bridge[bridge.index('channel = [FlutterMethodChannel'):]
bridge = bridge.replace('if ([call.method isEqual:@"recents"]) {','''if ([call.method isEqual:@"openNative"]) {
          if (![call.arguments isKindOfClass:NSString.class] || !weakSelf.openNative) {
            result([FlutterError errorWithCode:@"route" message:@"入口不可用" details:nil]);
            return;
          }
          weakSelf.openNative(call.arguments);
          result(nil);
          return;
        }
        if ([call.method isEqual:@"recents"]) {''')
bridge = bridge.replace('return [super application:app didFinishLaunchingWithOptions:options];','''}
- (void)disconnect {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
  [channel setMethodCallHandler:nil];
  [session invalidateAndCancel];
  [engine stop];
  [listening cancel];
  [speaker stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
  self.openNative = nil;
}
- (void)entered:(NSNotification *)note {
  [channel invokeMethod:@"nativeOpened" arguments:nil];
}
- (void)returned:(NSNotification *)note {
  [channel invokeMethod:@"nativeClosed" arguments:nil];
''').replace('.window.rootViewController','.controller')
assert 'GeneratedPluginRegistrant' not in bridge and 'UIApplication *)app' not in bridge
(native/'PacaiBridge.m').write_text(bridge+'\n'+(overlay/'Bridge.m').read_text())

# Only request peak refresh during direct manipulation. Do not run an idle link.
selection = 'Agent/MessageList/MessageListInfrastructure.swift'
change(selection, 'selector: #selector(stepSelectionAutoScroll))', '''selector: #selector(stepSelectionAutoScroll(_:)))
            let power = ProcessInfo.processInfo
            let saving = power.isLowPowerModeEnabled || power.thermalState != .nominal
            let peak = Float(min(saving ? 60 : 120, window?.screen.maximumFramesPerSecond ?? 60))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: min(30, peak), maximum: peak, preferred: peak)''')
change(selection, 'private func stepSelectionAutoScroll() {', 'private func stepSelectionAutoScroll(_ link: CADisplayLink) {')
change(selection, 'let proposed = contentOffset.y + dir * Self.selectionAutoScrollStep',
       '''// Preserve the old 60 Hz velocity on both ProMotion and throttled devices.
        let frames = CGFloat(min(1.0 / 20.0, max(0, link.targetTimestamp - link.timestamp)) * 60)
        let proposed = contentOffset.y + dir * Self.selectionAutoScrollStep * frames''')
change(selection, 'tracks the 60Hz drag', 'tracks the drag')
# Streaming Markdown arrives fully visible under thermal or battery pressure.
fade = 'Views/Chat/TextFadeAnimator.swift'
change(fade,'let storageLen = targetStorage.length','''let process = ProcessInfo.processInfo
        if process.isLowPowerModeEnabled || process.thermalState != .nominal {
            if !words.isEmpty { cancelAll() }
            return
        }
        let storageLen = targetStorage.length''')
for view in ['Views/Chat/Voice/InlineVoiceInputView.swift', 'Views/Chat/Voice/SpeechPlayerControl.swift', 'Views/ContentView.swift']:
    change(view,'TimelineView(.animation) {','TimelineView(.animation(minimumInterval: 1.0 / 30.0)) {')
