import Cocoa
import ServiceManagement

let repo = "LookForExcuses/snowtop"
let appVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.0.0"

struct Flake { var x: CGFloat; var y: CGFloat; var r: CGFloat; var vy: CGFloat; var ph: CGFloat; var sw: CGFloat; var target: Int? = nil }
struct Win { var id: Int; var rect: CGRect; var pid: Int32 = 0; var real: CGRect = .zero; var ledge = false; var excluded = false; var zi = 0 }
struct Ledge { var id: Int; var dx: CGFloat; var dy: CGFloat; var w: CGFloat }
var axLedges: [Int: [Ledge]] = [:]
var axSnapshot: [(id: Int, pid: Int32, real: CGRect)] = []
let axLock = NSLock()

let maxPile: CGFloat = 10
var piles: [Int: [CGFloat]] = [:]
var flakes: [Flake] = []
var wins: [Win] = []
var frame = 0
let skipOwners: Set<String> = ["Window Server", "Dock", "Control Center", "Notification Center", "Snowtop", "Screenshot", "BetterDisplay", "Spotlight"]
let myPID = ProcessInfo.processInfo.processIdentifier

var menuBarH: CGFloat = 33
func refreshWindows() {
    if let sc = NSScreen.screens.first { menuBarH = max(0, sc.frame.maxY - sc.visibleFrame.maxY) }

    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return }
    updateBlockers(list)
    var out: [Win] = []
    for w in list {
        let layer = (w[kCGWindowLayer as String] as? Int) ?? 99
        let owner = (w[kCGWindowOwnerName as String] as? String) ?? ""
        let pid = (w[kCGWindowOwnerPID as String] as? Int32) ?? 0
        guard layer >= 0, layer <= 8, !skipOwners.contains(owner),
              pid != myPID,
              (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.1,
              let b = w[kCGWindowBounds as String] as? [String: CGFloat],
              let id = w[kCGWindowNumber as String] as? Int else { continue }
        let realRect = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
        let isExcl = ExclusionStore.shared.isExcluded(bundleID: bundleIDForPID(pid), ownerName: owner)
        var r = realRect
        if !isExcl {
            let lim = menuBarH + maxPile + 2
            if r.minY < lim { r.size.height -= lim - r.minY; r.origin.y = lim }
        }
        if r.width < 80 || r.height < 40 { continue }
        out.append(Win(id: id, rect: r, pid: pid, real: realRect, ledge: false, excluded: isExcl, zi: out.count))
    }
    axLock.lock(); axSnapshot = out.filter { !$0.excluded }.map { ($0.id, $0.pid, $0.real) }; axLock.unlock()
    if axTrusted && ledgesOn {
        for w in out where !w.excluded {
            for l in axLedges[w.id] ?? [] {
                let r = CGRect(x: w.real.minX + l.dx, y: w.real.minY + l.dy, width: l.w, height: 6)
                if r.minY < w.rect.minY { continue }
                out.append(Win(id: l.id, rect: r, pid: w.pid, real: r, ledge: true, excluded: false, zi: w.zi))
            }
        }
    }
    wins = out
    let activeIDs = Set(out.filter { !$0.excluded }.map { $0.id })
    for k in piles.keys where !activeIDs.contains(k) { piles[k] = nil }
    for w in out where !w.excluded {
        let n = Int(w.rect.width)
        if let p = piles[w.id] {
            if p.count != n {
                let ratio = CGFloat(p.count) / CGFloat(n)
                let gain = n < p.count ? min(ratio, 4) : 1
                piles[w.id] = (0..<n).map { p[min(p.count - 1, Int(CGFloat($0) * ratio))] * gain }
            }
        } else { piles[w.id] = [CGFloat](repeating: 0, count: n) }
    }
}

