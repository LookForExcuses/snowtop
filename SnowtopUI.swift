import Cocoa

private var pidBundleCache: [Int32: String] = [:]
func bundleIDForPID(_ pid: Int32) -> String {
    if let cached = pidBundleCache[pid] { return cached }
    let bid = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
    if pid > 0 { pidBundleCache[pid] = bid }
    return bid
}

struct RunningTargetApp {
    var pid: Int32
    var name: String
    var bundleID: String
    var appVersion: String
    var windowID: Int
    var windowRect: CGRect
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
                                       windowID: winfo?.id ?? 0, windowRect: winfo?.rect ?? .zero))
    }

    // 1. All regular running apps (Dock apps across all Spaces / minimized)
    for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
        appendApp(pid: app.processIdentifier, fallbackName: app.localizedName ?? "", running: app)
    }
    // 2. Any other app with an on-screen window (e.g. menu bar utilities with open panels)
    for (pid, info) in winByPID where info.onScreen {
        appendApp(pid: pid, fallbackName: "", running: NSRunningApplication(processIdentifier: pid))
    }

    result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    return result
}

func dumpTopAXElements(pid: Int32, windowRect: CGRect) -> [AXElementDump] {
    guard AXIsProcessTrusted() else { return [] }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.35)
    _ = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    guard let axWins = AXPoller.attr(app, kAXWindowsAttribute) as? [AXUIElement] else { return [] }
    var targetWin: AXUIElement?
    for aw in axWins {
        if let f = AXPoller.frame(aw),
           abs(f.minX - windowRect.minX) < 8 && abs(f.minY - windowRect.minY) < 8 {
            targetWin = aw; break
        }
    }
    guard let aw = targetWin ?? axWins.first else { return [] }
    let axWinRect: CGRect
    if let f = AXPoller.frame(aw) {
        axWinRect = f
    } else {
        axWinRect = windowRect
    }
    var dumps: [AXElementDump] = []
    var budget = 500
    func walkDump(_ e: AXUIElement, _ depth: Int) {
        budget -= 1
        if budget <= 0 || dumps.count >= 40 { return }
        let role = AXPoller.attr(e, kAXRoleAttribute) as? String ?? ""
        if role == "AXWebArea" { return }
        let subrole = AXPoller.attr(e, kAXSubroleAttribute) as? String ?? ""
        if let f = AXPoller.frame(e) {
            if f.height > 0 && f.minY > axWinRect.minY + 140 { return }
            if f.minY >= axWinRect.minY, f.minY <= axWinRect.minY + 120, f.width >= 16, f.height >= 12 {
                dumps.append(AXElementDump(role: role, subrole: subrole, frame: f))
            }
        }
        if depth >= 8 { return }
        guard let kids = AXPoller.attr(e, kAXChildrenAttribute) as? [AXUIElement] else { return }
        for k in kids { walkDump(k, depth + 1) }
    }
    walkDump(aw, 0)
    return dumps
}

