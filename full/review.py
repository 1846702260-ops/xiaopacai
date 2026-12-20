"""Run against generated sources to catch drift between upstream, bridge and UI."""
from pathlib import Path
import plistlib
import re
import sys

ios=Path(sys.argv[1])/'android/src/ios'
native=ios/'NanoMuse'
dart=Path('lib/native.dart').read_text()
pages=set(re.findall(r"\('([a-zA-Z]+)', Icons\.",dart))
host=(native/'PacaiHost.swift').read_text()
targets=set()
for line in host.splitlines():
    if line.strip().startswith('case "'):
        targets.update(re.findall(r'"([a-zA-Z]+)"',line.split(':')[0]))
assert len(pages)>=35 and pages==targets,(len(pages),targets-pages,pages-targets)
print('Matched native destinations:',len(targets))
for filename in ['MinisApp.swift','Agent/Chat/AIChatViewModel+RequestBudget.swift','FileProvider/FileProviderExtension.swift']:
    src=(ios/filename).read_text()
    assert not re.search(r'containerURL\([^)]*\)!',src),filename
for filename in ['AppDelegate.swift','MinisApp.swift','Shared/DeepLinkRouter.swift']:
    assert not any('.info(' in line and 'url.absoluteString' in line for line in (ios/filename).read_text().splitlines()),filename
schemes=[s for row in plistlib.loads((ios/'Info.plist').read_bytes())['CFBundleURLTypes'] for s in row['CFBundleURLSchemes']]
assert 'xiaopacai' in schemes and 'xiaopacai-mcp' in schemes
assert 'nanomuse' not in schemes and 'nanomuse-mcp' not in schemes
assert 'PacaiHost()' in (ios/'MinisApp.swift').read_text()
assert 'Pocket.chat' in (native/'PacaiBridge.m').read_text()
assert 'vm.inputText +=' in (native/'NanoMuseChatCards.swift').read_text()
print('Scoped storage, callback logging, URL schemes, Flutter bridge and draft checks passed.')
assert plistlib.loads((ios/'Info.plist').read_bytes())['CADisableMinimumFrameDurationOnPhone']
bridge=(native/'PacaiBridge.m').read_text()
for event in ['NSProcessInfoPowerStateDidChangeNotification','NSProcessInfoThermalStateDidChangeNotification','nativeOpened','nativeClosed']:
    assert event in bridge
selection=(ios/'Agent/MessageList/MessageListInfrastructure.swift').read_text()
assert 'maximumFramesPerSecond' in selection and 'link.targetTimestamp - link.timestamp' in selection
print('ProMotion, thermal events and refresh-independent selection checks passed.')
