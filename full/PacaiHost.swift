// 小趴菜 · GPL-3.0-or-later
import SwiftUI
import UIKit

struct PacaiHost: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        let locale = context.environment.locale
        return PacaiMakeController({
            UIHostingController(rootView: PacaiContentView()
                .environmentObject(ShareCoordinator.shared)
                .environment(\.locale, locale))
        }, { args in PacaiFlow.shared.dispatch(args) })
    }
    func updateUIViewController(_ controller: UIViewController, context: Context) {}
    static func dismantleUIViewController(_ controller: UIViewController, coordinator: ()) {
        PacaiReleaseController(controller)
    }
}

private struct PacaiContentView: View {
    @ObservedObject private var flow = PacaiFlow.shared
    var body: some View {
        NanoMuseRoot()
            .environmentObject(flow)
            .environment(\.colorScheme, .dark)
            .tint(flow.accent)
            .sheet(item: $flow.tool, onDismiss: { flow.publish() }) { tool in
                PacaiDetail(key: tool.id)
                    .preferredColorScheme(.dark)
                    .tint(flow.accent)
                    .presentationDragIndicator(.visible)
            }
    }
}

struct PacaiTool: Identifiable { let id: String }

/// Only appearance and transient navigation live here. The store, chat VM,
/// provider registry, scheduler, document library and permissions stay upstream.
@MainActor
final class PacaiFlow: ObservableObject {
    static let shared = PacaiFlow()
    @Published var tool: PacaiTool?
    @Published private(set) var preferences: [String: Any] = [:]
    private var room = "chat"
    private var hidden = false
    private var side = false
    private var studio = false
    private let key = "pacai.presentation.5"
    private let legacy = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("pacai-v2.json")
    private let allowed: Set<String> = ["petName", "petSize", "skin", "showPet", "accent", "backdrop", "haze", "motion", "haptics"]

    private init() {
        if let saved = UserDefaults.standard.dictionary(forKey: key) {
            preferences = saved
        } else if FileManager.default.fileExists(atPath: legacy.path) {
            let file = legacy
            Task.detached(priority: .utility) {
                guard let data = try? Data(contentsOf: file),
                      let old = try? JSONSerialization.jsonObject(with: data) as? [String:Any] else { return }
                let values = old.filter { ["petName","petSize","skin","showPet","accent","backdrop","haze","motion","haptics"].contains($0.key) }
                guard let payload = try? JSONSerialization.data(withJSONObject: values) else { return }
                await PacaiFlow.shared.restore(payload)
            }
        }
    }

    private func restore(_ payload: Data) {
        guard preferences.isEmpty, let old = try? JSONSerialization.jsonObject(with: payload) as? [String:Any] else { return }
        preferences = old
        UserDefaults.standard.set(old, forKey: key)
        publish("appearance")
    }
    var nickname: String { preferences["petName"] as? String ?? "小趴菜" }
    var diameter: CGFloat { CGFloat((preferences["petSize"] as? NSNumber)?.doubleValue ?? 66) }
    var showPet: Bool { preferences["showPet"] as? Bool ?? true }
    var theme: Int { preferences["backdrop"] as? Int ?? 0 }
    var haze: Double { (preferences["haze"] as? NSNumber)?.doubleValue ?? 1 }
    var animate: Bool { preferences["motion"] as? Bool ?? true }
    var accent: Color {
        let c = preferences["accent"] as? Int ?? 0xffd8fc88
        return Color(red: Double((c >> 16) & 255)/255, green: Double((c >> 8) & 255)/255, blue: Double(c & 255)/255)
    }
    func sync(_ tab: NanoMuseTab, hidden: Bool, side: Bool) {
        room = tab.rawValue
        self.hidden = hidden
        self.side = side
        publish()
    }
    func studioFace(_ active: Bool) {
        guard active != studio else { return }
        studio = active
        publish()
    }
    private var state: [String:Any] {
        ["room": room, "hidden": hidden, "side": side, "studio": studio, "prefs": preferences,
         "legacy": FileManager.default.fileExists(atPath: legacy.path)]
    }
    func publish(_ command: String = "") {
        var info = state
        info["command"] = command
        NotificationCenter.default.post(name: Notification.Name("PacaiState"), object: info)
    }
    func settings() { publish("settings") }