func drift(_ j: Int, _ id: Int) -> CGFloat {
    let x = CGFloat(j), ph = CGFloat(id % 97)
    let n = 0.5 + 0.26 * sin(x / 41 + ph) + 0.16 * sin(x / 15 + ph * 2) + 0.08 * sin(x / 83 + ph * 3)
    return max(0.2, min(1, n * 1.15))
}
var blockers: [CGRect] = []
func updateBlockers(_ list: [[String: Any]]) {
    var out: [CGRect] = []
    for w in list where (w[kCGWindowOwnerName as String] as? String) == "MyNotch" {
        if let b = w[kCGWindowBounds as String] as? [String: CGFloat] {
            let r = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
            if r.height > 60 { out.append(r.insetBy(dx: -6, dy: 0)) }
        }
    }
    if let sc = NSScreen.screens.first, sc.safeAreaInsets.top > 0,
       let l = sc.auxiliaryTopLeftArea, let r = sc.auxiliaryTopRightArea {
        out.append(CGRect(x: l.maxX - 4, y: 0, width: r.minX - l.maxX + 8, height: sc.safeAreaInsets.top))
    }
    blockers = out
}

let cornerR: CGFloat = 10
func corner(_ ix: Int, _ n: Int, _ led: Bool = false) -> CGFloat {
    if led { return 0 }
    let d = CGFloat(min(ix, n - ix))
    if d >= cornerR { return 0 }
    let t = cornerR - d
    return cornerR - (cornerR * cornerR - t * t).squareRoot()
}

func covered(_ pt: CGPoint, above idx: Int) -> Bool {
    let limit = min(idx, wins.count)
    for i in 0..<limit where !wins[i].ledge {
        let w = wins[i]
        let topPad: CGFloat = w.excluded ? (maxPile + 6) : 0
        let minY = min(w.real.minY, w.rect.minY) - topPad
        let r = CGRect(x: w.real.minX, y: minY, width: w.real.width, height: w.real.maxY - minY)
        if r.contains(pt) { return true }
    }
    return false
}

func isFlakeOverExcludedFrontWindow(_ pt: CGPoint) -> Bool {
    for w in wins where !w.ledge {
        if w.real.insetBy(dx: -2, dy: -2).contains(pt) {
            return w.excluded
        }
    }
    return false
}

func deposit(_ w: Win, _ ix: Int, _ r: CGFloat, _ p: inout [CGFloat]) {
    let inc = r * 0.35
    let edge = max(3, min(24, CGFloat(p.count) / 3))
    let top = maxPile * (w.ledge ? 0.55 : 1)
    for d in -16...16 {
        let j = ix + d
        if j >= 1 && j < p.count - 1 {
            let cap = top * drift(j, w.id) * min(1, CGFloat(min(j, p.count - j)) / edge)
            if p[j] < cap { p[j] = min(cap, p[j] + inc * exp(-CGFloat(d * d) / (w.ledge ? 18 : 72))) }
        }
    }
}

