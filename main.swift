import Cocoa
import SwiftUI
import ServiceManagement

let repo = "LookForExcuses/snowtop"
let appVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.1.0"
let dockSurfaceID = -900_001

struct Flake { var x: CGFloat; var y: CGFloat; var r: CGFloat; var vy: CGFloat; var ph: CGFloat; var sw: CGFloat }
struct Win { var id: Int; var rect: CGRect; var pid: Int32 = 0; var real: CGRect = .zero; var excluded = false; var isDock = false; var zi = 0 }

var maxPile: CGFloat { CGFloat(SnowPreferences.shared.maxDrift) }
var piles: [Int: [CGFloat]] = [:]
var flakes: [Flake] = []
var wins: [Win] = []
var frame = 0
let skipOwners: Set<String> = ["Window Server", "Dock", "Control Center", "Notification Center", "Snowtop", "Screenshot", "BetterDisplay", "Spotlight", "MyNotch"]
let myPID = ProcessInfo.processInfo.processIdentifier

var menuBarH: CGFloat = 33

// MARK: - Dock capsule geometry detector (cached 1 Hz)
private var cachedDockRect: CGRect? = nil
private var lastDockCheckTime: TimeInterval = 0

func queryAXDockListRect() -> CGRect? {
    guard AXIsProcessTrusted(),
          let dockApp = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
        return nil
    }
    let el = AXUIElementCreateApplication(dockApp.processIdentifier)
    AXUIElementSetMessagingTimeout(el, 0.15)
    var kidsRef: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, kAXChildrenAttribute as CFString, &kidsRef) == .success,
          let kids = kidsRef as? [AXUIElement] else { return nil }
    for k in kids {
        var roleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(k, kAXRoleAttribute as CFString, &roleRef) == .success,
           (roleRef as? String) == "AXList" {
            var posRef: CFTypeRef?, sizeRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(k, kAXPositionAttribute as CFString, &posRef) == .success,
               AXUIElementCopyAttributeValue(k, kAXSizeAttribute as CFString, &sizeRef) == .success {
                var p = CGPoint.zero, s = CGSize.zero
                if AXValueGetValue(posRef as! AXValue, .cgPoint, &p),
                   AXValueGetValue(sizeRef as! AXValue, .cgSize, &s),
                   s.width > 120, s.height > 36 {
                    return CGRect(origin: p, size: s)
                }
            }
        }
    }
    return nil
}

func estimateDockCapsule(screen sc: NSScreen) -> CGRect? {
    let bottomInset = sc.visibleFrame.minY - sc.frame.minY
    guard bottomInset >= 32 else { return nil }
    let d = UserDefaults(suiteName: "com.apple.dock")
    let orient = d?.string(forKey: "orientation") ?? "bottom"
    guard orient == "bottom" else { return nil }
    let tile = max(32, CGFloat(d?.double(forKey: "tilesize") ?? 58))
    let pApps = (d?.array(forKey: "persistent-apps") as? [[String: Any]]) ?? []
    var persistentBIDs = Set<String>()
    for item in pApps {
        if let td = item["tile-data"] as? [String: Any],
           let bid = td["bundle-identifier"] as? String {
            persistentBIDs.insert(bid)
        }
    }
    let runningRegular = NSWorkspace.shared.runningApplications.filter {
        $0.activationPolicy == .regular && $0.bundleIdentifier != "com.apple.finder"
    }
    let extraRunning = runningRegular.filter { !persistentBIDs.contains($0.bundleIdentifier ?? "") }
    let others = d?.array(forKey: "persistent-others")?.count ?? 0
    let showRecents = d?.object(forKey: "show-recents") as? Bool ?? true
    let recents = showRecents ? ((d?.array(forKey: "recent-apps")?.count) ?? 0) : 0
    let iconCount = 1 + pApps.count + extraRunning.count + recents + 1 + others
    let seps = (recents > 0 ? 1 : 0) + 1
    let capsuleH = min(bottomInset - 4, tile + 19)
    let rawW = CGFloat(iconCount) * (tile + 8) + CGFloat(seps) * 18 + 16
    let capsuleW = min(sc.frame.width - 32, max(180, rawW))
    let capsuleX = sc.frame.minX + (sc.frame.width - capsuleW) / 2
    let primaryH = NSScreen.screens.first?.frame.height ?? sc.frame.height
    let topY = (primaryH - sc.frame.minY) - 5 - capsuleH
    return CGRect(x: capsuleX, y: topY, width: capsuleW, height: capsuleH)
}

