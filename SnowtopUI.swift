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
    @Published var launchAtLogin: Bool = LaunchAtLoginService.shared.isEnabled
    @Published var canMoveToApplications: Bool = AppInstallService.canOfferMoveToApplications()

    var onClearSnow: (() -> Void)?
    var onResetShovel: (() -> Void)?
    var onResetSnowman: (() -> Void)?
    var onResetPet: (() -> Void)?
    var onOpenCustomizer: (() -> Void)?
    var onThrowSnowball: (() -> Void)?
    var onSpawnSnowmanPair: (() -> Void)?
    var onTriggerLiveEvent: (() -> Void)?
    var onHidePopover: (() -> Void)?
    var onShowPopover: (() -> Void)?
    var onMoveToApplications: (() -> Void)?

    func refreshApps() {
        openApps = currentOpenTargetApps()
        if !openApps.contains(where: { $0.pid == selectedReportPID }) {
            selectedReportPID = openApps.first?.pid ?? 0
        }
        launchAtLogin = LaunchAtLoginService.shared.isEnabled
        canMoveToApplications = AppInstallService.canOfferMoveToApplications()
    }

    func setLoginItem(_ enabled: Bool) {
        _ = LaunchAtLoginService.shared.setEnabled(enabled)
        launchAtLogin = LaunchAtLoginService.shared.isEnabled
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

private func themeAccentColor(_ theme: WeatherTheme) -> Color {
    switch theme {
    case .snow: return Color(red: 0.22, green: 0.68, blue: 0.98)
    case .rain: return Color(red: 0.08, green: 0.62, blue: 0.94)
    case .autumn: return Color(red: 0.90, green: 0.43, blue: 0.12)
    case .desert: return Color(red: 0.85, green: 0.60, blue: 0.16)
    }
}

struct SnowtopPopoverView: View {
    @ObservedObject var prefs = SnowPreferences.shared
    @ObservedObject var exclusions = ExclusionStore.shared
    @ObservedObject var updateStore = UpdateStateStore.shared
    @ObservedObject var vm: PopoverViewModel

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            if vm.canMoveToApplications {
                Divider()
                moveToApplicationsBanner
            }
            if let info = updateStore.availableUpdate {
                Divider()
                updateNotificationBanner(info)
            }
            Divider()
            Picker("Раздел", selection: $vm.tab) {
                ForEach(PopoverTab.allCases) { t in
                    Text(t.rawValue).tag(t)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 14)
            .padding(.top, 9)
            .padding(.bottom, 7)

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
        .frame(width: 356, height: popoverHeight)
    }

    private var popoverHeight: CGFloat {
        var h: CGFloat = 746
        if updateStore.availableUpdate != nil { h += 74 }
        if vm.canMoveToApplications { h += 58 }
        return h
    }

    private var moveToApplicationsBanner: some View {
        HStack(alignment: .center, spacing: 9) {
            Image(systemName: "folder.fill.badge.plus")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.accentColor)

            VStack(alignment: .leading, spacing: 2) {
                Text("Запущено из временной папки")
                    .font(.system(size: 11.5, weight: .semibold))
                Text("Перенесите в «Программы», чтобы не пропало после перезагрузки.")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button("Перенести") {
                vm.onMoveToApplications?()
            }
            .controlSize(.small)
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.accentColor.opacity(0.10))
    }

    private func updateNotificationBanner(_ info: UpdateReleaseInfo) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.orange)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text("Обновите сборку до v\(info.version)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.primary)
                Text(info.notice)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            if updateStore.isInstalling {
                ProgressView()
                    .controlSize(.small)
                    .padding(.top, 4)
            } else {
                Button("Обновить") {
                    Updater.installAvailable(info)
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12))
    }

    private var headerBar: some View {
        let th = prefs.theme
        return HStack(spacing: 10) {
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
                Text(prefs.isEnabled ? th.activeStatusText : th.pausedStatusText)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Toggle("Активно", isOn: $prefs.isEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .help(prefs.isEnabled ? th.pauseActionTitle : th.resumeActionTitle)
            Button("Выйти") {
                NSApp.terminate(nil)
            }
            .controlSize(.small)
            .buttonStyle(.bordered)
            .help("Выйти из Snowtop (⌘Q)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var weatherTab: some View {
        let th = prefs.theme
        let accent = themeAccentColor(th)
        return VStack(alignment: .leading, spacing: 11) {
            // 1. Season / Weather Theme Switcher
            VStack(alignment: .leading, spacing: 5) {
                Text("Сезон и атмосфера")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.secondary)

                HStack(spacing: 6) {
                    ForEach(WeatherTheme.allCases) { item in
                        let selected = (prefs.theme == item)
                        let itemAccent = themeAccentColor(item)
                        Button {
                            prefs.theme = item
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: NSImage(systemSymbolName: item.symbolName, accessibilityDescription: nil) != nil ? item.symbolName : item.fallbackSymbolName)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(selected ? itemAccent : .secondary)
                                Text(item.title)
                                    .font(.system(size: 11, weight: selected ? .semibold : .medium))
                                    .foregroundColor(selected ? .primary : .secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(selected ? itemAccent.opacity(0.15) : Color.primary.opacity(0.04))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(selected ? itemAccent.opacity(0.65) : Color.primary.opacity(0.08), lineWidth: selected ? 1.2 : 1)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 2. Direction Presets + Fine Angle / Wind Slider
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Направление и наклон")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text(directionStatusLabel)
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 5) {
                    ForEach(WeatherDirectionPreset.allCases) { preset in
                        let active = (prefs.activeDirectionPreset == preset)
                        Button {
                            prefs.applyDirectionPreset(preset)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: preset.symbolName)
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(preset.title)
                                    .font(.system(size: 11, weight: active ? .semibold : .regular))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(active ? accent.opacity(0.16) : Color.primary.opacity(0.04))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(active ? accent.opacity(0.6) : Color.primary.opacity(0.08), lineWidth: 1)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Slider(
                    value: Binding(
                        get: { prefs.wind },
                        set: { newVal in
                            if prefs.gustyWind { prefs.gustyWind = false }
                            prefs.wind = newVal
                        }
                    ),
                    in: -SnowPreferences.maxWindMagnitude...SnowPreferences.maxWindMagnitude,
                    step: 0.1
                )
            }

            // 3. Intensity & Pile Height Sliders
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(th.intensityTitle)
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text(intensityLabel)
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundColor(.secondary)
                }
                Slider(value: $prefs.flakeLimit, in: 60...480, step: 20)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(th.pileTitle)
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text("\(Int(prefs.maxDrift)) pt")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundColor(.secondary)
                }
                Slider(value: $prefs.maxDrift, in: 5...18, step: 1)
            }

            Divider()

            // 4. Seasonal Props & Dock Toggles
            VStack(alignment: .leading, spacing: 6) {
                Toggle(th.dockToggleTitle, isOn: $prefs.dockSnow)
                    .font(.system(size: 11.5, weight: .medium))

                Toggle(th.toolToggleTitle, isOn: $prefs.showShovel)
                    .font(.system(size: 11.5, weight: .medium))

                Toggle(th.mascotToggleTitle, isOn: $prefs.showSnowman)
                    .font(.system(size: 11.5, weight: .medium))

                Toggle("Котёнок-питомец (следит за мышкой)", isOn: $prefs.showPet)
                    .font(.system(size: 11.5, weight: .medium))

                HStack(spacing: 10) {
                    Toggle("Авто-уборщик", isOn: $prefs.autoCleaner)
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer(minLength: 4)
                    Toggle("События", isOn: $prefs.liveEvents)
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer(minLength: 4)
                    Toggle("Звуки", isOn: $prefs.soundEnabled)
                        .font(.system(size: 11.5, weight: .medium))
                }

                HStack(spacing: 8) {
                    Toggle("Свайп мышью", isOn: $prefs.cursorSweep)
                        .font(.system(size: 11, weight: .medium))
                    Spacer(minLength: 2)
                    Toggle("Танцы", isOn: $prefs.musicDance)
                        .font(.system(size: 11, weight: .medium))
                    Spacer(minLength: 2)
                    Toggle("Иней/Радуга", isOn: $prefs.atmosphereFX)
                        .font(.system(size: 11, weight: .medium))
                }

                HStack(spacing: 8) {
                    Toggle("Пауза на созвоне", isOn: $prefs.autoPauseMeetings)
                        .font(.system(size: 11, weight: .medium))
                    Spacer(minLength: 4)
                    Toggle("Погода за окном", isOn: $prefs.liveWeatherSync)
                        .font(.system(size: 11, weight: .medium))
                }
            }

            HStack(spacing: 5) {
                Button {
                    vm.onOpenCustomizer?()
                } label: {
                    Label("Стиль", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)

                Button {
                    vm.onThrowSnowball?()
                } label: {
                    Label(th.throwActionTitle, systemImage: th.throwActionSymbol)
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
                .help("Option (⌥) + клик в любом месте экрана")

                Button {
                    vm.onSpawnSnowmanPair?()
                } label: {
                    Label("Снеговик+", systemImage: "figure.stand")
                }
                .controlSize(.small)
                .help("Сбросить пару снежков для сборки снеговика (или Option + Shift + клик)")

                Button {
                    vm.onTriggerLiveEvent?()
                } label: {
                    Image(systemName: "wand.and.stars")
                }
                .controlSize(.small)
                .help("Запустить живое событие (Санта / Йети / Эльфы / Кораблик)")
            }

            HStack(spacing: 8) {
                Button {
                    vm.onClearSnow?()
                } label: {
                    let sym = NSImage(systemSymbolName: th.clearButtonSymbol, accessibilityDescription: nil) != nil ? th.clearButtonSymbol : "wind"
                    Label(th.clearButtonTitle, systemImage: sym)
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.regular)

                Button {
                    prefs.showShovel = true
                    prefs.showSnowman = true
                    prefs.showPet = true
                    vm.onResetShovel?()
                    vm.onResetSnowman?()
                    vm.onResetPet?()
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
        .padding(.top, 4)
    }

    private var directionStatusLabel: String {
        if prefs.gustyWind {
            return "Живые порывы"
        }
        if abs(prefs.wind) <= 0.08 {
            return "Вертикально (0.0)"
        }
        let dir = prefs.wind < 0 ? "Влево" : "Вправо"
        return String(format: "%@ (%.1f)", dir, abs(prefs.wind))
    }

    private var intensityLabel: String {
        switch prefs.theme {
        case .snow:
            switch prefs.flakeLimit {
            case ..<150: return "Тихий (\(Int(prefs.flakeLimit)))"
            case ..<330: return "Умеренный (\(Int(prefs.flakeLimit)))"
            default: return "Метель (\(Int(prefs.flakeLimit)))"
            }
        case .rain:
            switch prefs.flakeLimit {
            case ..<150: return "Морось (\(Int(prefs.flakeLimit)))"
            case ..<330: return "Дождь (\(Int(prefs.flakeLimit)))"
            default: return "Ливень (\(Int(prefs.flakeLimit)))"
            }
        case .autumn:
            switch prefs.flakeLimit {
            case ..<150: return "Редкий (\(Int(prefs.flakeLimit)))"
            case ..<330: return "Парковый (\(Int(prefs.flakeLimit)))"
            default: return "Вихрь листвы (\(Int(prefs.flakeLimit)))"
            }
        case .desert:
            switch prefs.flakeLimit {
            case ..<150: return "Позёмка (\(Int(prefs.flakeLimit)))"
            case ..<330: return "Самум (\(Int(prefs.flakeLimit)))"
            default: return "Песчаная буря (\(Int(prefs.flakeLimit)))"
            }
        }
    }

    private var exclusionsTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Поверх исключённых приложений погода и фигурки скрываются:")
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)

            if exclusions.entries.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "checkmark.rectangle.stack")
                        .font(.system(size: 20))
                        .foregroundColor(.secondary)
                    Text("Исключений пока нет")
                        .font(.system(size: 12, weight: .medium))
                    Text("Эффекты работают на всех открытых окнах. Добавьте приложение ниже, чтобы отключить погоду для него.")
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

                Button("Выбрать .app...") {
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
                Button("Файл...") {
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
                .frame(height: 84)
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
            if let info = updateStore.availableUpdate {
                Button(updateStore.isInstalling ? "Обновление..." : "Обновить до v\(info.version)") {
                    if !updateStore.isInstalling {
                        Updater.installAvailable(info)
                    }
                }
                .buttonStyle(.link)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(.orange)
            } else {
                Button("Обновления") {
                    vm.onHidePopover?()
                    Updater.check(silent: false)
                }
                .buttonStyle(.link)
                .font(.system(size: 11.5))
            }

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