// MARK: - Settings (Exclusions) Window
final class SettingsWindowController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    static let shared = SettingsWindowController()
    private var window: NSWindow?
    private var tableView: NSTableView!
    private var runningPopup: NSPopUpButton!
    private var openApps: [RunningTargetApp] = []

    func show() {
        if window == nil { buildWindow() }
        reloadOpenApps()
        tableView.reloadData()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    private func buildWindow() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 360),
                         styleMask: [.titled, .closable],
                         backing: .buffered, defer: false)
        w.title = "Snowtop — Настройки и исключения"
        w.isReleasedWhenClosed = false
        w.level = .floating

        let content = NSView(frame: w.contentView!.bounds)
        content.autoresizingMask = [.width, .height]
        w.contentView = content

        let titleLabel = NSTextField(labelWithString: "Исключения (приложения, на которых снег не падает):")
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.frame = NSRect(x: 20, y: 318, width: 440, height: 20)
        content.addSubview(titleLabel)

        let scroll = NSScrollView(frame: NSRect(x: 20, y: 100, width: 440, height: 208))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        tableView = NSTableView(frame: scroll.bounds)
        let colName = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        colName.title = "Приложение"
        colName.width = 190
        let colBid = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("bid"))
        colBid.title = "Bundle ID"
        colBid.width = 230
        tableView.addTableColumn(colName)
        tableView.addTableColumn(colBid)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.usesAlternatingRowBackgroundColors = true
        scroll.documentView = tableView
        content.addSubview(scroll)

        runningPopup = NSPopUpButton(frame: NSRect(x: 20, y: 58, width: 280, height: 28), pullsDown: false)
        content.addSubview(runningPopup)

        let addRunningBtn = NSButton(title: "Добавить открытое", target: self, action: #selector(addSelectedOpenApp))
        addRunningBtn.bezelStyle = .rounded
        addRunningBtn.frame = NSRect(x: 306, y: 58, width: 154, height: 28)
        content.addSubview(addRunningBtn)

        let chooseFinderBtn = NSButton(title: "Выбрать .app…", target: self, action: #selector(chooseFromApplications))
        chooseFinderBtn.bezelStyle = .rounded
        chooseFinderBtn.frame = NSRect(x: 20, y: 18, width: 140, height: 28)
        content.addSubview(chooseFinderBtn)

        let removeBtn = NSButton(title: "Удалить выбранное", target: self, action: #selector(removeSelected))
        removeBtn.bezelStyle = .rounded
        removeBtn.frame = NSRect(x: 168, y: 18, width: 160, height: 28)
        content.addSubview(removeBtn)

        let refreshBtn = NSButton(title: "↻ Обновить список", target: self, action: #selector(reloadOpenAppsAction))
        refreshBtn.bezelStyle = .rounded
        refreshBtn.frame = NSRect(x: 334, y: 18, width: 126, height: 28)
        content.addSubview(refreshBtn)

        window = w
    }

    private func reloadOpenApps() {
        openApps = currentOpenTargetApps().filter {
            !ExclusionStore.shared.isExcluded(bundleID: $0.bundleID, ownerName: $0.name)
        }
        runningPopup.removeAllItems()
        if openApps.isEmpty {
            runningPopup.addItem(withTitle: "Нет открытых приложений")
            runningPopup.isEnabled = false
        } else {
            runningPopup.isEnabled = true
            for a in openApps {
                let title = a.bundleID.isEmpty ? a.name : "\(a.name) (\(a.bundleID))"
                runningPopup.addItem(withTitle: title)
            }
        }
    }

    @objc private func reloadOpenAppsAction() { reloadOpenApps() }

    @objc private func addSelectedOpenApp() {
        let idx = runningPopup.indexOfSelectedItem
        guard openApps.indices.contains(idx) else { return }
        let a = openApps[idx]
        ExclusionStore.shared.add(AppEntry(bundleID: a.bundleID, name: a.name))
        refreshWindows()
        tableView.reloadData()
        reloadOpenApps()
    }

    @objc private func chooseFromApplications() {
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
            tableView.reloadData()
            reloadOpenApps()
        }
    }

    @objc private func removeSelected() {
        let row = tableView.selectedRow
        guard row >= 0 else { return }
        ExclusionStore.shared.remove(at: row)
        refreshWindows()
        tableView.reloadData()
        reloadOpenApps()
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        ExclusionStore.shared.entries.count
    }

    func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
        let e = ExclusionStore.shared.entries[row]
        if tableColumn?.identifier.rawValue == "name" { return e.name }
        return e.bundleID.isEmpty ? "—" : e.bundleID
    }
}

// MARK: - Bug Report Window
final class BugReportWindowController: NSObject {
    static let shared = BugReportWindowController()
    private var window: NSWindow?
    private var appPopup: NSPopUpButton!
    private var commentView: NSTextView!
    private var previewView: NSImageView!
    private var statusLabel: NSTextField!
    private var diagPreviewView: NSTextView!

    private var openApps: [RunningTargetApp] = []
    private var screenshotImage: NSImage?