func step(_ bounds: CGRect) {
    frame += 1
    if flakes.count < 260 && Int.random(in: 0..<2) == 0 {
        let r = CGFloat.random(in: 1.2...3.6)
        flakes.append(Flake(x: CGFloat.random(in: bounds.minX...bounds.maxX), y: bounds.minY - 5, r: r,
                            vy: 0.6 + r * 0.35, ph: .random(in: 0...6.28), sw: .random(in: 0.2...0.7)))
    }
    for w in wins.prefix(8) where !w.ledge && !w.excluded && CGFloat.random(in: 0..<1) < 0.5 * min(1, w.rect.width / 1500) {
        let spawnMinY = max(bounds.minY, w.rect.minY - 90)
        let spawnMaxY = w.rect.minY - 12
        guard spawnMinY < spawnMaxY else { continue }
        let pt = CGPoint(x: CGFloat.random(in: (w.rect.minX + 2)...(w.rect.maxX - 2)), y: CGFloat.random(in: spawnMinY...spawnMaxY))
        if !covered(pt, above: w.zi) {
            let r = CGFloat.random(in: 1.2...3.6)
            flakes.append(Flake(x: pt.x, y: pt.y, r: r, vy: 0.6 + r * 0.35, ph: .random(in: 0...6.28), sw: .random(in: 0.2...0.7)))
        }
    }
    var ledgeByID: [Int: Win] = [:]
    for w in wins where w.ledge {
        ledgeByID[w.id] = w
        if CGFloat.random(in: 0..<1) < 1.5 * min(1, w.rect.width / 1500), w.rect.width > 6 {
            let pt = CGPoint(x: CGFloat.random(in: (w.rect.minX + 2)...(w.rect.maxX - 2)), y: w.rect.minY - CGFloat.random(in: 6...34))
            if !covered(pt, above: w.zi) {
                let r = CGFloat.random(in: 1.0...2.4)
                flakes.append(Flake(x: pt.x, y: pt.y, r: r, vy: 0.6 + r * 0.3, ph: .random(in: 0...6.28), sw: .random(in: 0.1...0.4), target: w.id))
            }
        }
    }
    var alive: [Flake] = []
    alive.reserveCapacity(flakes.count)
    outer: for var f in flakes {
        let py = f.y
        f.ph += 0.03
        f.x += sin(f.ph) * f.sw
        f.y += f.vy
        if f.y > bounds.maxY + 5 { continue }
        if let t = f.target {
            guard let w = ledgeByID[t], f.x > w.rect.minX + 1, f.x < w.rect.maxX - 1, var p = piles[t] else { continue }
            let ix = Int(f.x - w.rect.minX)
            guard ix >= 0, ix < p.count else { continue }
            let surf = w.rect.minY - p[ix]
            if py <= surf && f.y >= surf {
                deposit(w, ix, f.r, &p); piles[t] = p
                continue outer
            }
            if f.y > w.rect.minY + 6 { continue }
            alive.append(f)
            continue
        }
        for w in wins where !w.ledge {
            guard f.x >= w.real.minX, f.x <= w.real.maxX else { continue }
            if w.excluded {
                if f.y >= w.real.minY && f.y <= w.real.maxY { continue outer }
                continue
            }
            let top = w.rect.minY
            let ix = Int(f.x - w.rect.minX)
            if f.x > w.rect.minX + 2, f.x < w.rect.maxX - 2, ix >= 0, var p = piles[w.id], ix < p.count {
                let surf = top + corner(ix, p.count) - p[ix]
                if py <= surf && f.y >= surf {
                    if covered(CGPoint(x: f.x, y: top + 1), above: w.zi) { continue }
                    deposit(w, ix, f.r, &p)
                    piles[w.id] = p
                    continue outer
                }
                // Flake is in the top gap of a menu-docked front window (e.g. y=33..45): keep falling onto THIS window, don't let background windows eat it
                if f.y >= w.real.minY && f.y < surf && !covered(CGPoint(x: f.x, y: top + 1), above: w.zi) {
                    break
                }
            }
            if f.y > top + 3 && f.y < w.rect.maxY { continue outer }
        }
        alive.append(f)
    }
    flakes = alive
    for (k, p) in piles {
        guard p.count > 4 else { continue }
        var q = p
        for j in 1..<(p.count - 1) { q[j] = p[j] * 0.9 + (p[j - 1] + p[j + 1]) * 0.05 }
        q[0] = 0; q[p.count - 1] = 0
        piles[k] = q
    }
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


// MARK: - Accessibility ledges
var axTrusted = false
let ledgeBand: CGFloat = 64
var ledgesOn = UserDefaults.standard.object(forKey: "ledgesOn") as? Bool ?? true
enum AXPoller {
    static let ledgeRoles: Set<String> = ["AXRadioButton", "AXTextField", "AXSearchField", "AXComboBox", "AXButton", "AXPopUpButton", "AXMenuButton", "AXTabGroup", "AXCheckBox", "AXSegmentedControl"]
    static func attr(_ e: AXUIElement, _ n: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, n as CFString, &v) == .success ? v : nil
    }
    static func frame(_ e: AXUIElement) -> CGRect? {
        guard let pv = attr(e, kAXPositionAttribute), let sv = attr(e, kAXSizeAttribute) else { return nil }
        var p = CGPoint.zero, s = CGSize.zero
        guard AXValueGetValue(pv as! AXValue, .cgPoint, &p), AXValueGetValue(sv as! AXValue, .cgSize, &s) else { return nil }
        return CGRect(origin: p, size: s)
    }
    static func walk(_ e: AXUIElement, _ depth: Int, _ real: CGRect, _ out: inout [CGRect], _ budget: inout Int) {
        budget -= 1
        if budget <= 0 || out.count >= 90 { return }
        let role = attr(e, kAXRoleAttribute) as? String ?? ""
        if role == "AXWebArea" { return }
        if let f = frame(e) {
            if f.height > 0 && f.minY > real.minY + ledgeBand + 30 { return }
            if ledgeRoles.contains(role), f.minY >= real.minY + 6, f.minY <= real.minY + ledgeBand, f.width >= 24, f.width <= real.width * 0.8, f.height >= 16,
               f.minX >= real.minX, f.maxX <= real.maxX {
                let dup = out.contains { abs($0.minY - f.minY) < 3 && min($0.maxX, f.maxX) - max($0.minX, f.minX) > f.width * 0.5 }
                if !dup { out.append(f) }
            }
        }
        if depth >= 9 { return }
        guard let kids = attr(e, kAXChildrenAttribute) as? [AXUIElement] else { return }
        for k in kids { walk(k, depth + 1, real, &out, &budget) }
    }
    static func poll() {
        axTrusted = AXIsProcessTrusted()
        guard axTrusted else { return }
        axLock.lock(); let snap = axSnapshot; axLock.unlock()
        var results: [Int: [Ledge]] = [:]
        let started = Date()
        for pid in Set(snap.prefix(8).map { $0.pid }) {
            if Date().timeIntervalSince(started) > 0.8 { break }
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.25)
            _ = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            guard let axWins = attr(app, kAXWindowsAttribute) as? [AXUIElement] else { continue }
            for aw in axWins {
                guard let f = frame(aw), let cg = snap.first(where: { $0.pid == pid && abs($0.real.minX - f.minX) < 4 && abs($0.real.minY - f.minY) < 4 && abs($0.real.width - f.width) < 4 }) else { continue }
                var found: [CGRect] = []
                var budget = 700
                walk(aw, 0, cg.real, &found, &budget)
                results[cg.id] = found.map { r in
                    let dx = r.minX - cg.real.minX, dy = r.minY - cg.real.minY
                    let key = Int(dx / 3) &* 7919 &+ Int(dy / 3) &* 104729 &+ Int(r.width / 3) &* 31 &+ cg.id &* 1000003
                    return Ledge(id: -Int(truncatingIfNeeded: key.magnitude >> 1) - 1, dx: dx, dy: dy, w: r.width)
                }
            }
        }
        DispatchQueue.main.async { axLedges = results }
    }
    static func start() {
        if !AXIsProcessTrusted() {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
        axTrusted = AXIsProcessTrusted()
        let q = DispatchQueue(label: "snowtop.ax", qos: .utility)
        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in q.async { poll() } }
    }
    static func openSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