func currentDockCapsule(screen sc: NSScreen) -> CGRect? {
    let now = ProcessInfo.processInfo.systemUptime
    if now - lastDockCheckTime > 1.0 || cachedDockRect == nil {
        lastDockCheckTime = now
        cachedDockRect = queryAXDockListRect() ?? estimateDockCapsule(screen: sc)
    }
    return cachedDockRect
}

func refreshWindows() {
    let primaryScreen = NSScreen.screens.first
    if let sc = primaryScreen { menuBarH = max(0, sc.frame.maxY - sc.visibleFrame.maxY) }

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
        if realRect.width < 80 || realRect.height < 40 { continue }
        if realRect.maxY <= menuBarH + 4 { continue }
        let isExcl = ExclusionStore.shared.isExcluded(bundleID: bundleIDForPID(pid), ownerName: owner)
        var r = realRect
        if r.minY < menuBarH {
            r.size.height -= (menuBarH - r.minY)
            r.origin.y = menuBarH
        }
        out.append(Win(id: id, rect: r, pid: pid, real: realRect, excluded: isExcl, isDock: false, zi: out.count))
    }

    // Add macOS Dock capsule when enabled and no window is fullscreen / fully expanded
    if SnowPreferences.shared.dockSnow,
       let sc = primaryScreen,
       let dockRect = currentDockCapsule(screen: sc) {
        let bottomInset = sc.visibleFrame.minY - sc.frame.minY
        if shouldShowDockSnow(
            screenSize: sc.frame.size,
            menuBarH: menuBarH,
            bottomInset: bottomInset,
            dockRect: dockRect,
            appWindowRects: out.map { $0.real }
        ) {
            out.append(Win(id: dockSurfaceID, rect: dockRect, pid: 0, real: dockRect, excluded: false, isDock: true, zi: out.count))
        }
    }

    wins = out
    let activeIDs = Set(out.filter { !$0.excluded }.map { $0.id })
    for k in piles.keys where !activeIDs.contains(k) { piles[k] = nil }
    for w in out where !w.excluded {
        let n = Int(w.rect.width)
        guard n > 4 else { continue }
        if let p = piles[w.id] {
            if p.count != n {
                let ratio = CGFloat(p.count) / CGFloat(n)
                let gain = (!w.isDock && n < p.count) ? min(ratio, 3.5) : 1
                piles[w.id] = (0..<n).map { p[min(p.count - 1, Int(CGFloat($0) * ratio))] * gain }
            }
        } else {
            piles[w.id] = [CGFloat](repeating: 0, count: n)
        }
    }
}

