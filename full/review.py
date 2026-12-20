"""Run against generated sources to catch drift between upstream, bridge and UI."""
from pathlib import Path
import plistlib
import re
import sys

ios=Path(sys.argv[1])/'android/src/ios'
native=ios/'NanoMuse'
dart=Path('lib/catalog.dart').read_text()
pages=set(re.findall(r"\('([a-zA-Z]+)', Icons\.",dart))
host=(native/'PacaiHost.swift').read_text()
shell=(native/'NanoMuseShell.swift').read_text()
rooms=set(re.findall(r'case \.([a-zA-Z]+):',shell.split('private var roomLayer: some View {')[1].split('private var chrome:')[0]))
assert rooms == {'chat','feed','ideas','goals','library'}
assert 'NanoMuseBottomBar(selected:' not in shell and 'PocketController' not in shell
assert host.count('NanoMuseRoot()') == 1 and 'ContentView()\n' not in shell
assert 'PacaiPick' in shell and 'flow.sync(tab' in shell
targets=set(re.findall(r'case "([a-zA-Z]+)":',host.split('private func destination')[1]))
assert len(pages)>=30 and pages-{'design','hermes'}==targets-{'export'}, (pages-targets, targets-pages)
print('Matched native rooms and settings:',len(rooms),len(pages))
for filename in ['MinisApp.swift','Agent/Chat/AIChatViewModel+RequestBudget.swift','FileProvider/FileProviderExtension.swift']:
    src=(ios/filename).read_text()
    assert not re.search(r'containerURL\([^)]*\)!',src),filename
for filename in ['AppDelegate.swift','MinisApp.swift','Shared/DeepLinkRouter.swift']:
    assert not any('.info(' in line and 'url.absoluteString' in line for line in (ios/filename).read_text().splitlines()),filename
schemes=[s for row in plistlib.loads((ios/'Info.plist').read_bytes())['CFBundleURLTypes'] for s in row['CFBundleURLSchemes']]
assert 'xiaopacai' in schemes and 'xiaopacai-mcp' in schemes
assert 'nanomuse' not in schemes and 'nanomuse-mcp' not in schemes
assert 'PacaiHost()' in (ios/'MinisApp.swift').read_text()
assert 'Pocket.chat' not in (native/'PacaiBridge.m').read_text()
assert 'NanoMuseModelSlots.use(.chat' in host and 'ProviderConfigStore.shared' in host
print('Scoped storage, callback logging, URL schemes, Flutter bridge and draft checks passed.')
assert plistlib.loads((ios/'Info.plist').read_bytes())['CADisableMinimumFrameDurationOnPhone']
bridge=(native/'PacaiBridge.m').read_text()
for event in ['NSProcessInfoPowerStateDidChangeNotification','NSProcessInfoThermalStateDidChangeNotification','PacaiState','pacai/content']:
    assert event in bridge
selection=(ios/'Agent/MessageList/MessageListInfrastructure.swift').read_text()
assert 'maximumFramesPerSecond' in selection and 'link.targetTimestamp - link.timestamp' in selection
print('ProMotion, thermal events and refresh-independent selection checks passed.')
assert 'PacaiTasks()' not in (native/'NanoMuseGoals.swift').read_text()
assert sum((native/file).read_text().count('.background(PacaiCanvas())') for file in ['NanoMuseGoals.swift','NanoMuseRooms.swift','NanoMuseFeed.swift']) == 4
assert 'NanoMuseSlotPickerView(slot: .chat' in host
assert 'local:history' not in shell and 'PacaiFlow.shared' in (native/'NanoMuseChrome.swift').read_text()
assert 'UiKitView(' in Path('lib/main.dart').read_text() and 'legacy.dart' not in Path('lib/main.dart').read_text()
print('Single Flutter dock, single native store, composer and themes checked.')