// MARK: - Shovel
let primaryHeight = { NSScreen.screens.first?.frame.height ?? 0 }
let shovelTip = CGPoint(x: 60, y: 14)

final class ShovelView: NSView {
    var angle: CGFloat = 0.0
    var onGrab: (() -> Void)?
    var onRelease: (() -> Void)?
    var dragOffset = CGPoint.zero
    override func draw(_ dirty: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.translateBy(x: shovelTip.x, y: shovelTip.y)
        ctx.rotate(by: angle)
        ctx.scaleBy(x: 0.31, y: 0.31)
        ctx.setShadow(offset: CGSize(width: 1, height: -2), blur: 3, color: NSColor(white: 0, alpha: 0.35).cgColor)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.62, green: 0.42, blue: 0.22, alpha: 1).cgColor)
        ctx.setLineWidth(4); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 0, y: 20)); ctx.addLine(to: CGPoint(x: 0, y: 86)); ctx.strokePath()
        ctx.setStrokeColor(NSColor(calibratedWhite: 0.2, alpha: 1).cgColor)
        ctx.setLineWidth(3.5)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -8, y: 80, width: 16, height: 14), cornerWidth: 6, cornerHeight: 6, transform: nil)); ctx.strokePath()
        let blade = CGMutablePath()
        blade.move(to: CGPoint(x: -13, y: 0)); blade.addLine(to: CGPoint(x: 13, y: 0))
        blade.addLine(to: CGPoint(x: 13, y: 16)); blade.addQuadCurve(to: CGPoint(x: 4, y: 26), control: CGPoint(x: 13, y: 24))
        blade.addLine(to: CGPoint(x: -4, y: 26)); blade.addQuadCurve(to: CGPoint(x: -13, y: 16), control: CGPoint(x: -13, y: 24))
        blade.closeSubpath()
        ctx.setFillColor(NSColor(calibratedRed: 0.24, green: 0.52, blue: 0.86, alpha: 1).cgColor)
        ctx.addPath(blade); ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.12, green: 0.3, blue: 0.6, alpha: 1).cgColor)
        ctx.setLineWidth(1.5); ctx.addPath(blade); ctx.strokePath()
        ctx.setFillColor(NSColor(white: 1, alpha: 0.35).cgColor)
        ctx.fill(CGRect(x: -10, y: 3, width: 4, height: 12))
    }
    override func mouseDown(with e: NSEvent) {
        guard let w = window else { return }
        let m = NSEvent.mouseLocation
        dragOffset = CGPoint(x: m.x - w.frame.minX, y: m.y - w.frame.minY)
        angle = 0; needsDisplay = true
        onGrab?()
    }
    override func mouseDragged(with e: NSEvent) {
        guard let w = window else { return }
        let m = NSEvent.mouseLocation
        w.setFrameOrigin(NSPoint(x: m.x - dragOffset.x, y: m.y - dragOffset.y))
    }
    override func mouseUp(with e: NSEvent) { onRelease?() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class Shovel {
    let window: NSWindow
    let view: ShovelView
    var dragging = false
    var attachedID: Int? = nil
    var attachDX: CGFloat = 0, attachDY: CGFloat = 0
    var lastTip: CGPoint? = nil
    var free = false

    init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 130), styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = false
        window.level = NSWindow.Level(rawValue: 27)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        view = ShovelView(frame: NSRect(x: 0, y: 0, width: 120, height: 130))
        window.contentView = view
        view.onGrab = { [weak self] in self?.dragging = true; self?.free = true; self?.attachedID = nil; self?.lastTip = nil }
        view.onRelease = { [weak self] in self?.release() }
        reset()
        window.orderFrontRegardless()
    }
    func reset() {
        let f = NSScreen.screens.first?.frame ?? .zero
        place(tip: CGPoint(x: f.maxX - 90, y: f.height - 140))
        view.angle = 0.0; view.needsDisplay = true
        attachedID = nil; free = false
    }
    var tip: CGPoint {
        CGPoint(x: window.frame.minX + shovelTip.x, y: primaryHeight() - (window.frame.minY + shovelTip.y))
    }
    func place(tip t: CGPoint) {
        window.setFrameOrigin(NSPoint(x: t.x - shovelTip.x, y: primaryHeight() - t.y - shovelTip.y))
    }
    func release() {
        dragging = false
        lastTip = nil
        let t = tip
        for w in wins where !w.excluded {
            if covered(t, above: w.zi) { continue }
            let ix = Int(t.x - w.rect.minX)
            guard let p = piles[w.id], ix >= 4, ix < p.count - 4 else { continue }
            let top = w.rect.minY
            if t.y > top - maxPile - 30 && t.y < top + 24 {
                let surf = top + corner(ix, p.count, w.ledge) - p[ix]
                attachedID = w.id
                attachDX = t.x - w.rect.minX
                attachDY = min(max(t.y, surf + 4), top + 10) - top
                view.angle = -0.28
                view.needsDisplay = true
                free = false
                return
            }
        }
    }
    func update() {
        if attachedID == nil && !dragging && !free,
           let w = wins.first(where: { !$0.excluded && !$0.ledge && $0.rect.width > 300 && !covered(CGPoint(x: $0.rect.minX + $0.rect.width * 0.75, y: $0.rect.minY + 1), above: $0.zi) }) {
            attachedID = w.id
            attachDX = w.rect.width * 0.75
            attachDY = 3
            view.angle = -0.28
            view.needsDisplay = true
        }
        if let id = attachedID, !dragging {
            guard let w = wins.first(where: { $0.id == id && !$0.excluded }),
                  !covered(CGPoint(x: w.rect.minX + attachDX, y: w.rect.minY + 1), above: w.zi) else {
                attachedID = nil
                window.orderOut(nil)
                return
            }
            if !window.isVisible { window.orderFrontRegardless() }
            if var p = piles[w.id] {
                let c = Int(attachDX)
                let lo = max(1, c - 14), hi = min(p.count - 1, c + 15)
                if lo < hi {
                    for j in lo..<hi { p[j] = max(p[j], 3 * exp(-CGFloat((j - c) * (j - c)) / 30)) }
                    piles[w.id] = p
                }
            }
            place(tip: CGPoint(x: w.rect.minX + attachDX, y: w.rect.minY + attachDY))
        } else if dragging && !window.isVisible {
            window.orderFrontRegardless()
        }
        guard dragging else { return }
        let t = tip
        let x0 = min(t.x, lastTip?.x ?? t.x) - 5, x1 = max(t.x, lastTip?.x ?? t.x) + 5
        lastTip = t
        for w in wins {
            guard var p = piles[w.id] else { continue }
            let top = w.rect.minY
            if t.y < top - maxPile - 60 || t.y > top + 40 { continue }
            let keep = max(0, top - t.y)
            var changed = false
            for j in 0..<p.count {
                let gx = w.rect.minX + CGFloat(j)
                if gx >= x0 && gx <= x1 && p[j] > keep + 0.01 { p[j] = keep; changed = true }
            }
            if changed { piles[w.id] = p }
        }
    }
}