func drift(_ j: Int, _ id: Int) -> CGFloat {
    let x = CGFloat(j), ph = CGFloat(abs(id) % 97)
    let n = 0.52 + 0.24 * sin(x / 43 + ph) + 0.15 * sin(x / 17 + ph * 2) + 0.09 * sin(x / 89 + ph * 3)
    return max(0.28, min(1, n * 1.12))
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

func covered(_ pt: CGPoint, above idx: Int) -> Bool {
    let limit = min(idx, wins.count)
    let padBase = maxPile + 6
    for i in 0..<limit {
        let w = wins[i]
        if w.isDock { continue }
        let topPad: CGFloat = w.excluded ? padBase : 0
        let r = CGRect(x: w.real.minX, y: w.real.minY - topPad, width: w.real.width, height: w.real.height + topPad)
        if r.contains(pt) { return true }
    }
    return false
}

func isFlakeOverExcludedFrontWindow(_ pt: CGPoint) -> Bool {
    for w in wins where !w.isDock {
        if w.real.insetBy(dx: -2, dy: -2).contains(pt) {
            return w.excluded
        }
    }
    return false
}

func deposit(_ w: Win, _ ix: Int, _ r: CGFloat, _ p: inout [CGFloat]) {
    let inc = r * (w.isDock ? 0.42 : 0.35)
    let edge: CGFloat = w.isDock ? 7 : max(4, min(24, CGFloat(p.count) / 3))
    let capMax = maxPile
    for d in -16...16 {
        let j = ix + d
        if j >= 1 && j < p.count - 1 {
            let cap = capMax * drift(j, w.id) * min(1, CGFloat(min(j, p.count - j)) / edge)
            if p[j] < cap { p[j] = min(cap, p[j] + inc * exp(-CGFloat(d * d) / 72)) }
        }
    }
}

func step(_ bounds: CGRect) {
    let prefs = SnowPreferences.shared
    guard prefs.isEnabled else { return }
    frame += 1
    let limit = Int(prefs.flakeLimit)
    let wind = CGFloat(prefs.wind)
    let spawnChance = limit > 300 ? 1 : 2

    if flakes.count < limit && Int.random(in: 0..<spawnChance) == 0 {
        let r = CGFloat.random(in: 1.2...3.6)
        let padX: CGFloat = abs(wind) * 180
        flakes.append(Flake(x: CGFloat.random(in: (bounds.minX - padX)...(bounds.maxX + padX)), y: bounds.minY - 5, r: r,
                            vy: 0.6 + r * 0.35, ph: .random(in: 0...6.28), sw: .random(in: 0.2...0.7)))
    }
    let winRate = 0.5 * (CGFloat(limit) / 260.0)
    for w in wins.prefix(9) where !w.excluded && CGFloat.random(in: 0..<1) < (w.isDock ? winRate * 1.25 : winRate) * min(1, w.rect.width / 1500) {
        let bandTop: CGFloat = w.isDock ? 140 : 85
        let spawnMinY = max(bounds.minY - 4, w.rect.minY - bandTop)
        let spawnMaxY = w.rect.minY - 10
        guard spawnMinY < spawnMaxY else { continue }
        let pt = CGPoint(x: CGFloat.random(in: (w.rect.minX + 1)...(w.rect.maxX - 1)), y: CGFloat.random(in: spawnMinY...spawnMaxY))
        if !covered(pt, above: w.zi) {
            let r = CGFloat.random(in: 1.2...3.6)
            flakes.append(Flake(x: pt.x, y: pt.y, r: r, vy: 0.6 + r * 0.35, ph: .random(in: 0...6.28), sw: .random(in: 0.2...0.7)))
        }
    }
    var alive: [Flake] = []
    alive.reserveCapacity(flakes.count)
    outer: for var f in flakes {
        let py = f.y
        f.ph += 0.03
        f.x += sin(f.ph) * f.sw + wind
        f.y += f.vy
        if f.y > bounds.maxY + 5 { continue }
        for w in wins {
            guard f.x >= w.real.minX, f.x <= w.real.maxX else { continue }
            if w.excluded {
                if f.y >= w.real.minY && f.y <= w.real.maxY { continue outer }
                continue
            }
            let top = w.rect.minY
            let ix = Int(f.x - w.rect.minX)
            let margin: CGFloat = w.isDock ? 1 : 2
            if f.x > w.rect.minX + margin, f.x < w.rect.maxX - margin, ix >= 0, var p = piles[w.id], ix < p.count {
                let span = driftVerticalSpan(windowTop: top, menuBarH: menuBarH, ix: ix, width: p.count, pileHeight: p[ix], isDock: w.isDock)
                let surf = max(menuBarH, span.upperY)
                if py <= surf && f.y >= surf {
                    if covered(CGPoint(x: f.x, y: top + 1), above: w.zi) { continue }
                    deposit(w, ix, f.r, &p)
                    piles[w.id] = p
                    continue outer
                }
            }
            if f.y > top + (w.isDock ? 14 : 3) && f.y < w.rect.maxY { continue outer }
        }
        alive.append(f)
    }
    flakes = alive
    let capMax = maxPile
    for (k, p) in piles {
        guard p.count > 4 else { continue }
        var q = p
        for j in 1..<(p.count - 1) {
            let smoothed = p[j] * 0.9 + (p[j - 1] + p[j + 1]) * 0.05
            q[j] = smoothed > capMax * 1.35 ? smoothed * 0.985 : smoothed
        }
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
                    if !silent { _ = alert("Snowtop", "У вас установлена актуальная версия (\(appVersion)).") }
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

// MARK: - Shovel (scrapes snow off both windows and the Dock)
let primaryHeight = { NSScreen.screens.first?.frame.height ?? 0 }
let shovelTip = CGPoint(x: 60, y: 14)

final class ShovelView: NSView {
    var angle: CGFloat = 0.0
    var onGrab: (() -> Void)?
    var onRelease: (() -> Void)?
    var dragOffset = CGPoint.zero

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let dx = local.x - shovelTip.x
        let dy = local.y - (shovelTip.y + 12)
        return (dx * dx + dy * dy <= 26 * 26) ? self : nil
    }

    override func draw(_ dirty: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.translateBy(x: shovelTip.x, y: shovelTip.y)
        ctx.rotate(by: angle)
        ctx.scaleBy(x: 0.31, y: 0.31)
        ctx.setShadow(offset: CGSize(width: 1, height: -2), blur: 3, color: NSColor(white: 0, alpha: 0.35).cgColor)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.62, green: 0.42, blue: 0.22, alpha: 1).cgColor)
        ctx.setLineWidth(4); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 0, y: 20)); ctx.addLine(to: CGPoint(x: 0, y: 86)); ctx.strokePath()
        ctx.setStrokeColor(NSColor(calibratedWhite: 0.22, alpha: 1).cgColor)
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
                let span = driftVerticalSpan(windowTop: top, menuBarH: menuBarH, ix: ix, width: p.count, pileHeight: p[ix], isDock: w.isDock)
                attachedID = w.id
                attachDX = t.x - w.rect.minX
                attachDY = min(max(t.y, span.upperY + 2), top + 4) - top
                view.angle = -0.28
                view.needsDisplay = true
                free = false
                return
            }
        }
    }
    func update() {
        let prefs = SnowPreferences.shared
        guard prefs.showShovel && prefs.isEnabled else {
            if window.isVisible { window.orderOut(nil) }
            return
        }
        if attachedID == nil && !dragging && !free,
           let w = wins.first(where: { !$0.excluded && $0.rect.width > 240 && !covered(CGPoint(x: $0.rect.minX + $0.rect.width * 0.65, y: $0.rect.minY + 1), above: $0.zi) }) {
            attachedID = w.id
            attachDX = w.rect.width * (w.isDock ? 0.76 : 0.62)
            attachDY = 2.5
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
        } else if (dragging || free) && !window.isVisible {
            window.orderFrontRegardless()
        }
        guard dragging else { return }
        let t = tip
        let x0 = min(t.x, lastTip?.x ?? t.x) - 8, x1 = max(t.x, lastTip?.x ?? t.x) + 8
        lastTip = t
        for w in wins where !w.excluded {
            guard var p = piles[w.id] else { continue }
            let top = w.rect.minY
            if t.y < top - maxPile - 60 || t.y > top + 44 { continue }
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

// MARK: - Miniature Snowman (stands in the drift on windows or the Dock, draggable & removable)
let snowmanBase = CGPoint(x: 45, y: 12)

final class SnowmanView: NSView {
    var onGrab: (() -> Void)?
    var onRelease: (() -> Void)?
    var dragOffset = CGPoint.zero

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let dx = local.x - snowmanBase.x
        let dy = local.y - (snowmanBase.y + 16)
        return (dx * dx + dy * dy <= 24 * 24) ? self : nil
    }

    override func draw(_ dirty: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.translateBy(x: snowmanBase.x, y: snowmanBase.y)
        ctx.scaleBy(x: 0.84, y: 0.84)

        // Twig arms behind middle snowball
        ctx.setStrokeColor(NSColor(calibratedRed: 0.44, green: 0.28, blue: 0.15, alpha: 1).cgColor)
        ctx.setLineWidth(1.7)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -5, y: 18)); ctx.addLine(to: CGPoint(x: -14, y: 23)); ctx.strokePath()
        ctx.move(to: CGPoint(x: -11, y: 21.5)); ctx.addLine(to: CGPoint(x: -14, y: 25.5)); ctx.strokePath()
        ctx.move(to: CGPoint(x: 5, y: 18)); ctx.addLine(to: CGPoint(x: 14, y: 22.5)); ctx.strokePath()
        ctx.move(to: CGPoint(x: 11, y: 21)); ctx.addLine(to: CGPoint(x: 13.5, y: 25)); ctx.strokePath()

        // Three snowballs (bottom, middle, head) with soft winter shadow
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3, color: NSColor(white: 0, alpha: 0.30).cgColor)
        let snowFill = NSColor(calibratedRed: 0.98, green: 0.99, blue: 1.0, alpha: 1).cgColor
        let snowStroke = NSColor(calibratedRed: 0.74, green: 0.83, blue: 0.94, alpha: 0.9).cgColor
        ctx.setFillColor(snowFill)
        ctx.setStrokeColor(snowStroke)
        ctx.setLineWidth(0.9)

        let balls: [CGRect] = [
            CGRect(x: -9.5, y: -1, width: 19, height: 16.5),
            CGRect(x: -7.2, y: 12, width: 14.4, height: 13),
            CGRect(x: -5.5, y: 22.5, width: 11, height: 10.2)
        ]
        for b in balls {
            ctx.fillEllipse(in: b)
            ctx.strokeEllipse(in: b)
        }
        ctx.restoreGState()

        // Coal buttons on tummy
        ctx.setFillColor(NSColor(calibratedWhite: 0.16, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -1.1, y: 15.5, width: 2.2, height: 2.2))
        ctx.fillEllipse(in: CGRect(x: -1.1, y: 19.2, width: 2.2, height: 2.2))

        // Cozy berry-red scarf + tail
        ctx.setFillColor(NSColor(calibratedRed: 0.82, green: 0.23, blue: 0.24, alpha: 1).cgColor)
        let scarf = CGPath(roundedRect: CGRect(x: -6.0, y: 21.6, width: 12.0, height: 3.2), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil)
        ctx.addPath(scarf); ctx.fillPath()
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: 2.0, y: 22.4))
        tail.addLine(to: CGPoint(x: 5.4, y: 15.8))
        tail.addLine(to: CGPoint(x: 2.6, y: 15.3))
        tail.addLine(to: CGPoint(x: 0.5, y: 22.0))
        tail.closeSubpath()
        ctx.addPath(tail); ctx.fillPath()

        // Coal eyes
        ctx.setFillColor(NSColor(calibratedWhite: 0.12, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -2.8, y: 27.6, width: 1.8, height: 1.8))
        ctx.fillEllipse(in: CGRect(x: 1.3, y: 27.6, width: 1.8, height: 1.8))

        // Carrot nose
        ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.50, blue: 0.14, alpha: 1).cgColor)
        let nose = CGMutablePath()
        nose.move(to: CGPoint(x: 0, y: 27.3))
        nose.addLine(to: CGPoint(x: 6.2, y: 26.2))
        nose.addLine(to: CGPoint(x: 0, y: 25.3))
        nose.closeSubpath()
        ctx.addPath(nose); ctx.fillPath()

        // Tiny spruce-blue top hat with cobalt ribbon
        ctx.setFillColor(NSColor(calibratedRed: 0.11, green: 0.17, blue: 0.26, alpha: 1).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -6.6, y: 31.6, width: 13.2, height: 2.2), cornerWidth: 1.1, cornerHeight: 1.1, transform: nil))
        ctx.fillPath()
        ctx.addPath(CGPath(roundedRect: CGRect(x: -4.4, y: 33.2, width: 8.8, height: 6.4), cornerWidth: 1.4, cornerHeight: 1.4, transform: nil))
        ctx.fillPath()
        ctx.setFillColor(NSColor(calibratedRed: 0.28, green: 0.58, blue: 0.92, alpha: 1).cgColor)
        ctx.fill(CGRect(x: -4.4, y: 33.6, width: 8.8, height: 1.6))
    }

    override func mouseDown(with e: NSEvent) {
        guard let w = window else { return }
        let m = NSEvent.mouseLocation
        dragOffset = CGPoint(x: m.x - w.frame.minX, y: m.y - w.frame.minY)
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

final class Snowman {
    let window: NSWindow
    let view: SnowmanView
    var dragging = false
    var attachedID: Int? = nil
    var attachDX: CGFloat = 0, attachDY: CGFloat = 0
    var free = false

    init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 90, height: 100), styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = false
        window.level = NSWindow.Level(rawValue: 27)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        view = SnowmanView(frame: NSRect(x: 0, y: 0, width: 90, height: 100))
        window.contentView = view
        view.onGrab = { [weak self] in self?.dragging = true; self?.free = true; self?.attachedID = nil }
        view.onRelease = { [weak self] in self?.release() }
        reset()
        window.orderFrontRegardless()
    }

    func reset() {
        attachedID = nil
        free = false
        view.needsDisplay = true
    }

    var foot: CGPoint {
        CGPoint(x: window.frame.minX + snowmanBase.x, y: primaryHeight() - (window.frame.minY + snowmanBase.y))
    }

    func place(foot t: CGPoint) {
        window.setFrameOrigin(NSPoint(x: t.x - snowmanBase.x, y: primaryHeight() - t.y - snowmanBase.y))
    }

    func release() {
        dragging = false
        let t = foot
        for w in wins where !w.excluded {
            if covered(t, above: w.zi) { continue }
            let ix = Int(t.x - w.rect.minX)
            guard let p = piles[w.id], ix >= 10, ix < p.count - 10 else { continue }
            let top = w.rect.minY
            if t.y > top - maxPile - 36 && t.y < top + 28 {
                let span = driftVerticalSpan(windowTop: top, menuBarH: menuBarH, ix: ix, width: p.count, pileHeight: p[ix], isDock: w.isDock)
                attachedID = w.id
                attachDX = t.x - w.rect.minX
                attachDY = min(max(span.upperY + 3, top - 4), top + 2) - top
                free = false
                return
            }
        }
    }

    func update() {
        let prefs = SnowPreferences.shared
        guard prefs.showSnowman && prefs.isEnabled else {
            if window.isVisible { window.orderOut(nil) }
            return
        }
        if attachedID == nil && !dragging && !free,
           let w = wins.first(where: { !$0.excluded && $0.rect.width > 240 && !covered(CGPoint(x: $0.rect.minX + $0.rect.width * 0.28, y: $0.rect.minY + 1), above: $0.zi) }) {
            attachedID = w.id
            attachDX = w.rect.width * (w.isDock ? 0.24 : 0.28)
            attachDY = 1.5
        }
        if let id = attachedID, !dragging {
            guard let w = wins.first(where: { $0.id == id && !$0.excluded }),
                  !covered(CGPoint(x: w.rect.minX + attachDX, y: w.rect.minY + 1), above: w.zi) else {
                attachedID = nil
                window.orderOut(nil)
                return
            }
            if !window.isVisible { window.orderFrontRegardless() }
            var footY = w.rect.minY + attachDY
            if var p = piles[w.id] {
                let c = Int(attachDX)
                let lo = max(1, c - 14), hi = min(p.count - 1, c + 15)
                if lo < hi {
                    for j in lo..<hi { p[j] = max(p[j], 3.4 * exp(-CGFloat((j - c) * (j - c)) / 34)) }
                    piles[w.id] = p
                }
                if c >= 0 && c < p.count {
                    let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: c, width: p.count, pileHeight: p[c], isDock: w.isDock)
                    footY = sp.upperY + 2.5
                }
            }
            place(foot: CGPoint(x: w.rect.minX + attachDX, y: footY))
        } else if (dragging || free) && !window.isVisible {
            window.orderFrontRegardless()
        }
    }
}

