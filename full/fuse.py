"""Build a single navigation hierarchy in the pinned SwiftUI shell."""
import re


def integrate(ios, change):
    shell = 'NanoMuse/NanoMuseShell.swift'
    chrome = 'NanoMuse/NanoMuseChrome.swift'
    source = (ios/shell).read_text()
    # Account setup remains available from the model picker, never gates offline chat.
    start = source.index('        Group {\n            if needsSetup')
    stop = source.index('        // The card for a step', start)
    source = source[:start] + '''        NanoMuseHomeView()
''' + source[stop:]
    source = source.replace('    @State private var tab: NanoMuseTab = .chat', '''    @EnvironmentObject private var flow: PacaiFlow
    @State private var tab: NanoMuseTab = .chat

    private func pick(_ target: NanoMuseTab, local: Bool = false, command: String = "") {
        drawerOpen = false
        tab = target
        flow.select(target, local: local, command: command)
    }

    private func handlePick(_ event: Notification) {
        guard let name = event.object as? String else { return }
        if name == "drawer" { drawerOpen = true; return }
        if name.hasPrefix("draft:") {
            PacaiDraft.shared.text = String(name.dropFirst(6))
            chatPath.removeAll()
            pick(.chat)
        } else if name.hasPrefix("local:") {
            let command = String(name.dropFirst(6))
            if let target = NanoMuseTab(rawValue: command) {
                pick(target, local: true)
            } else {
                pick(.chat, local: true, command: command)
            }
        } else if let target = NanoMuseTab(rawValue: name) {
            if target == .chat { chatPath.removeAll() }
            pick(target)
        }
    }
''')
    # Keep deep links, incoming shares, goal prompts and room actions on the right transport.
    source = re.sub(r'\btab = \.(chat|goals|library|ideas|feed)\b', r'pick(.\1)',source)
    (ios/shell).write_text(source)
    def patch(a,b):
        change(shell,a,b)
    patch('guard tab == .chat, chatPath.isEmpty','guard !flow.pocket, flow.tool == nil, tab == .chat, chatPath.isEmpty')
    patch('keyboard.visible || (tab == .chat && voiceMode.isVoiceActive)',
          'keyboard.visible || (flow.pocket ? flow.covered : (tab == .chat && voiceMode.isVoiceActive))')
    patch('                chatLayer\n', '                chatLayer\n                    .disabled(flow.pocket)\n')
    patch('                    .opacity(tab == .chat ? 1 : 0)','                    .opacity(!flow.pocket && tab == .chat ? 1 : 0)')
    patch('                    .allowsHitTesting(tab == .chat)','                    .allowsHitTesting(!flow.pocket && tab == .chat)')
    patch('                    .accessibilityHidden(tab != .chat)','                    .accessibilityHidden(flow.pocket || tab != .chat)')
    patch('                if tab != .chat {','''                if !flow.pocket && tab != .chat {''')
    patch('                        .transition(.opacity)\n                }\n            }\n            .animation(.easeInOut(duration: 0.15), value: tab)', '''                        .transition(.identity)
                }
                PocketController(open: flow.receive)
                    .ignoresSafeArea()
                    .opacity(flow.pocket ? 1 : 0)
                    .allowsHitTesting(flow.pocket && !drawerOpen)
                    .accessibilityHidden(!flow.pocket || drawerOpen)
                    .transaction { $0.animation = nil }
            }''')
    patch('''                    if picked == tab, picked != .chat { return }
                    tab = picked''','''                    if picked == tab {
                        if flow.pocket { flow.publish("top") }
                        else if picked == .chat { chatPath.removeAll() }
                    } else {
                        pick(picked, local: flow.prefersPocket(picked))
                    }''')
    patch('        .animation(.easeOut(duration: 0.2), value: bottomBarHidden)', '''        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("PacaiPick")), perform: handlePick)

        .offset(x: drawerOpen ? min(320, UIScreen.main.bounds.width * 0.82) : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: drawerOpen)''')
    patch('                agentName: agentName,','                agentName: flow.nickname,')
    patch('                onSettings: { showNanoMuseSettings = true }','                onSettings: { flow.receive("local:settings") }')
    patch('struct NanoMuseDrawer: View {','''struct NanoMuseDrawer: View {
    @EnvironmentObject private var flow: PacaiFlow
    private var pocketRows: [Int] {
        flow.titles.indices.filter { query.isEmpty || flow.titles[$0].localizedCaseInsensitiveContains(query) }
    }
''')
    patch('            fixedRow(AppLocalized("Main chat"), symbol: "house", selected: mainSelected) {','''            fixedRow("快捷聊天 · Hermes", symbol: "bubble.left", selected: flow.pocket) {
                close()
                flow.receive("local:chat")
            }
            fixedRow("智能对话", symbol: "sparkles", selected: !flow.pocket && mainSelected) {''')
    patch('            if filtered.isEmpty && filteredDeviceChats.isEmpty {','            if filtered.isEmpty && filteredDeviceChats.isEmpty && pocketRows.isEmpty {')
    patch('                    deviceChatRows\n','''                    ForEach(pocketRows, id: \\.self) { index in
                        Button {
                            close()
                            flow.receive("local:history:\\(index)")
                        } label: {
                            Label(flow.titles.indices.contains(index) ? flow.titles[index] : "", systemImage: "bubble.left").lineLimit(1)
                        }.listRowBackground(Color.clear)
                    }
                    deviceChatRows
''')
    patch('                stripButton(symbol: "doc.text", label: AppLocalized("System files")) {','''                stripButton(symbol: "square.stack", label: "管理空间与会话") {
                    close()
                    flow.receive("local:spaces")
                }
                stripButton(symbol: "doc.text", label: AppLocalized("System files")) {''')
    patch('        .background(NanoMuseTones.surface.ignoresSafeArea())','        .background(.ultraThinMaterial).background(Color.black.opacity(0.73).ignoresSafeArea())')
    patch('    static let bottomGap: CGFloat = 12','    static let bottomGap: CGFloat = 2')
    patch('    static let pillPadding: CGFloat = 6','    static let pillPadding: CGFloat = 3')
    patch('struct NanoMuseBottomBar: View {','''struct NanoMuseBottomBar: View {
    @EnvironmentObject private var flow: PacaiFlow
    @State private var dragged: NanoMuseTab?
    @State private var width: CGFloat = 0''')
    patch('                    .foregroundStyle(isSelected ? NanoMuseTones.tabIndicatorGlyph : Color.secondary)','''                    .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.72))
                    .overlay(alignment: .topTrailing) {
                        if tab == .chat && flow.pending { Circle().fill(flow.accent).frame(width: 7,height: 7) }
                    }''')
    patch('                                .fill(NanoMuseTones.tabIndicator)','                                .fill(Color.white.opacity(0.14))')
    patch('        .padding(.vertical, Self.pillPadding)','''        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .simultaneousGesture(DragGesture(minimumDistance: 10).onChanged { value in
            guard width > 0, abs(value.translation.width) > abs(value.translation.height) else { return }
            let tabs = NanoMuseTab.allCases
            let index = max(0, min(tabs.count - 1, Int(value.location.x / width * CGFloat(tabs.count))))
            let target = tabs[index]
            if dragged != target {
                dragged = target
                if target != selected { onPick(target) }
            }
        }.onEnded { _ in dragged = nil })
        .padding(.vertical, Self.pillPadding)''')
    # The same header and portrait on all five tabs. Keep custom studio avatars and agent actions.
    change(chrome,'struct NanoMuseMuseHeader<Leading: View, Trailing: View>: View {','''struct NanoMuseMuseHeader<Leading: View, Trailing: View>: View {
    @ObservedObject private var pacai = PacaiFlow.shared
    @ObservedObject private var ownClip = NanoMuseOwnClip.shared
    @ObservedObject private var faces = NanoMuseFaceStore.shared''')
    change(chrome,'        let disc = appearance.avatarSize.points','        let disc: CGFloat? = pacai.showPet ? pacai.diameter : nil')
    change(chrome,'                        NanoMuseFaceView(mood: mood, size: disc)','''                        if let image = pacai.portrait, !faces.hasCustomFace, faces.emojiLook == nil, !ownClip.hasAnyClip {
                            Image(uiImage: image).resizable().scaledToFit().frame(width: disc,height: disc)
                        } else {
                            NanoMuseFaceView(mood: mood, size: disc)
                        }''')
    change(chrome,'NanoMuseNamePill(name: name, status: status, statusColor: statusColor)','NanoMuseNamePill(name: pacai.nickname, status: nil, statusColor: statusColor)')
    change(chrome,'                leading()\n                Spacer(minLength: 0)\n                trailing()', '''                leading()
                Button {
                    pacai.showLocal()
                } label: {
                    Image(systemName: "square.stack").frame(width: 40,height: 40).background(.thinMaterial, in: Circle())
                }.buttonStyle(.plain).accessibilityLabel("切换到本地内容")
                Spacer(minLength: 0)
                trailing()''')
    # Share the theme and surface Pocket tasks in the live goal list.
    for file, color, count in [('NanoMuseFeed', 'NanoMuseTones.canvas', 1),
                               ('NanoMuseGoals', 'ChatColors.background', 1),
                               ('NanoMuseRooms', 'ChatColors.background', 2)]:
        change(f'NanoMuse/{file}.swift', f'.background({color}.ignoresSafeArea())',
               '.background(PacaiCanvas())', count)
    change('NanoMuse/NanoMuseGoals.swift','                    trackingSection\n',
           '                    PacaiTasks()\n                    trackingSection\n')
    change('NanoMuse/NanoMuseRooms.swift','.listRowBackground(ChatColors.background)',
           '.listRowBackground(Color.clear)')
    change(chrome, '                .fill(NanoMuseTones.surface)\n',
           '                .fill(.thinMaterial)\n')
    change(chrome, '        .background(NanoMuseTones.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))',
           '        .background(.thinMaterial, in: Capsule())')