class SnowView: NSView {
    var origin = CGPoint.zero
    override var isFlipped: Bool { true }
    override func draw(_ dirty: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clip(to: CGRect(x: 0, y: menuBarH, width: bounds.width, height: max(0, bounds.height - menuBarH)))
        if !blockers.isEmpty {
            let cp = CGMutablePath(); cp.addRect(bounds)
            for b in blockers { cp.addRect(b.offsetBy(dx: -origin.x, dy: -origin.y)) }
            ctx.addPath(cp); ctx.clip(using: .evenOdd)
        }
        for w in wins where !w.excluded {
            guard let p = piles[w.id], (p.max() ?? 0) > 0.3 else { continue }
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 3, color: NSColor(white: 0, alpha: 0.25).cgColor)
            ctx.setFillColor(NSColor(calibratedRed: 0.97, green: 0.98, blue: 1, alpha: 0.97).cgColor)
            let x0 = w.rect.minX - origin.x, top = w.rect.minY - origin.y
            let n = p.count, step = 3
            var run: [Int] = []
            func flush() {
                if run.count > 1 {
                    let up = run.map { CGPoint(x: x0 + CGFloat($0), y: top + corner($0, n, w.ledge) - p[$0]) }
                    let path = CGMutablePath()
                    path.move(to: up[0])
                    for k in 1..<up.count {
                        let mid = CGPoint(x: (up[k-1].x + up[k].x) / 2, y: (up[k-1].y + up[k].y) / 2)
                        path.addQuadCurve(to: mid, control: up[k-1])
                    }
                    path.addLine(to: up[up.count - 1])
                    for i in run.reversed() { path.addLine(to: CGPoint(x: x0 + CGFloat(i), y: top + corner(i, n, w.ledge) + 3)) }
                    path.closeSubpath()
                    ctx.addPath(path); ctx.fillPath()
                }
                run = []
            }
            var j = 0
            while j < n {
                let gx = w.rect.minX + CGFloat(j)
                if p[j] > 0.15 && !covered(CGPoint(x: gx, y: w.rect.minY - 3), above: w.zi) && !covered(CGPoint(x: gx, y: w.rect.minY + 1), above: w.zi) {
                    run.append(j)
                } else { flush() }
                j += step
            }
            flush()
            ctx.restoreGState()
        }
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.9).cgColor)
        ctx.setShadow(offset: .zero, blur: 2, color: NSColor(white: 0, alpha: 0.3).cgColor)
        for f in flakes {
            let pt = CGPoint(x: f.x, y: f.y)
            if isFlakeOverExcludedFrontWindow(pt) { continue }
            let r = f.r
            ctx.fillEllipse(in: CGRect(x: f.x - origin.x - r, y: f.y - origin.y - r, width: r * 2, height: r * 2))
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var overlays: [(NSWindow, SnowView)] = []
    var item: NSStatusItem!
    var loginItem: NSMenuItem!
    var shovel: Shovel!
    var ledgeItem: NSMenuItem!
    func applicationDidFinishLaunching(_ n: Notification) {
        setupOverlays()
        shovel = Shovel()
        AXPoller.start()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "❄️"
        let m = NSMenu()
        ledgeItem = m.addItem(withTitle: "Снег на вкладках и кнопках", action: #selector(toggleLedges), keyEquivalent: "")
        ledgeItem.target = self; ledgeItem.state = ledgesOn ? .on : .off
        m.addItem(withTitle: "Привязка к вкладкам и панелям (доступ)…", action: #selector(axSettings), keyEquivalent: "").target = self
        m.addItem(withTitle: "Вернуть лопату", action: #selector(resetShovel), keyEquivalent: "s").target = self
        m.addItem(withTitle: "Стереть снег", action: #selector(clear), keyEquivalent: "c").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Настройки и исключения…", action: #selector(openSettings), keyEquivalent: ",").target = self
        m.addItem(withTitle: "Отправить баг-репорт…", action: #selector(openBugReport), keyEquivalent: "b").target = self
        m.addItem(.separator())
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
        let t = Timer(timeInterval: 1.0 / 120, repeats: true) { _ in self.tick() }
        RunLoop.main.add(t, forMode: .common)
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
    var tickN = 0
    func tick() {
        guard let first = overlays.first else { return }
        let prev = wins.map { $0.rect }
        refreshWindows()
        shovel?.update()
        let moved = prev != wins.map { $0.rect } || (shovel?.dragging ?? false)
        tickN += 1
        if tickN % 2 == 0 {
            let all = overlays.map { CGRect(origin: $0.1.origin, size: $0.1.bounds.size) }
            step(all.reduce(first.1.bounds.offsetBy(dx: first.1.origin.x, dy: first.1.origin.y)) { $0.union($1) })
            overlays.forEach { $0.1.needsDisplay = true }
        } else if moved {
            overlays.forEach { $0.1.needsDisplay = true; $0.1.displayIfNeeded() }
        }
    }
    @objc func toggleLedges() {
        ledgesOn.toggle(); UserDefaults.standard.set(ledgesOn, forKey: "ledgesOn")
        ledgeItem.state = ledgesOn ? .on : .off
    }
    @objc func axSettings() { AXPoller.openSettings() }
    @objc func openSettings() { SettingsWindowController.shared.show() }
    @objc func openBugReport() { BugReportWindowController.shared.show() }
    @objc func resetShovel() { shovel.reset() }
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