    func dispatch(_ args: [String:Any]) -> [String:Any] {
        let action = args["action"] as? String ?? ""
        switch action {
        case "load": return state
        case "model": return ["label": NanoMuseModelSlots.line(.chat) ?? "选择模型"]
        case "save":
            preferences = args.filter { allowed.contains($0.key) }
            UserDefaults.standard.set(preferences, forKey: key)
        case "select", "agent":
            NotificationCenter.default.post(name: Notification.Name("PacaiPick"), object: action == "agent" ? "agent" : args["room"] as? String ?? "")
        case "open":
            if let route = args["route"] as? String { tool = PacaiTool(id: route) }
        case "export":
            if FileManager.default.fileExists(atPath: legacy.path) { tool = PacaiTool(id: "export") }
        case "hermes": return installHermes(args)
        default: break
        }
        return state
    }
    var archive: URL { legacy }

    private func installHermes(_ args: [String:Any]) -> [String:Any] {
        guard let root = args["root"] as? String, let url = URL(string: root),
              url.scheme == "https", url.host != nil, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil,
              let token = args["token"] as? String, !token.isEmpty,
              let model = args["model"] as? String, !model.isEmpty else { return ["error":"网关配置无效"] }
        let store = ProviderConfigStore.shared
        if store.instances.contains(where: { $0.customBaseURL == root && $0.label.hasPrefix("Hermes ·") }) {
            return ["error":"此网关已添加，请在模型服务商中管理"]
        }
        let instance = ProviderInstance(label: "Hermes · " + (url.host ?? ""), providerType: .openAI,
            credentialType: .apiKey, customBaseURL: root, appendV1Suffix: true)
        ProviderKeychainHelper.saveAPIKey(token, instanceId: instance.id)
        guard ProviderKeychainHelper.loadAPIKey(instanceId: instance.id) == token else {
            return ["error":"钥匙串写入失败，请检查自签权限"]
        }
        store.addInstance(instance)
        let entry = ModelEntry(providerInstanceId: instance.id,
            model: LLMModel(id: model, displayName: model, provider: instance.providerType.rawValue), isCustom: true)
        if !store.addEntry(entry) && !store.entries(for: instance.id).contains(where: { $0.model.id == model }) {
            store.removeInstance(instance.id)
            ProviderKeychainHelper.deleteAPIKey(instanceId: instance.id)
            return ["error":"无法添加模型，请检查型号"]
        }
        NanoMuseModelSlots.use(.chat, providerId: instance.id, model: model)
        return ["ok":true]
    }
}

private struct PacaiArchive: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [PacaiFlow.shared.archive], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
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
        case "export": PacaiArchive()
        case "setup":
            NanoMuseFirstRunView(onStart: { dismiss() }, onSettings: { setupSettings = true })
                .sheet(isPresented: $setupSettings) {
                    NavigationStack { NanoMuseSettingsHomeView(onAllSettings: { allSettings = true }) }
                        .sheet(isPresented: $allSettings) { NanoMuseClassicCover(wantsSettings: true) }
                }
        case "chatModel":
            NavigationStack { NanoMuseSlotPickerView(slot: .chat, onPick: { dismiss() }) }
        case "terminal": NavigationStack { ISHTerminalView() }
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

/// Match the Pocket background with a static, clipped image. No second animation loop.
struct PacaiCanvas: View {
    @ObservedObject private var flow = PacaiFlow.shared
    private static let aurora = UIImage(contentsOfFile: Bundle.main.bundlePath + "/Frameworks/App.framework/flutter_assets/assets/aurora.png")

    var body: some View {
        GeometryReader { bounds in
            ZStack(alignment: .top) {
                Color(red: 9/255.0, green: 14/255.0, blue: 16/255.0)
                if flow.theme == 0, let art = Self.aurora {
                    Image(uiImage: art).resizable().scaledToFill()
                        .frame(width: bounds.size.width, height: bounds.size.height * 0.65)
                        .clipped()
                        .mask(LinearGradient(colors: [.white, .white, .clear], startPoint: .top, endPoint: .bottom))
                        .opacity(flow.haze * 0.32)
                } else if flow.theme == 1 {
                    Color.black
                } else {
                    RadialGradient(colors: [flow.theme == 2 ? Color.purple : Color.cyan, .clear],
                                   center: UnitPoint(x: 0.75, y: 0.15), startRadius: 0, endRadius: bounds.size.width)
                        .opacity(flow.haze * 0.26)
                }
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}
