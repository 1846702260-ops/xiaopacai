// 小趴菜 · GPL-3.0-or-later. Built into the nanoMuse application target.
import SwiftUI
import UIKit

private struct PocketController: UIViewControllerRepresentable {
    let open: (String) -> Void
    func makeUIViewController(context: Context) -> UIViewController {
        PacaiMakeController(open)
    }
    static func dismantleUIViewController(_ controller: UIViewController, coordinator: ()) {
        PacaiReleaseController(controller)
    }
    func updateUIViewController(_ controller: UIViewController, context: Context) {}
}

@MainActor
final class PacaiDraft: ObservableObject {
    static let shared = PacaiDraft()
    @Published var text = ""
}

struct PacaiHost: View {
    @State private var route: String?
    @State private var allSettings = false

    private func enter(_ name: String) {
        guard route == nil else { return }
        NotificationCenter.default.post(name: Notification.Name("PacaiEnter"), object: nil)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        if name.hasPrefix("draft:") {
            PacaiDraft.shared.text = String(name.dropFirst(6))
            route = "chat"
        } else {
            route = name
        }
    }

    private func leave() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        PacaiDraft.shared.text = ""
        route = nil
        NotificationCenter.default.post(name: Notification.Name("PacaiReturn"), object: nil)
    }

    var body: some View {
        ZStack {
            // Keep the controller mounted: keyboard, draft and scroll position belong to this engine.
            PocketController(open: enter)
                .ignoresSafeArea()
                .opacity(route == nil ? 1 : 0)
                .allowsHitTesting(route == nil)
                .accessibilityHidden(route != nil)
            if let route {
                destination(route)
                    .id(route)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: .systemBackground).ignoresSafeArea())
                    .safeAreaInset(edge: .top, spacing: 0) {
                        HStack {
                            Button(action: leave) {
                                Label("小趴菜", systemImage: "chevron.backward")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(.thinMaterial, in: Capsule())
                            }.buttonStyle(.plain).frame(minHeight: 44)
                            Spacer()
                            Text("nanoMuse").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        }.padding(.horizontal, 16).background(.ultraThinMaterial)
                    }
            }
        }
        .onReceive(ShareCoordinator.shared.$hasPendingShare) { pending in
            if pending { enter("chat") }
        }
        .onOpenURL { url in
            if url.isFileURL || NanoMuseOwnScheme.isOwn(url.scheme) { enter("chat") }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openSessionFromIntent)) { _ in enter("chat") }
    }

    @ViewBuilder private func destination(_ key: String) -> some View {
        switch key {
        case "chat", "feed", "ideas", "goals", "library":
            NanoMuseRoot().environment(\.pacaiRoom, NanoMuseTab(rawValue: key) ?? .chat)
        case "terminal": NavigationStack { ISHTerminalView() }
        case "classic": ContentView().nanoMuseStudioPresenter(enabled: true)
        case "settings":
            NavigationStack { NanoMuseSettingsHomeView(onAllSettings: { allSettings = true }) }
                .nanoMuseStudioPresenter(enabled: true)
                .sheet(isPresented: $allSettings) { NanoMuseClassicCover(wantsSettings: true) }
        default:
            NavigationStack { page(key) }
                .nanoMuseStudioPresenter(enabled: true)
        }
    }

    @ViewBuilder private func page(_ key: String) -> some View {
        switch key {
        case "models": NanoMuseModelsView()
        case "providers": ProviderInstancesView()
        case "media": NanoMuseMediaModelsView()
        case "usage": UsageStatsView()
        case "cloud": NanoMuseCloudView()
        case "soul": SoulSettingsView()
        case "avatar": NanoMuseAvatarStudioView(embedded: true)
        case "memory": MemoryManagementView()
        case "skills": SkillsManagementView()
        case "connectors": NanoMuseConnectorsView()
        case "devices": NanoMuseComputersView()
        case "coding": NanoMuseCodingView()
        case "routines": NanoMuseRoutinesView()
        case "systemFiles": NanoMuseSystemFilesView()
        case "shared": SharedFoldersSettingsView()
        case "mounts": MountedFoldersSettingsView()
        case "permissions": OffloadPermissionSettingsView()
        case "background": NanoMuseBackgroundView()
        case "storage": StorageManagementView()
        case "backup": BackupAndRestoreView()
        case "privacy": NanoMuseDataControlsView()
        case "network": NanoMuseNetworkView()
        case "logs": LogManagementView()
        case "env": EnvironmentVariablesView()
        case "appearance": NanoMuseAppearanceView()
        case "hands": NanoMuseHandsView()
        case "chatFiles":
            let root = RootfsManager.shared.dataPath
            FileBrowserView(rootPath: root, initialPath: root.appendingPathComponent("var/minis"), rootLabel: "/")
        default: Text("此功能暂不可用")
        }
    }
}

private struct PacaiRoomKey: EnvironmentKey {
    static let defaultValue = NanoMuseTab.chat
}
extension EnvironmentValues {
    var pacaiRoom: NanoMuseTab {
        get { self[PacaiRoomKey.self] }
        set { self[PacaiRoomKey.self] = newValue }
    }
}
