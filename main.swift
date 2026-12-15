import Cocoa
import ServiceManagement

let repo = "LookForExcuses/snowtop"
let appVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.0.0"

struct Flake { var x: CGFloat; var y: CGFloat; var r: CGFloat; var vy: CGFloat; var ph: CGFloat; var sw: CGFloat }
struct Win { var id: Int; var rect: CGRect }

let maxPile: CGFloat = 16
var piles: [Int: [CGFloat]] = [:]
var flakes: [Flake] = []
var wins: [Win] = []
var frame = 0
let skipOwners: Set<String> = ["Window Server", "Dock", "Control Center", "Notification Center", "Snowtop", "Screenshot", "BetterDisplay", "Spotlight"]
let myPID = ProcessInfo.processInfo.processIdentifier

func refreshWindows() {
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return }
    var out: [Win] = []
    for w in list {
        let layer = (w[kCGWindowLayer as String] as? Int) ?? 99
        let owner = (w[kCGWindowOwnerName as String] as? String) ?? ""
        guard layer >= 0, layer <= 8, !skipOwners.contains(owner),
              (w[kCGWindowOwnerPID as String] as? Int32) != myPID,
              (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.1,
              let b = w[kCGWindowBounds as String] as? [String: CGFloat],
              let id = w[kCGWindowNumber as String] as? Int else { continue }
        let r = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
        if r.width < 80 || r.height < 40 { continue }
        out.append(Win(id: id, rect: r))
    }
    wins = out
    let ids = Set(out.map { $0.id })
    for k in piles.keys where !ids.contains(k) { piles[k] = nil }
    for w in out {
        let n = Int(w.rect.width)
        if var p = piles[w.id] {
            if p.count != n { p = (0..<n).map { $0 < p.count ? p[$0] : 0 }; piles[w.id] = p }
        } else { piles[w.id] = [CGFloat](repeating: 0, count: n) }
    }
}

func covered(_ pt: CGPoint, above idx: Int) -> Bool {
    for i in 0..<idx where wins[i].rect.contains(pt) { return true }
    return false
}

func step(_ bounds: CGRect) {
    frame += 1
    if frame % 2 == 0 { refreshWindows() }
    if flakes.count < 260 && Int.random(in: 0..<2) == 0 {
        let r = CGFloat.random(in: 1.2...3.6)
        flakes.append(Flake(x: CGFloat.random(in: bounds.minX...bounds.maxX), y: bounds.minY - 5, r: r,
                            vy: 0.6 + r * 0.35, ph: .random(in: 0...6.28), sw: .random(in: 0.2...0.7)))
    }
    var alive: [Flake] = []
    alive.reserveCapacity(flakes.count)
    outer: for var f in flakes {
        let py = f.y
        f.ph += 0.03
        f.x += sin(f.ph) * f.sw
        f.y += f.vy
        if f.y > bounds.maxY + 5 { continue }
        for (i, w) in wins.enumerated() {
            let top = w.rect.minY
            let ix = Int(f.x - w.rect.minX)
            guard f.x > w.rect.minX + 8, f.x < w.rect.maxX - 8, ix >= 0, var p = piles[w.id], ix < p.count else { continue }
            let surf = top - p[ix]
            if py <= surf && f.y >= surf {
                if covered(CGPoint(x: f.x, y: top + 1), above: i) { continue }
                let inc = f.r * 0.12
                for d in -3...3 {
                    let j = ix + d
                    if j >= 8 && j < p.count - 8 && p[j] < maxPile { p[j] = min(maxPile, p[j] + inc * (1 - CGFloat(abs(d)) / 4)) }
                }
                for j in max(9, ix - 8)..<min(p.count - 9, ix + 8) {
                    let a = p[j - 1], b = p[j + 1]
                    p[j] += ((a + b) / 2 - p[j]) * 0.25
                }
                piles[w.id] = p
                continue outer
            }
            if f.y > top + 3 && f.y < w.rect.maxY && f.x > w.rect.minX && f.x < w.rect.maxX { continue outer }
        }
        alive.append(f)
    }
    flakes = alive
}


