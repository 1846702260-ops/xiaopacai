// 小趴菜 · GPL-3.0-or-later. Built into the nanoMuse application target.
import SwiftUI
import UIKit

struct PocketController: UIViewControllerRepresentable {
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
    @StateObject private var flow = PacaiFlow.shared

    var body: some View {
        NanoMuseRoot()
            .environmentObject(flow)
            .preferredColorScheme(.dark)
            .tint(flow.accent)
            .sheet(item: $flow.tool, onDismiss: { flow.publish() }) { tool in
                PacaiDetail(key: tool.id)
                    .environmentObject(flow)
                    .preferredColorScheme(.dark)
                    .tint(flow.accent)
                    .presentationDragIndicator(.visible)
            }
    }
}

struct PacaiTool: Identifiable { let id: String }

/// One persistent shell owns the five sections and the two chat transports.
/// Only display preferences and local conversation labels cross this boundary.
@MainActor
final class PacaiFlow: ObservableObject {
    static let shared = PacaiFlow()
    func showLocal() { receive("local:" + last) }
    @Published var pocket = true
    @Published var covered = false
    @Published var tool: PacaiTool?
    @Published var titles: [String] = []
    @Published var nickname = "小趴菜"
    @Published var accent = Color(red: 0.847, green: 0.988, blue: 0.533)
    @Published var portrait: UIImage?
    @Published var diameter: CGFloat = 66
    @Published var showPet = true
    @Published var pending = false
    private var skin = -1
    private var color = 0
    private var local = Set<String>(["chat"])
    private var last = "chat"
    private var ready = false
    private var cachedLabel: String?

    func prefersPocket(_ tab: NanoMuseTab) -> Bool { local.contains(tab.rawValue) }
    func select(_ tab: NanoMuseTab, local usePocket: Bool, command: String = "") {
        if usePocket { local.insert(tab.rawValue) } else { local.remove(tab.rawValue) }
        if pocket != usePocket {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            pocket = usePocket
        }
        last = tab.rawValue
        publish(command)
    }
    func publish(_ command: String = "") {
        guard ready else { return }
        if pocket && tool == nil && (last == "chat" || cachedLabel == nil) {
            cachedLabel = NanoMuseModelSlots.line(.chat) ?? ""
        }
        let chat = cachedLabel ?? ""
        NotificationCenter.default.post(name: Notification.Name("PacaiRoom"), object: [
            "model": chat,
            "room": last, "visible": pocket && tool == nil, "command": command
        ] as [String: Any])
    }
    func receive(_ name: String) {
        if name == "ready" { ready = true; publish(); return }
        if name.hasPrefix("state:") {
            guard let data = String(name.dropFirst(6)).data(using: .utf8),
                  let state = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            if let text = state["name"] as? String, nickname != text { nickname = text }
            if let list = state["titles"] as? [String], list != titles { titles = list }
            if let value = state["pet"] as? Bool, value != showPet { showPet = value }
            if let value = state["busy"] as? Bool, value != pending { pending = value }
            if let value = state["size"] as? NSNumber {
                let size = CGFloat(value.doubleValue)
                if size != diameter { diameter = size }
            }
            if let value = state["accent"] as? Int, value != color {
                color = value
                accent = Color(red: Double((value >> 16) & 255)/255,
                               green: Double((value >> 8) & 255)/255,
                               blue: Double(value & 255)/255)
            }
            if let value = state["skin"] as? Int, value != skin {
                skin = value
                portrait = UIImage(named: "PacaiPet\(value)")
            }
            return
        }
        if name == "cover" || name == "reveal" { covered = name == "cover"; return }
        if name == "drawer" || name.hasPrefix("draft:") || name.hasPrefix("local:") || NanoMuseTab(rawValue: name) != nil {
            NotificationCenter.default.post(name: Notification.Name("PacaiPick"), object: name)
            return
        }
        cachedLabel = nil
        tool = PacaiTool(id: name)
        publish()
    }
}

private struct PacaiDetail: View {
    let key: String
    @Environment(\.dismiss) private var dismiss
    @State private var allSettings = false
    @State private var setupSettings = false

    var body: some View {
        destination(key)
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack {
                    Spacer()
                    Button("完成") { dismiss() }
                        .font(.subheadline.bold()).padding(.horizontal, 14).frame(height: 44)
                }.padding(.top, 6).background(.ultraThinMaterial)
            }
    }

    @ViewBuilder private func destination(_ key: String) -> some View {
        switch key {
        case "setup":
            NanoMuseFirstRunView(onStart: { dismiss() }, onSettings: { setupSettings = true })
                .sheet(isPresented: $setupSettings) {
                    NavigationStack { NanoMuseSettingsHomeView(onAllSettings: { allSettings = true }) }
                        .sheet(isPresented: $allSettings) { NanoMuseClassicCover(wantsSettings: true) }
                }
        case "chatModel":
            NavigationStack { NanoMuseSlotPickerView(slot: .chat, onPick: { dismiss() }) }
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