    func show() {
        let apps = currentOpenTargetApps()
        if window == nil { buildWindow() }
        openApps = apps
        populateApps()
        updateDiagPreview()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    private func buildWindow() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: 500),
                         styleMask: [.titled, .closable],
                         backing: .buffered, defer: false)
        w.title = "Snowtop — Отправить баг-репорт по приложению"
        w.isReleasedWhenClosed = false
        w.level = .floating

        let c = NSView(frame: w.contentView!.bounds)
        c.autoresizingMask = [.width, .height]
        w.contentView = c

        let appLbl = NSTextField(labelWithString: "1. В каком приложении проблема со снегом:")
        appLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        appLbl.frame = NSRect(x: 20, y: 462, width: 340, height: 18)
        c.addSubview(appLbl)

        appPopup = NSPopUpButton(frame: NSRect(x: 20, y: 430, width: 390, height: 28), pullsDown: false)
        appPopup.target = self
        appPopup.action = #selector(appSelectionChanged)
        c.addSubview(appPopup)

        let refreshBtn = NSButton(title: "↻ Обновить", target: self, action: #selector(refreshAppsAction))
        refreshBtn.bezelStyle = .rounded
        refreshBtn.frame = NSRect(x: 416, y: 430, width: 104, height: 28)
        c.addSubview(refreshBtn)

        let shotLbl = NSTextField(labelWithString: "2. Скриншот (скопируется в буфер обмена для вставки ⌘V в GitHub):")
        shotLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        shotLbl.frame = NSRect(x: 20, y: 398, width: 500, height: 18)
        c.addSubview(shotLbl)

        let captureAreaBtn = NSButton(title: "📸 Снять область экрана", target: self, action: #selector(captureInteractive))
        captureAreaBtn.bezelStyle = .rounded
        captureAreaBtn.frame = NSRect(x: 20, y: 364, width: 185, height: 28)
        c.addSubview(captureAreaBtn)

        let pickFileBtn = NSButton(title: "Выбрать файл…", target: self, action: #selector(pickScreenshotFile))
        pickFileBtn.bezelStyle = .rounded
        pickFileBtn.frame = NSRect(x: 210, y: 364, width: 130, height: 28)
        c.addSubview(pickFileBtn)

        let clearShotBtn = NSButton(title: "Убрать", target: self, action: #selector(clearScreenshot))
        clearShotBtn.bezelStyle = .rounded
        clearShotBtn.frame = NSRect(x: 345, y: 364, width: 75, height: 28)
        c.addSubview(clearShotBtn)

        previewView = NSImageView(frame: NSRect(x: 430, y: 344, width: 90, height: 52))
        previewView.imageFrameStyle = .grayBezel
        previewView.imageScaling = .scaleProportionallyUpOrDown
        c.addSubview(previewView)

        statusLabel = NSTextField(labelWithString: "Скриншот не прикреплён")
        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.frame = NSRect(x: 20, y: 342, width: 400, height: 16)
        c.addSubview(statusLabel)

        let commentLbl = NSTextField(labelWithString: "3. Что не так (например: «снег висит над вкладками» или «перекрывает кнопки»):")
        commentLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        commentLbl.frame = NSRect(x: 20, y: 314, width: 500, height: 18)
        c.addSubview(commentLbl)

        let commentScroll = NSScrollView(frame: NSRect(x: 20, y: 234, width: 500, height: 74))
        commentScroll.hasVerticalScroller = true
        commentScroll.borderType = .bezelBorder
        commentView = NSTextView(frame: commentScroll.bounds)
        commentView.font = .systemFont(ofSize: 12)
        commentView.isRichText = false
        commentScroll.documentView = commentView
        c.addSubview(commentScroll)

        let diagLbl = NSTextField(labelWithString: "Автоматически собранные данные окна и AX-элементов:")
        diagLbl.font = .systemFont(ofSize: 11, weight: .medium)
        diagLbl.textColor = .secondaryLabelColor
        diagLbl.frame = NSRect(x: 20, y: 208, width: 500, height: 16)
        c.addSubview(diagLbl)

        let diagScroll = NSScrollView(frame: NSRect(x: 20, y: 62, width: 500, height: 142))
        diagScroll.hasVerticalScroller = true
        diagScroll.borderType = .bezelBorder
        diagPreviewView = NSTextView(frame: diagScroll.bounds)
        diagPreviewView.font = .monospacedSystemFont(ofSize: 10.5, weight: .regular)
        diagPreviewView.isEditable = false
        diagPreviewView.isRichText = false
        diagScroll.documentView = diagPreviewView
        c.addSubview(diagScroll)

        let excludeQuickBtn = NSButton(title: "Добавить приложение в исключения", target: self, action: #selector(excludeCurrentApp))
        excludeQuickBtn.bezelStyle = .rounded
        excludeQuickBtn.frame = NSRect(x: 20, y: 16, width: 245, height: 32)
        c.addSubview(excludeQuickBtn)

        let sendBtn = NSButton(title: "Создать репорт на GitHub →", target: self, action: #selector(submitReport))
        sendBtn.bezelStyle = .rounded
        sendBtn.keyEquivalent = "\r"
        sendBtn.frame = NSRect(x: 310, y: 16, width: 210, height: 32)
        c.addSubview(sendBtn)

        window = w
    }

    private func populateApps() {
        appPopup.removeAllItems()
        if openApps.isEmpty {
            appPopup.addItem(withTitle: "Нет открытых окон")
            appPopup.isEnabled = false
        } else {
            appPopup.isEnabled = true
            for a in openApps {
                let bid = a.bundleID.isEmpty ? "" : " — \(a.bundleID)"
                appPopup.addItem(withTitle: "\(a.name)\(bid)")
            }
        }
    }

    @objc private func refreshAppsAction() {
        openApps = currentOpenTargetApps()
        populateApps()
        updateDiagPreview()
    }

    @objc private func appSelectionChanged() {
        updateDiagPreview()
    }

    private func buildCurrentDiagnostic() -> AppReportDiagnostic {
        let osVer = ProcessInfo.processInfo.operatingSystemVersionString
        let idx = appPopup.indexOfSelectedItem
        guard openApps.indices.contains(idx) else {
            return AppReportDiagnostic(appName: "Unknown", bundleID: "", appVersion: "",
                                       windowFrame: .zero, axTrusted: AXIsProcessTrusted(),
                                       ledgesOn: ledgesOn, detectedLedgesCount: 0,
                                       topAXElements: [], snowtopVersion: appVersion, macOSVersion: osVer)
        }
        let a = openApps[idx]
        let ledgesCnt = axLedges[a.windowID]?.count ?? 0
        let axEls = dumpTopAXElements(pid: a.pid, windowRect: a.windowRect)
        return AppReportDiagnostic(appName: a.name, bundleID: a.bundleID, appVersion: a.appVersion,
                                   windowFrame: a.windowRect, axTrusted: AXIsProcessTrusted(),
                                   ledgesOn: ledgesOn, detectedLedgesCount: ledgesCnt,
                                   topAXElements: axEls, snowtopVersion: appVersion, macOSVersion: osVer)
    }

    private func updateDiagPreview() {
        let diag = buildCurrentDiagnostic()
        diagPreviewView.string = diag.formatMarkdown(comment: commentView.string, hasScreenshotInClipboard: screenshotImage != nil)
    }

    @objc private func captureInteractive() {
        window?.orderOut(nil)
        let tmpFile = FileManager.default.temporaryDirectory.appendingPathComponent("snowtop-bug-\(UUID().uuidString).png")
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-i", "-x", tmpFile.path]
            try? p.run()
            p.waitUntilExit()
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                self.window?.makeKeyAndOrderFront(nil)
                if FileManager.default.fileExists(atPath: tmpFile.path),
                   let img = NSImage(contentsOf: tmpFile) {
                    self.setScreenshot(img)
                }
                try? FileManager.default.removeItem(at: tmpFile)
            }
        }
    }

    @objc private func pickScreenshotFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url, let img = NSImage(contentsOf: url) {
            setScreenshot(img)
        }
    }

    @objc private func clearScreenshot() {
        screenshotImage = nil
        previewView.image = nil
        statusLabel.stringValue = "Скриншот не прикреплён"
        updateDiagPreview()
    }

    private func setScreenshot(_ img: NSImage) {
        screenshotImage = img
        previewView.image = img
        statusLabel.stringValue = "✓ Скриншот готов (при отправке скопируется в буфер для вставки ⌘V)"
        updateDiagPreview()
    }

    @objc private func excludeCurrentApp() {
        let idx = appPopup.indexOfSelectedItem
        guard openApps.indices.contains(idx) else { return }
        let a = openApps[idx]
        ExclusionStore.shared.add(AppEntry(bundleID: a.bundleID, name: a.name))
        refreshWindows()
        statusLabel.stringValue = "✓ «\(a.name)» добавлено в исключения (снег для него отключён)"
    }

    @objc private func submitReport() {
        let diag = buildCurrentDiagnostic()
        let hasShot = screenshotImage != nil
        if let img = screenshotImage, let tiff = img.tiffRepresentation {
            let pb = NSPasteboard.general
            pb.clearContents()
            if let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
                pb.setData(png, forType: .png)
            } else {
                pb.writeObjects([img])
            }
        }
        guard let url = diag.makeGitHubIssueURL(repo: repo, comment: commentView.string, hasScreenshotInClipboard: hasShot) else { return }
        NSWorkspace.shared.open(url)
        if hasShot {
            _ = Updater.alert("Скриншот скопирован в буфер обмена",
                              "В открывшемся окне GitHub нажмите ⌘V (Cmd+V) в поле описания, чтобы вставить скриншот, и нажмите «Submit new issue».",
                              ok: "Понятно")
        }
        window?.close()
    }
}