enum Updater {
    static func newer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
    static func alert(_ title: String, _ text: String, ok: String = "OK", cancel: String? = nil) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert(); a.messageText = title; a.informativeText = text
        a.addButton(withTitle: ok); if let c = cancel { a.addButton(withTitle: c) }
        return a.runModal() == .alertFirstButtonReturn
    }
    static func check(silent: Bool) {
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!)
        req.setValue("snowtop", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            DispatchQueue.main.async {
                guard let data = data, let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let tag = j["tag_name"] as? String else {
                    if !silent { _ = alert("Snowtop", "Не удалось проверить обновления.") }
                    return
                }
                let ver = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                guard newer(ver, than: appVersion) else {
                    if !silent { _ = alert("Snowtop", "У вас последняя версия (\(appVersion)).") }
                    return
                }
                let assets = j["assets"] as? [[String: Any]] ?? []
                guard let url = assets.compactMap({ $0["browser_download_url"] as? String }).first(where: { $0.hasSuffix(".zip") }) else { return }
                if alert("Доступна версия \(ver)", "Установить обновление сейчас? Приложение перезапустится.", ok: "Обновить", cancel: "Позже") {
                    install(URL(string: url)!)
                }
            }
        }.resume()
    }
    static func install(_ url: URL) {
        URLSession.shared.downloadTask(with: url) { tmp, _, err in
            DispatchQueue.main.async {
                guard let tmp = tmp else { _ = alert("Snowtop", "Ошибка загрузки: \(err?.localizedDescription ?? "")"); return }
                let fm = FileManager.default
                let dir = fm.temporaryDirectory.appendingPathComponent("snowtop-update-\(UUID().uuidString)")
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                let zip = dir.appendingPathComponent("u.zip"); try? fm.moveItem(at: tmp, to: zip)
                let script = """
                set -e
                cd "\(dir.path)"
                /usr/bin/ditto -x -k u.zip out
                NEW="$(ls -d out/*.app | head -1)"
                /usr/bin/xattr -dr com.apple.quarantine "$NEW" || true
                while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.3; done
                rm -rf "\(Bundle.main.bundlePath)"
                /usr/bin/ditto "$NEW" "\(Bundle.main.bundlePath)"
                /usr/bin/open "\(Bundle.main.bundlePath)"
                """
                let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", script]
                try? p.run()
                NSApp.terminate(nil)
            }
        }.resume()
    }
}

class SnowView: NSView {
    var origin = CGPoint.zero
    override var isFlipped: Bool { true }
    override func draw(_ dirty: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let off = CGAffineTransform(translationX: -origin.x, y: -origin.y)
        for (i, w) in wins.enumerated() {
            guard let p = piles[w.id], (p.max() ?? 0) > 0.3 else { continue }
            ctx.saveGState()
            let clip = CGMutablePath()
            clip.addRect(bounds)
            for j in 0..<i { clip.addRect(wins[j].rect.applying(off)) }
            ctx.addPath(clip); ctx.clip(using: .evenOdd)
            let path = CGMutablePath()
            let x0 = w.rect.minX - origin.x, base = w.rect.minY - origin.y + 1
            path.move(to: CGPoint(x: x0, y: base))
            var j = 0
            while j < p.count { path.addLine(to: CGPoint(x: x0 + CGFloat(j), y: base - p[j])); j += 2 }
            path.addLine(to: CGPoint(x: x0 + CGFloat(p.count), y: base))
            path.closeSubpath()
            ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 3, color: NSColor(white: 0, alpha: 0.25).cgColor)
            ctx.setFillColor(NSColor(calibratedRed: 0.97, green: 0.98, blue: 1, alpha: 0.97).cgColor)
            ctx.addPath(path); ctx.fillPath()
            ctx.restoreGState()
        }
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.9).cgColor)
        ctx.setShadow(offset: .zero, blur: 2, color: NSColor(white: 0, alpha: 0.3).cgColor)
        for f in flakes {
            let r = f.r
            ctx.fillEllipse(in: CGRect(x: f.x - origin.x - r, y: f.y - origin.y - r, width: r * 2, height: r * 2))
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var overlays: [(NSWindow, SnowView)] = []
    var item: NSStatusItem!
    var loginItem: NSMenuItem!
    func applicationDidFinishLaunching(_ n: Notification) {
        setupOverlays()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "❄️"
        let m = NSMenu()
        m.addItem(withTitle: "Стереть снег", action: #selector(clear), keyEquivalent: "c").target = self
        loginItem = m.addItem(withTitle: "Запускать при входе", action: #selector(toggleLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        m.addItem(withTitle: "Проверить обновления (v\(appVersion))", action: #selector(manualUpdate), keyEquivalent: "u").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Выйти", action: #selector(quit), keyEquivalent: "q").target = self
        item.menu = m
        refreshWindows()
        Updater.check(silent: true)
        Timer.scheduledTimer(withTimeInterval: 86400, repeats: true) { _ in Updater.check(silent: true) }
        Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { _ in self.tick() }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in self.setupOverlays() }
    }
    func setupOverlays() {
        overlays.forEach { $0.0.orderOut(nil) }
        overlays = []
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        for s in NSScreen.screens {
            let w = NSWindow(contentRect: s.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false
            w.level = .statusBar; w.ignoresMouseEvents = true
            w.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
            let v = SnowView(frame: NSRect(origin: .zero, size: s.frame.size))
            v.origin = CGPoint(x: s.frame.minX, y: primaryH - s.frame.maxY)
            w.contentView = v
            w.orderFrontRegardless()
            overlays.append((w, v))
        }
    }
    func tick() {
        guard let first = overlays.first else { return }
        let all = overlays.map { CGRect(origin: $0.1.origin, size: $0.1.bounds.size) }
        step(all.reduce(first.1.bounds.offsetBy(dx: first.1.origin.x, dy: first.1.origin.y)) { $0.union($1) })
        overlays.forEach { $0.1.needsDisplay = true }
    }
    @objc func clear() { for k in piles.keys { piles[k] = [CGFloat](repeating: 0, count: piles[k]!.count) } }
    @objc func manualUpdate() { Updater.check(silent: false) }
    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { NSLog("login item: \(error)") }
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let d = AppDelegate()
app.delegate = d
app.run()