class SnowView: NSView {
    var origin = CGPoint.zero
    override var isFlipped: Bool { true }
    override func draw(_ dirty: NSRect) {
        guard SnowPreferences.shared.isEnabled,
              let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clip(to: CGRect(x: 0, y: menuBarH, width: bounds.width, height: max(0, bounds.height - menuBarH)))
        if !blockers.isEmpty {
            let cp = CGMutablePath(); cp.addRect(bounds)
            for b in blockers { cp.addRect(b.offsetBy(dx: -origin.x, dy: -origin.y)) }
            ctx.addPath(cp); ctx.clip(using: .evenOdd)
        }
        for w in wins where !w.excluded {
            guard let p = piles[w.id], (p.max() ?? 0) > 0.25 else { continue }
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 2.5, color: NSColor(white: 0, alpha: 0.22).cgColor)
            ctx.setFillColor(NSColor(calibratedRed: 0.97, green: 0.985, blue: 1, alpha: 0.97).cgColor)
            let x0 = w.rect.minX - origin.x
            let n = p.count, step = w.isDock ? 2 : 3
            var run: [Int] = []
            func flush() {
                if run.count > 1 {
                    var up: [CGPoint] = []
                    var dn: [CGPoint] = []
                    up.reserveCapacity(run.count)
                    dn.reserveCapacity(run.count)
                    for idx in run {
                        let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: idx, width: n, pileHeight: p[idx], isDock: w.isDock)
                        let lx = x0 + CGFloat(idx)
                        up.append(CGPoint(x: lx, y: sp.upperY - origin.y))
                        dn.append(CGPoint(x: lx, y: sp.lowerY - origin.y))
                    }
                    let path = CGMutablePath()
                    path.move(to: up[0])
                    for k in 1..<up.count {
                        let mid = CGPoint(x: (up[k-1].x + up[k].x) / 2, y: (up[k-1].y + up[k].y) / 2)
                        path.addQuadCurve(to: mid, control: up[k-1])
                    }
                    path.addLine(to: up[up.count - 1])
                    path.addLine(to: dn[dn.count - 1])
                    for k in stride(from: dn.count - 1, to: 0, by: -1) {
                        let mid = CGPoint(x: (dn[k].x + dn[k-1].x) / 2, y: (dn[k].y + dn[k-1].y) / 2)
                        path.addQuadCurve(to: mid, control: dn[k])
                    }
                    path.addLine(to: dn[0])
                    path.closeSubpath()
                    ctx.addPath(path); ctx.fillPath()
                }
                run = []
            }
            var j = 0
            while j < n {
                let gx = w.rect.minX + CGFloat(j)
                let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: j, width: n, pileHeight: p[j], isDock: w.isDock)
                if p[j] > 0.15 && !covered(CGPoint(x: gx, y: sp.upperY + 0.5), above: w.zi) && !covered(CGPoint(x: gx, y: sp.lowerY - 0.5), above: w.zi) {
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
    var shovel: Shovel!
    var snowman: Snowman!
    var popover: NSPopover!
    let popoverVM = PopoverViewModel()

    func applicationDidFinishLaunching(_ n: Notification) {
        setupOverlays()
        shovel = Shovel()
        snowman = Snowman()
        setupStatusItemAndPopover()
        refreshWindows()
        Updater.check(silent: true)
        Timer.scheduledTimer(withTimeInterval: 86400, repeats: true) { _ in Updater.check(silent: true) }
        let t = Timer(timeInterval: 1.0 / 120, repeats: true) { _ in self.tick() }
        RunLoop.main.add(t, forMode: .common)
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
            cachedDockRect = nil
            self.setupOverlays()
        }
    }

