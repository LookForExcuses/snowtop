import Cocoa
import SwiftUI
import ServiceManagement

private var pidBundleCache: [Int32: String] = [:]
func bundleIDForPID(_ pid: Int32) -> String {
    if let cached = pidBundleCache[pid] { return cached }
    let bid = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
    if pid > 0 { pidBundleCache[pid] = bid }
    return bid
}

struct RunningTargetApp: Identifiable, Hashable {
    var pid: Int32
    var name: String
    var bundleID: String
    var appVersion: String
    var windowID: Int
    var windowRect: CGRect
    var bundleURL: URL?
    var id: Int32 { pid }
}

func appIcon(bundleID: String, bundleURL: URL? = nil) -> NSImage {
    if let url = bundleURL {
        return NSWorkspace.shared.icon(forFile: url.path)
    }
    if !bundleID.isEmpty, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
        return NSWorkspace.shared.icon(forFile: url.path)
    }
    return NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil) ?? NSImage()
}

func currentOpenTargetApps() -> [RunningTargetApp] {
    let list = (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]]) ?? []
    var winByPID: [Int32: (id: Int, rect: CGRect, onScreen: Bool)] = [:]
    var seenPIDs = Set<Int32>()
    var result: [RunningTargetApp] = []

    for w in list {
        let layer = (w[kCGWindowLayer as String] as? Int) ?? 99
        let owner = (w[kCGWindowOwnerName as String] as? String) ?? ""
        let pid = (w[kCGWindowOwnerPID as String] as? Int32) ?? 0
        guard layer >= 0, layer <= 8, !skipOwners.contains(owner),
              pid != myPID, pid > 0,
              let b = w[kCGWindowBounds as String] as? [String: CGFloat],
              let id = w[kCGWindowNumber as String] as? Int else { continue }
        let r = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
        if r.width < 80 || r.height < 40 { continue }
        let onScreen = (w[kCGWindowIsOnscreen as String] as? Bool) ?? false
        if let existing = winByPID[pid] {
            if onScreen && !existing.onScreen { winByPID[pid] = (id, r, true) }
        } else {
            winByPID[pid] = (id, r, onScreen)
        }
    }

    func appendApp(pid: Int32, fallbackName: String, running: NSRunningApplication?) {
        guard !seenPIDs.contains(pid), pid != myPID else { return }
        let name = running?.localizedName ?? fallbackName
        guard !name.isEmpty, !skipOwners.contains(name) else { return }
        let bid = running?.bundleIdentifier ?? ""
        if bid.hasPrefix("com.apple.") && bid != "com.apple.Safari" && bid != "com.apple.finder" && bid != "com.apple.Notes" && bid != "com.apple.Terminal" && running?.activationPolicy != .regular {
            return
        }
        seenPIDs.insert(pid)
        var ver = ""
        if let url = running?.bundleURL, let bundle = Bundle(url: url) {
            ver = (bundle.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
        }
        let winfo = winByPID[pid]
        result.append(RunningTargetApp(pid: pid, name: name, bundleID: bid, appVersion: ver,
                                       windowID: winfo?.id ?? 0, windowRect: winfo?.rect ?? .zero,
                                       bundleURL: running?.bundleURL))
    }

    for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
        appendApp(pid: app.processIdentifier, fallbackName: app.localizedName ?? "", running: app)
    }
    for (pid, info) in winByPID where info.onScreen {
        appendApp(pid: pid, fallbackName: "", running: NSRunningApplication(processIdentifier: pid))
    }

    result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    return result
}

enum PopoverTab: String, CaseIterable, Identifiable {
    case weather = "Погода"
    case exclusions = "Исключения"
    case report = "Репорт"
    var id: String { rawValue }
}

final class PopoverViewModel: ObservableObject {
    @Published var tab: PopoverTab = .weather
    @Published var openApps: [RunningTargetApp] = []
    @Published var selectedReportPID: Int32 = 0
    @Published var reportComment: String = ""
    @Published var screenshot: NSImage? = nil
    @Published var statusMessage: String = ""
    @Published var launchAtLogin: Bool = (SMAppService.mainApp.status == .enabled)

    var onClearSnow: (() -> Void)?
    var onResetShovel: (() -> Void)?
    var onResetSnowman: (() -> Void)?
    var onHidePopover: (() -> Void)?
    var onShowPopover: (() -> Void)?

    func refreshApps() {
        openApps = currentOpenTargetApps()
        if !openApps.contains(where: { $0.pid == selectedReportPID }) {
            selectedReportPID = openApps.first?.pid ?? 0
        }
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
    }

