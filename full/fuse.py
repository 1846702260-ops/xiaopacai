"""Adapt the pinned shell in place. The only live conversation view is AIChatView."""


def integrate(ios, change):
    shell = 'NanoMuse/NanoMuseShell.swift'
    chrome = 'NanoMuse/NanoMuseChrome.swift'
    source = (ios / shell).read_text()

    def splice(start, stop, replacement):
        nonlocal source
        i = source.index(start)
        j = source.index(stop, i)
        source = source[:i] + replacement + source[j:]

    # Keep the native lifecycle including approvals, locks, notifications and sync.
    # Setup is explicit in the settings screen, so an offline launch still works.
    splice('        Group {\n            if needsSetup', '        // The card for a step',
           '        NanoMuseHomeView()\n')
    splice('            if !bottomBarHidden {\n                NanoMuseBottomBar', '        .overlay {\n            NanoMuseDrawer', '''        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("PacaiPick"))) { note in
            guard let key = note.object as? String else { return }
            if key == "agent" {
                NotificationCenter.default.post(name: .nanoMuseOpenAgentPage, object: main.liveId ?? main.chatId)
            } else if let target = NanoMuseTab(rawValue: key), !drawerOpen {
                if target == tab && tab == .chat { chatPath.removeAll() }
                tab = target
            }
            syncChrome()
        }
        .onAppear { syncChrome() }
        .nmOnChange(of: tab) { _ in syncChrome() }
        .nmOnChange(of: drawerOpen) { _ in syncChrome() }
        .nmOnChange(of: bottomBarHidden) { _ in syncChrome() }
        .nmOnChange(of: chatPath.isEmpty) { _ in syncChrome() }
        .offset(x: drawerOpen ? min(320, UIScreen.main.bounds.width * 0.82) : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: drawerOpen)
''')
    splice('struct NanoMuseBottomBar: View {', '/// What Feed / Ideas / Goals / Library need', '''enum NanoMuseBottomBar {
    // Flutter owns the only indicator and tap targets.
    static let height: CGFloat = 58
}

''')
    splice('struct NanoMuseClassicCover: View {', '// MARK: - The column', '''struct NanoMuseClassicCover: View {
    var wantsSettings: Bool
    @State private var terminal = false
    var body: some View {
        SettingsSheet(showTerminal: $terminal)
            .sheet(isPresented: $terminal) { NavigationStack { ISHTerminalView() } }
    }
}

''')
    (ios / shell).write_text(source)

    def patch(a, b):
        change(shell, a, b)

    change('Views/ContentView.swift','private struct SettingsSheet: View {','struct SettingsSheet: View {')
    patch('    private var roomsAndDrawer: some View {','''    @EnvironmentObject private var flow: PacaiFlow
    private func syncChrome() {
        flow.sync(tab, hidden: drawerOpen || bottomBarHidden, side: tab == .chat && !chatPath.isEmpty)
    }
    private var roomsAndDrawer: some View {''')
    patch('                agentName: agentName,','                agentName: flow.nickname,')
    patch('                onSettings: { showNanoMuseSettings = true }','                onSettings: { flow.settings() }')
    patch('case "settings": showNanoMuseSettings = true','case "settings": flow.settings()')
    patch('Button { showNanoMuseSettings = true } label:', 'Button { flow.settings() } label:')
    patch('                    .opacity(tab == .chat ? 1 : 0)', '''                    .offset(x: !flow.animate || reduceMotion || tab == .chat ? 0 : -24)
                    .opacity(tab == .chat ? 1 : 0)''')
    patch('                    roomLayer\n','                    roomLayer.id(tab)\n')
    patch('                        .transition(.opacity)\n                }\n            }\n            .animation(.easeInOut(duration: 0.15), value: tab)', '''                        .transition(.opacity)
                }
            }
            .animation(reduceMotion || !flow.animate ? nil : .easeOut(duration: 0.22), value: tab)''')
    patch('        .background(NanoMuseTones.surface.ignoresSafeArea())',
          '        .background(.ultraThinMaterial).background(Color.black.opacity(0.72).ignoresSafeArea())')
    # Hide the legacy layout selector in the active app.
    patch('get { UserDefaults.standard.object(forKey: shellKey) as? Bool ?? true }','get { true }')

    text = (ios/chrome).read_text()
    a = text.index('    @ObservedObject private var appearance', text.index('struct NanoMuseMuseHeader<'))
    b = text.index('// MARK: - Live header', a)
    (ios/chrome).write_text(text[:a]+'''    @ObservedObject private var flow = PacaiFlow.shared
    @ObservedObject private var faces = NanoMuseFaceStore.shared
    @ObservedObject private var own = NanoMuseOwnClip.shared
    private var customFace: Bool { faces.hasCustomFace || faces.emojiLook != nil || own.hasAnyClip }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear.frame(height: flow.showPet ? flow.diameter + 36 : 54)
            if customFace && flow.showPet {
                Button(action: onFace) {
                    NanoMuseFaceView(mood: mood, size: flow.diameter)
                }.buttonStyle(.plain)
            }
            HStack(alignment: .top) {
                leading()
                Spacer(minLength: 0)
                trailing()
            }.padding(.horizontal, 14)
        }
        .padding(.top, 4)
        .onAppear { flow.studioFace(customFace) }
        .nmOnChange(of: customFace) { flow.studioFace($0) }
    }
}

'''+text[b:])
    change(chrome,'                .fill(NanoMuseTones.surface)\n','                .fill(.thinMaterial)\n')
    change('NanoMuse/NanoMuseComposer.swift','            VStack(spacing: 2) {','''            Button {
                PacaiFlow.shared.tool = PacaiTool(id: "chatModel")
            } label: {
                Image(systemName: "square.3.layers.3d").font(.system(size: 18))
                    .frame(width: glyph, height: glyph).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("切换模型")
            VStack(spacing: 2) {''')
    for file, color, count in [('NanoMuseFeed', 'NanoMuseTones.canvas', 1),
                               ('NanoMuseGoals', 'ChatColors.background', 1),
                               ('NanoMuseRooms', 'ChatColors.background', 2)]:
        change(f'NanoMuse/{file}.swift', f'.background({color}.ignoresSafeArea())',
               '.background(PacaiCanvas())', count)
    change('NanoMuse/NanoMuseRooms.swift','.listRowBackground(ChatColors.background)',
           '.listRowBackground(Color.clear)')