    func setupStatusItemAndPopover() {
        popoverVM.onClearSnow = { [weak self] in self?.clear() }
        popoverVM.onResetShovel = { [weak self] in self?.resetShovel() }
        popoverVM.onResetSnowman = { [weak self] in self?.resetSnowman() }
        popoverVM.onHidePopover = { [weak self] in self?.popover.performClose(nil) }
        popoverVM.onShowPopover = { [weak self] in self?.showPopover() }

        popover = NSPopover()
        popover.contentSize = NSSize(width: 348, height: 504)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: SnowtopPopoverView(vm: popoverVM))

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = item.button {
            if let img = NSImage(systemSymbolName: "snowflake", accessibilityDescription: "Snowtop") {
                let cfg = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
                let sym = img.withSymbolConfiguration(cfg) ?? img
                sym.isTemplate = true
                btn.image = sym
            } else {
                btn.title = "❄"
            }
            btn.target = self
            btn.action = #selector(statusBarClicked(_:))
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc func statusBarClicked(_ sender: NSStatusBarButton) {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            let prefs = SnowPreferences.shared
            let menu = NSMenu()
            let pauseTitle = prefs.isEnabled ? "Пауза снегопада" : "Включить снегопад"
            menu.addItem(withTitle: pauseTitle, action: #selector(toggleSnow), keyEquivalent: "").target = self

            let shovelItem = menu.addItem(withTitle: "Показывать лопатку", action: #selector(toggleShovel), keyEquivalent: "")
            shovelItem.target = self
            shovelItem.state = prefs.showShovel ? .on : .off

            let snowmanItem = menu.addItem(withTitle: "Показывать снеговичка", action: #selector(toggleSnowman), keyEquivalent: "")
            snowmanItem.target = self
            snowmanItem.state = prefs.showSnowman ? .on : .off

            let dockItem = menu.addItem(withTitle: "Снег на панели Dock", action: #selector(toggleDockSnow), keyEquivalent: "")
            dockItem.target = self
            dockItem.state = prefs.dockSnow ? .on : .off

            menu.addItem(.separator())
            menu.addItem(withTitle: "Стереть сугробы", action: #selector(clear), keyEquivalent: "").target = self
            menu.addItem(withTitle: "Вернуть фигурки на место", action: #selector(resetFigures), keyEquivalent: "").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: "Выйти из Snowtop", action: #selector(quit), keyEquivalent: "q").target = self
            item.menu = menu
            item.button?.performClick(nil)
            item.menu = nil
            return
        }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    func showPopover() {
        guard let btn = item.button else { return }
        popoverVM.refreshApps()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: btn.bounds, of: btn, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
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
        snowman?.update()
        let moved = prev != wins.map { $0.rect } || (shovel?.dragging ?? false) || (snowman?.dragging ?? false)
        tickN += 1
        if tickN % 2 == 0 {
            let all = overlays.map { CGRect(origin: $0.1.origin, size: $0.1.bounds.size) }
            step(all.reduce(first.1.bounds.offsetBy(dx: first.1.origin.x, dy: first.1.origin.y)) { $0.union($1) })
            overlays.forEach { $0.1.needsDisplay = true }
        } else if moved {
            overlays.forEach { $0.1.needsDisplay = true; $0.1.displayIfNeeded() }
        }
    }

    @objc func toggleSnow() {
        SnowPreferences.shared.isEnabled.toggle()
        overlays.forEach { $0.1.needsDisplay = true }
    }
    @objc func toggleShovel() {
        SnowPreferences.shared.showShovel.toggle()
    }
    @objc func toggleSnowman() {
        SnowPreferences.shared.showSnowman.toggle()
    }
    @objc func toggleDockSnow() {
        SnowPreferences.shared.dockSnow.toggle()
        refreshWindows()
        overlays.forEach { $0.1.needsDisplay = true }
    }
    @objc func resetShovel() { shovel.reset() }
    @objc func resetSnowman() { snowman.reset() }
    @objc func resetFigures() {
        SnowPreferences.shared.showShovel = true
        SnowPreferences.shared.showSnowman = true
        shovel.reset()
        snowman.reset()
    }
    @objc func clear() {
        for k in piles.keys { piles[k] = [CGFloat](repeating: 0, count: piles[k]!.count) }
        overlays.forEach { $0.1.needsDisplay = true }
    }
    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let d = AppDelegate()
app.delegate = d
app.run()