    func setLoginItem(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("login item error: \(error)")
        }
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
    }

    func pickAppFromFinder() {
        onHidePopover?()
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.title = "Выберите приложение для исключения"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK {
            for url in panel.urls {
                let bundle = Bundle(url: url)
                let bid = bundle?.bundleIdentifier ?? ""
                let name = (bundle?.infoDictionary?["CFBundleDisplayName"] as? String)
                    ?? (bundle?.infoDictionary?["CFBundleName"] as? String)
                    ?? url.deletingPathExtension().lastPathComponent
                ExclusionStore.shared.add(AppEntry(bundleID: bid, name: name))
            }
            refreshWindows()
            refreshApps()
        }
    }

    func captureScreenshotArea() {
        onHidePopover?()
        let tmpFile = FileManager.default.temporaryDirectory.appendingPathComponent("snowtop-shot-\(UUID().uuidString).png")
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-i", "-x", tmpFile.path]
            try? p.run()
            p.waitUntilExit()
            DispatchQueue.main.async {
                if FileManager.default.fileExists(atPath: tmpFile.path),
                   let img = NSImage(contentsOf: tmpFile) {
                    self.screenshot = img
                    self.statusMessage = "Скриншот готов. При отправке он скопируется в буфер (Cmd+V)."
                }
                try? FileManager.default.removeItem(at: tmpFile)
                self.onShowPopover?()
            }
        }
    }

    func pickScreenshotFile() {
        onHidePopover?()
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url, let img = NSImage(contentsOf: url) {
            screenshot = img
            statusMessage = "Файл прикреплён. При отправке он скопируется в буфер (Cmd+V)."
        }
    }

    func submitBugReport() {
        let osVer = ProcessInfo.processInfo.operatingSystemVersionString
        let target = openApps.first(where: { $0.pid == selectedReportPID })
        let diag = AppReportDiagnostic(
            appName: target?.name ?? "Unknown",
            bundleID: target?.bundleID ?? "",
            appVersion: target?.appVersion ?? "",
            windowFrame: target?.windowRect ?? .zero,
            menuBarHeight: menuBarH,
            snowtopVersion: appVersion,
            macOSVersion: osVer
        )
        let hasShot = (screenshot != nil)
        if let img = screenshot, let tiff = img.tiffRepresentation {
            let pb = NSPasteboard.general
            pb.clearContents()
            if let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                pb.setData(png, forType: .png)
            } else {
                pb.writeObjects([img])
            }
        }
        guard let url = diag.makeGitHubIssueURL(repo: repo, comment: reportComment, hasScreenshotInClipboard: hasShot) else { return }
        onHidePopover?()
        NSWorkspace.shared.open(url)
        if hasShot {
            _ = Updater.alert(
                "Скриншот скопирован в буфер обмена",
                "В открывшемся окне GitHub нажмите Cmd+V в поле описания, чтобы вставить скриншот, и отправьте репорт.",
                ok: "Понятно"
            )
        }
    }
}

struct SnowtopPopoverView: View {
    @ObservedObject var prefs = SnowPreferences.shared
    @ObservedObject var exclusions = ExclusionStore.shared
    @ObservedObject var vm: PopoverViewModel

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            Picker("Раздел", selection: $vm.tab) {
                ForEach(PopoverTab.allCases) { t in
                    Text(t.rawValue).tag(t)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 8)

            Group {
                switch vm.tab {
                case .weather:
                    weatherTab
                case .exclusions:
                    exclusionsTab
                case .report:
                    reportTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            Divider()
            footerBar
        }
        .frame(width: 348, height: 504)
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 34, height: 34)
                .cornerRadius(8)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text("Snowtop")
                        .font(.system(size: 14, weight: .semibold))
                    Text("v\(appVersion)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                }
                Text(prefs.isEnabled ? "Снег идёт поверх окон" : "Снегопад на паузе")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Toggle("Снегопад", isOn: $prefs.isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
                .help(prefs.isEnabled ? "Поставить снег на паузу" : "Включить снег")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var weatherTab: some View {
        VStack(alignment: .leading, spacing: 13) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Интенсивность снега")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text(intensityLabel)
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundColor(.secondary)
                }
                Slider(value: $prefs.flakeLimit, in: 60...460, step: 20)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Высота сугробов")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text("\(Int(prefs.maxDrift)) pt")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundColor(.secondary)
                }
                Slider(value: $prefs.maxDrift, in: 5...18, step: 1)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Боковой ветер")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    if abs(prefs.wind) > 0.04 {
                        Button("Штиль") { prefs.wind = 0 }
                            .buttonStyle(.link)
                            .font(.system(size: 11))
                    } else {
                        Text("Штиль")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }
                Slider(value: $prefs.wind, in: -1.2...1.2, step: 0.1)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Toggle("Снег на панели Dock (когда окна скрыты)", isOn: $prefs.dockSnow)
                    .font(.system(size: 12, weight: .medium))

                Toggle("Маленькая лопатка для чистки снега", isOn: $prefs.showShovel)
                    .font(.system(size: 12, weight: .medium))

                Toggle("Маленький снеговичок в сугробе", isOn: $prefs.showSnowman)
                    .font(.system(size: 12, weight: .medium))
            }

            HStack(spacing: 8) {
                Button {
                    vm.onClearSnow?()
                } label: {
                    Label("Стереть сугробы", systemImage: "wind.snow")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.regular)

                Button {
                    prefs.showShovel = true
                    prefs.showSnowman = true
                    vm.onResetShovel?()
                    vm.onResetSnowman?()
                } label: {
                    Label("Вернуть фигурки", systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.regular)
            }

            Toggle("Запускать при входе в систему", isOn: Binding(
                get: { vm.launchAtLogin },
                set: { vm.setLoginItem($0) }
            ))
            .font(.system(size: 12))
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private var intensityLabel: String {
        switch prefs.flakeLimit {
        case ..<140: return "Тихий (\(Int(prefs.flakeLimit)))"
        case ..<320: return "Умеренный (\(Int(prefs.flakeLimit)))"
        default: return "Метель (\(Int(prefs.flakeLimit)))"
        }
    }

    private var exclusionsTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Поверх исключённых приложений снег и лопатка скрываются:")
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)

            if exclusions.entries.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "checkmark.rectangle.stack")
                        .font(.system(size: 20))
                        .foregroundColor(.secondary)
                    Text("Исключений пока нет")
                        .font(.system(size: 12, weight: .medium))
                    Text("Снег ложится на все открытые окна. Добавьте приложение ниже, чтобы отключить снег для него.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(exclusions.entries) { entry in
                            HStack(spacing: 8) {
                                Image(nsImage: appIcon(bundleID: entry.bundleID))
                                    .resizable()
                                    .frame(width: 22, height: 22)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(entry.name)
                                        .font(.system(size: 12, weight: .medium))
                                        .lineLimit(1)
                                    if !entry.bundleID.isEmpty {
                                        Text(entry.bundleID)
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Button {
                                    exclusions.remove(entry)
                                    refreshWindows()
                                    vm.refreshApps()
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("Убрать \(entry.name) из исключений")
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.05)))
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }

            HStack(spacing: 8) {
                Menu {
                    let candidates = vm.openApps.filter { !exclusions.isExcluded(bundleID: $0.bundleID, ownerName: $0.name) }
                    if candidates.isEmpty {
                        Text("Все запущенные приложения уже добавлены")
                    } else {
                        ForEach(candidates) { app in
                            Button {
                                exclusions.add(AppEntry(bundleID: app.bundleID, name: app.name))
                                refreshWindows()
                                vm.refreshApps()
                            } label: {
                                Text(app.name)
                            }
                        }
                    }
                } label: {
                    Label("Добавить запущенное", systemImage: "plus.app")
                        .frame(maxWidth: .infinity)
                }

                Button("Выбрать .app…") {
                    vm.pickAppFromFinder()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private var reportTab: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Приложение с проблемой:")
                .font(.system(size: 11.5, weight: .medium))

            HStack(spacing: 6) {
                Picker("Приложение", selection: $vm.selectedReportPID) {
                    if vm.openApps.isEmpty {
                        Text("Нет открытых приложений").tag(Int32(0))
                    } else {
                        ForEach(vm.openApps) { app in
                            Text(app.name).tag(app.pid)
                        }
                    }
                }
                .labelsHidden()

                Button {
                    vm.refreshApps()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Обновить список приложений")
            }

            Text("Скриншот (скопируется в буфер для вставки Cmd+V):")
                .font(.system(size: 11.5, weight: .medium))

            HStack(spacing: 6) {
                Button {
                    vm.captureScreenshotArea()
                } label: {
                    Label("Снять область", systemImage: "camera.viewfinder")
                }
                Button("Файл…") {
                    vm.pickScreenshotFile()
                }
                if let shot = vm.screenshot {
                    Image(nsImage: shot)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 36, height: 24)
                        .clipped()
                        .cornerRadius(4)
                    Button {
                        vm.screenshot = nil
                        vm.statusMessage = ""
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.plain)
                    .help("Удалить скриншот")
                }
            }

            Text("Что выглядит неправильно:")
                .font(.system(size: 11.5, weight: .medium))

            TextEditor(text: $vm.reportComment)
                .font(.system(size: 12))
                .frame(height: 68)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.16), lineWidth: 1))

            if !vm.statusMessage.isEmpty {
                Text(vm.statusMessage)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Button("В исключения") {
                    if let target = vm.openApps.first(where: { $0.pid == vm.selectedReportPID }) {
                        ExclusionStore.shared.add(AppEntry(bundleID: target.bundleID, name: target.name))
                        refreshWindows()
                        vm.statusMessage = "\(target.name) добавлено в исключения."
                    }
                }
                .disabled(vm.openApps.isEmpty)

                Spacer()

                Button("Открыть Issue на GitHub") {
                    vm.submitBugReport()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private var footerBar: some View {
        HStack {
            Button("Обновления") {
                vm.onHidePopover?()
                Updater.check(silent: false)
            }
            .buttonStyle(.link)
            .font(.system(size: 11.5))

            Spacer()

            Button("GitHub") {
                NSWorkspace.shared.open(URL(string: "https://github.com/\(repo)")!)
            }
            .buttonStyle(.link)
            .font(.system(size: 11.5))

            Spacer()

            Button("Выйти") {
                NSApp.terminate(nil)
            }
            .buttonStyle(.link)
            .font(.system(size: 11.5))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }
}
