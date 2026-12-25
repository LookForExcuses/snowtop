import Cocoa
import SwiftUI
import ServiceManagement
import Combine
import UserNotifications

let repo = "LookForExcuses/snowtop"
let appVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.2.2"
let dockSurfaceID = -900_001

struct Flake {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat = 0
    var vy: CGFloat
    var r: CGFloat
    var ph: CGFloat
    var sw: CGFloat
    var spin: CGFloat = 0
    var spinSpeed: CGFloat = 0
    var variant: Int = 0
    var depth: Int = 1
}

struct BurstParticle {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var size: CGFloat
    var life: CGFloat
    var maxLife: CGFloat
    var theme: WeatherTheme
    var variant: Int
    var spin: CGFloat
}

struct SurfaceRipple {
    var winID: Int
    var relX: CGFloat
    var age: CGFloat
    var maxRadius: CGFloat
}

struct SettledLeaf {
    var relX: CGFloat
    var size: CGFloat
    var angle: CGFloat
    var variant: Int
}

struct Tumbleweed {
    var winID: Int?
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var radius: CGFloat
    var angle: CGFloat
    var hopPhase: CGFloat
}

struct Win {
    var id: Int
    var rect: CGRect
    var pid: Int32 = 0
    var real: CGRect = .zero
    var excluded = false
    var isDock = false
    var zi = 0
}

var maxPile: CGFloat {
    CGFloat(SnowPreferences.shared.maxDrift) * SnowPreferences.shared.theme.pileCapMultiplier
}
var piles: [Int: [CGFloat]] = [:]
var settledLeaves: [Int: [SettledLeaf]] = [:]
var flakes: [Flake] = []
var bursts: [BurstParticle] = []
var ripples: [SurfaceRipple] = []
var tumbleweeds: [Tumbleweed] = []
var wins: [Win] = []
var frame = 0
var activeMascotRef: Snowman? = nil

let skipOwners: Set<String> = ["Window Server", "Dock", "Control Center", "Notification Center", "Snowtop", "Screenshot", "BetterDisplay", "Spotlight", "MyNotch"]
let myPID = ProcessInfo.processInfo.processIdentifier
var menuBarH: CGFloat = 33

let autumnPalette: [NSColor] = [
    NSColor(calibratedRed: 0.86, green: 0.27, blue: 0.17, alpha: 0.96), // Maple crimson
    NSColor(calibratedRed: 0.95, green: 0.63, blue: 0.08, alpha: 0.96), // Amber gold
    NSColor(calibratedRed: 0.90, green: 0.43, blue: 0.12, alpha: 0.96), // Burnt orange
    NSColor(calibratedRed: 0.78, green: 0.50, blue: 0.14, alpha: 0.96), // Warm ochre
    NSColor(calibratedRed: 0.65, green: 0.23, blue: 0.16, alpha: 0.96)  // Russet wine
]

let sandPalette: [NSColor] = [
    NSColor(calibratedRed: 0.93, green: 0.79, blue: 0.52, alpha: 0.88),
    NSColor(calibratedRed: 0.86, green: 0.68, blue: 0.39, alpha: 0.84),
    NSColor(calibratedRed: 0.96, green: 0.87, blue: 0.65, alpha: 0.82)
]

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

var isMeetingPaused = false
var prevCursorCG: CGPoint? = nil

func refreshWindows() {
    let primaryScreen = NSScreen.screens.first
    if let sc = primaryScreen { menuBarH = max(0, sc.frame.maxY - sc.visibleFrame.maxY) }
    let primarySize = primaryScreen?.frame.size ?? CGSize(width: 1440, height: 900)

    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return }
    updateBlockers(list)
    var out: [Win] = []
    var detectedMeetingFullscreen = false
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
        if shouldAutoPauseForMeetingWindow(ownerName: owner, windowFrame: realRect, screenSize: primarySize) {
            detectedMeetingFullscreen = true
        }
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
    isMeetingPaused = SnowPreferences.shared.autoPauseMeetings && detectedMeetingFullscreen

    wins = out
    let activeIDs = Set(out.filter { !$0.excluded }.map { $0.id })
    for k in piles.keys where !activeIDs.contains(k) { piles[k] = nil }
    for k in settledLeaves.keys where !activeIDs.contains(k) { settledLeaves[k] = nil }
    for w in out where !w.excluded {
        let n = Int(w.rect.width)
        guard n > 4 else { continue }
        if let p = piles[w.id] {
            if p.count != n {
                let ratio = CGFloat(p.count) / CGFloat(n)
                let gain = (!w.isDock && n < p.count) ? min(ratio, 3.5) : 1
                piles[w.id] = (0..<n).map { p[min(p.count - 1, Int(CGFloat($0) * ratio))] * gain }
                if var leaves = settledLeaves[w.id] {
                    let invRatio = 1.0 / max(0.01, ratio)
                    leaves = leaves.compactMap { lf in
                        let nx = lf.relX * invRatio
                        return (nx > 6 && nx < CGFloat(n - 6)) ? SettledLeaf(relX: nx, size: lf.size, angle: lf.angle, variant: lf.variant) : nil
                    }
                    settledLeaves[w.id] = leaves
                }
            }
        } else {
            piles[w.id] = [CGFloat](repeating: 0, count: n)
        }
    }
}

func drift(_ j: Int, _ id: Int, theme: WeatherTheme, wind: CGFloat) -> CGFloat {
    let x = CGFloat(j), ph = CGFloat(abs(id) % 97)
    switch theme {
    case .snow:
        let n = 0.52 + 0.24 * sin(x / 43 + ph) + 0.15 * sin(x / 17 + ph * 2) + 0.09 * sin(x / 89 + ph * 3)
        return max(0.28, min(1, n * 1.12))
    case .rain:
        // Water puddles settle into flat, glossy pools
        let n = 0.78 + 0.11 * sin(x / 68 + ph) + 0.06 * sin(x / 29 + ph * 2)
        return max(0.45, min(1, n))
    case .autumn:
        let n = 0.54 + 0.22 * sin(x / 31 + ph) + 0.18 * sin(x / 13 + ph * 1.7)
        return max(0.30, min(1, n * 1.08))
    case .desert:
        // Asymmetric wind-sculpted desert dunes (barchans)
        let shift = wind * 0.4
        let wave = sin(x / 52 + ph - shift)
        let sharpCrest = wave >= 0 ? pow(wave, 0.75) : -pow(-wave, 1.35)
        let n = 0.56 + 0.28 * sharpCrest + 0.11 * sin(x / 23 + ph * 2.1)
        return max(0.24, min(1, n * 1.12))
    }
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
    let padBase = CGFloat(SnowPreferences.shared.maxDrift) + 6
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

func makeParticle(x: CGFloat, y: CGFloat, theme: WeatherTheme) -> Flake {
    let roll = Int.random(in: 0..<10)
    let depth = roll < 3 ? 0 : (roll < 8 ? 1 : 2)
    let depthScale: CGFloat = depth == 0 ? 0.72 : (depth == 1 ? 1.0 : 1.24)
    switch theme {
    case .snow:
        let r = CGFloat.random(in: 1.1...3.4) * depthScale
        return Flake(x: x, y: y, vy: (0.55 + r * 0.32) * depthScale, r: r, ph: .random(in: 0...6.28), sw: .random(in: 0.2...0.7), depth: depth)
    case .rain:
        let r = CGFloat.random(in: 0.95...2.1) * (depth == 0 ? 0.8 : (depth == 1 ? 1.0 : 1.18))
        return Flake(x: x, y: y, vy: (8.0 + r * 2.5) * depthScale, r: r, ph: .random(in: 0...6.28), sw: 0.05, depth: depth)
    case .autumn:
        let r = CGFloat.random(in: 3.3...5.3) * (depth == 0 ? 0.82 : (depth == 1 ? 1.0 : 1.16))
        return Flake(
            x: x,
            y: y,
            vy: (0.76 + r * 0.15) * depthScale,
            r: r,
            ph: .random(in: 0...6.28),
            sw: .random(in: 0.45...1.05),
            spin: .random(in: 0...6.28),
            spinSpeed: .random(in: -0.07...0.07),
            variant: Int.random(in: 0..<autumnPalette.count),
            depth: depth
        )
    case .desert:
        let r = CGFloat.random(in: 0.95...2.4) * depthScale
        return Flake(
            x: x,
            y: y,
            vy: (1.30 + r * 0.45) * depthScale,
            r: r,
            ph: .random(in: 0...6.28),
            sw: .random(in: 0.25...0.75),
            variant: Int.random(in: 0..<sandPalette.count),
            depth: depth
        )
    }
}

func spawnBurst(at pt: CGPoint, count: Int, theme: WeatherTheme, kickX: CGFloat = 0, upward: CGFloat = 2.0) {
    guard bursts.count < 170 else { return }
    for _ in 0..<count {
        let vx: CGFloat
        let vy: CGFloat
        let sz: CGFloat
        let maxL: CGFloat
        switch theme {
        case .snow:
            vx = kickX * 0.35 + .random(in: -1.6...1.6)
            vy = -.random(in: 0.8...(upward + 1.4))
            sz = .random(in: 1.4...2.8)
            maxL = .random(in: 16...26)
        case .rain:
            vx = kickX * 0.3 + .random(in: -1.9...1.9)
            vy = -.random(in: 1.1...(upward + 1.8))
            sz = .random(in: 1.1...2.1)
            maxL = .random(in: 10...18)
        case .autumn:
            vx = kickX * 0.4 + .random(in: -2.2...2.2)
            vy = -.random(in: 1.0...(upward + 1.9))
            sz = .random(in: 3.0...4.6)
            maxL = .random(in: 22...36)
        case .desert:
            vx = kickX * 0.45 + .random(in: -2.4...2.4)
            vy = -.random(in: 0.5...(upward + 0.9))
            sz = .random(in: 1.5...3.2)
            maxL = .random(in: 16...28)
        }
        bursts.append(BurstParticle(
            x: pt.x,
            y: pt.y,
            vx: vx,
            vy: vy,
            size: sz,
            life: 0,
            maxLife: maxL,
            theme: theme,
            variant: Int.random(in: 0..<5),
            spin: .random(in: 0...6.28)
        ))
    }
}

func deposit(_ w: Win, _ ix: Int, _ f: Flake, theme: WeatherTheme, wind: CGFloat, _ p: inout [CGFloat]) {
    let baseInc: CGFloat
    let spread: Int
    switch theme {
    case .snow:
        baseInc = f.r * (w.isDock ? 0.42 : 0.35)
        spread = 16
    case .rain:
        baseInc = f.r * (w.isDock ? 0.24 : 0.20)
        spread = 22
    case .autumn:
        baseInc = f.r * (w.isDock ? 0.22 : 0.18)
        spread = 18
    case .desert:
        baseInc = f.r * (w.isDock ? 0.40 : 0.33)
        spread = 20
    }
    let edge: CGFloat = w.isDock ? 7 : max(4, min(24, CGFloat(p.count) / 3))
    let capMax = maxPile
    let sigma = CGFloat(spread * spread) * 0.28
    for d in -spread...spread {
        let j = ix + d
        if j >= 1 && j < p.count - 1 {
            let cap = capMax * drift(j, w.id, theme: theme, wind: wind) * min(1, CGFloat(min(j, p.count - j)) / edge)
            if p[j] < cap {
                p[j] = min(cap, p[j] + baseInc * exp(-CGFloat(d * d) / sigma))
            }
        }
    }

    if theme == .autumn {
        var list = settledLeaves[w.id] ?? []
        let maxLeaves = max(12, min(96, Int(w.rect.width / 10)))
        let relX = CGFloat(ix)
        if relX > 10 && relX < CGFloat(p.count - 10) {
            if list.count >= maxLeaves {
                list.removeFirst()
            }
            list.append(SettledLeaf(
                relX: relX,
                size: f.r * 0.92,
                angle: .random(in: -0.65...0.65),
                variant: f.variant
            ))
            settledLeaves[w.id] = list
        }
    } else if theme == .rain {
        if ripples.count < 42 && Int.random(in: 0..<2) == 0 {
            ripples.append(SurfaceRipple(
                winID: w.id,
                relX: CGFloat(ix),
                age: 0,
                maxRadius: .random(in: 6...12)
            ))
        }
        if Int.random(in: 0..<3) == 0 {
            let surfY = w.rect.minY - min(p[ix], max(0, w.rect.minY - menuBarH))
            spawnBurst(at: CGPoint(x: f.x, y: surfY), count: 2, theme: .rain, upward: 1.3)
        }
    }
}

func seedInitialParticles(_ bounds: CGRect, theme: WeatherTheme) {
    let count = 34
    for _ in 0..<count {
        let x = CGFloat.random(in: bounds.minX...bounds.maxX)
        let y = CGFloat.random(in: bounds.minY...(bounds.minY + bounds.height * 0.55))
        flakes.append(makeParticle(x: x, y: y, theme: theme))
    }
}

func step(_ bounds: CGRect) {
    let prefs = SnowPreferences.shared
    guard prefs.isEnabled else { return }
    frame += 1
    let theme = prefs.theme
    let timeSec = CGFloat(frame) / 60.0
    let wind = effectiveWind(baseWind: CGFloat(prefs.wind), gusty: prefs.gustyWind, timeSeconds: timeSec, theme: theme)

    let rawLimit = Int(prefs.flakeLimit)
    let limit: Int
    switch theme {
    case .snow: limit = rawLimit
    case .rain: limit = min(560, Int(Double(rawLimit) * 1.15))
    case .autumn: limit = max(32, Int(Double(rawLimit) * 0.42))
    case .desert: limit = min(580, Int(Double(rawLimit) * 1.2))
    }

    let spawnsPerTick: Int
    switch theme {
    case .rain: spawnsPerTick = limit > 260 ? 5 : 3
    case .desert: spawnsPerTick = limit > 260 ? 4 : 2
    case .snow: spawnsPerTick = (limit > 300 || Int.random(in: 0..<2) == 0) ? 1 : 0
    case .autumn: spawnsPerTick = (Int.random(in: 0..<3) == 0) ? 1 : 0
    }

    let padX: CGFloat = abs(wind) * (theme == .rain || theme == .desert ? 420 : 240) + 40
    for _ in 0..<spawnsPerTick where flakes.count < limit {
        let sx = CGFloat.random(in: (bounds.minX - padX)...(bounds.maxX + padX))
        flakes.append(makeParticle(x: sx, y: bounds.minY - 8, theme: theme))
    }

    let winRateBase: CGFloat = (theme == .autumn ? 0.20 : 0.50) * (CGFloat(rawLimit) / 260.0)
    for w in wins.prefix(9) where !w.excluded && CGFloat.random(in: 0..<1) < (w.isDock ? winRateBase * 1.25 : winRateBase) * min(1, w.rect.width / 1500) {
        guard flakes.count < limit + 30 else { break }
        let bandTop: CGFloat = (theme == .rain) ? 210 : (w.isDock ? 140 : 90)
        let spawnMinY = max(bounds.minY - 4, w.rect.minY - bandTop)
        let spawnMaxY = w.rect.minY - 12
        guard spawnMinY < spawnMaxY else { continue }
        let windLead = -wind * 32
        let pt = CGPoint(
            x: CGFloat.random(in: (w.rect.minX + 1)...(w.rect.maxX - 1)) + windLead,
            y: CGFloat.random(in: spawnMinY...spawnMaxY)
        )
        if !covered(pt, above: w.zi) {
            flakes.append(makeParticle(x: pt.x, y: pt.y, theme: theme))
        }
    }

    // Umbrella shield active check in Rain mode
    let umbrellaFoot: CGPoint? = {
        guard theme == .rain, prefs.showSnowman,
              let m = activeMascotRef, m.window.isVisible else { return nil }
        return m.foot
    }()

    var alive: [Flake] = []
    alive.reserveCapacity(flakes.count)
    outer: for var f in flakes {
        let px = f.x
        let py = f.y
        f.ph += (theme == .autumn ? 0.045 : 0.03)
        f.spin += f.spinSpeed
        let vel = particleStepVelocity(theme: theme, size: f.r, baseVy: f.vy, phase: f.ph, sway: f.sw, wind: wind)
        f.vx = vel.dx
        f.x += vel.dx
        f.y += vel.dy

        if f.y > bounds.maxY + 14 || f.x < bounds.minX - padX - 80 || f.x > bounds.maxX + padX + 80 {
            continue
        }

        // Deflect raindrops off the mini umbrella dome!
        if let uFoot = umbrellaFoot,
           hitsUmbrellaCanopy(prevPoint: CGPoint(x: px, y: py), currPoint: CGPoint(x: f.x, y: f.y), umbrellaFoot: uFoot, canopyRadius: 22) {
            spawnBurst(at: CGPoint(x: f.x, y: uFoot.y - 23), count: 2, theme: .rain, kickX: (f.x - uFoot.x) * 0.25, upward: 1.9)
            activeMascotRef?.triggerBounce()
            continue outer
        }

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
                    deposit(w, ix, f, theme: theme, wind: wind, &p)
                    piles[w.id] = p
                    continue outer
                }
            }
            if f.y > top + (w.isDock ? 14 : 3) && f.y < w.rect.maxY { continue outer }
        }
        alive.append(f)
    }
    flakes = alive

    // Update burst particles
    if !bursts.isEmpty {
        var nextBursts: [BurstParticle] = []
        nextBursts.reserveCapacity(bursts.count)
        for var b in bursts {
            b.life += 1
            if b.life >= b.maxLife { continue }
            b.x += b.vx
            b.y += b.vy
            switch b.theme {
            case .snow, .rain:
                b.vy += 0.18
            case .autumn:
                b.vy += 0.06
                b.vx += sin(b.life * 0.25) * 0.08
                b.spin += 0.12
            case .desert:
                b.vy += 0.03
                b.vx *= 0.96
            }
            nextBursts.append(b)
        }
        bursts = nextBursts
    }

    // Update rain ripples
    if !ripples.isEmpty {
        ripples = ripples.compactMap { r in
            var nr = r
            nr.age += 0.08
            return nr.age < 1.0 ? nr : nil
        }
    }

    // Desert tumbleweeds rolling across window roofs / Dock dunes
    if theme == .desert {
        if tumbleweeds.count < 2 && frame % 260 == 40 {
            let candidates = wins.filter { !$0.excluded && $0.rect.width > 340 && !covered(CGPoint(x: $0.rect.midX, y: $0.rect.minY + 1), above: $0.zi) }
            if let target = candidates.randomElement() {
                let goRight = wind >= -0.05
                let startX = goRight ? (target.rect.minX + 18) : (target.rect.maxX - 18)
                let speed = (goRight ? 1.0 : -1.0) * max(0.95, min(2.6, 0.85 + abs(wind) * 0.75))
                let rad = CGFloat.random(in: 7.5...10.5)
                tumbleweeds.append(Tumbleweed(
                    winID: target.id,
                    x: startX,
                    y: target.rect.minY - rad,
                    vx: speed,
                    vy: 0,
                    radius: rad,
                    angle: 0,
                    hopPhase: .random(in: 0...6.28)
                ))
            }
        }
        var nextWeeds: [Tumbleweed] = []
        for var tw in tumbleweeds {
            let dir: CGFloat = wind >= -0.05 ? 1 : -1
            let targetVx = dir * max(0.9, min(2.8, 0.8 + abs(wind) * 0.8))
            tw.vx = tw.vx * 0.94 + targetVx * 0.06
            tw.x += tw.vx
            tw.angle += tw.vx / max(4, tw.radius)
            tw.hopPhase += 0.16
            if let wid = tw.winID, let w = wins.first(where: { $0.id == wid && !$0.excluded }) {
                if tw.x >= w.rect.minX + 6 && tw.x <= w.rect.maxX - 6 {
                    let ix = max(0, min((piles[wid]?.count ?? 1) - 1, Int(tw.x - w.rect.minX)))
                    let pileH = piles[wid]?[ix] ?? 0
                    let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: ix, width: max(2, piles[wid]?.count ?? 2), pileHeight: pileH, isDock: w.isDock)
                    let hop = abs(sin(tw.hopPhase)) * 3.8
                    tw.y = sp.upperY - tw.radius * 0.82 - hop
                } else {
                    tw.winID = nil
                    tw.vy = -1.1
                }
            } else {
                tw.vy += 0.22
                tw.y += tw.vy
            }
            if tw.y < bounds.maxY + 30 && tw.x > bounds.minX - 60 && tw.x < bounds.maxX + 60 {
                nextWeeds.append(tw)
            }
        }
        tumbleweeds = nextWeeds
    } else if !tumbleweeds.isEmpty {
        tumbleweeds.removeAll()
    }

    // Surface smoothing + gentle rain drainage/drips
    let capMax = maxPile
    let smoothNeighbors: CGFloat = (theme == .rain) ? 0.16 : 0.05
    let smoothSelf: CGFloat = 1.0 - smoothNeighbors * 2
    for (k, p) in piles {
        guard p.count > 4 else { continue }
        var q = p
        for j in 1..<(p.count - 1) {
            var smoothed = p[j] * smoothSelf + (p[j - 1] + p[j + 1]) * smoothNeighbors
            if theme == .rain {
                // Puddles slowly drain/evaporate slightly so water feels alive
                smoothed = max(0, smoothed - 0.0025)
            }
            q[j] = smoothed > capMax * 1.35 ? smoothed * 0.985 : smoothed
        }
        q[0] = 0; q[p.count - 1] = 0
        piles[k] = q

        // Occasional raindrop dripping off full window corner
        if theme == .rain, frame % 45 == (abs(k) % 45),
           let w = wins.first(where: { $0.id == k && !$0.excluded && !$0.isDock }),
           p.count > 40 {
            let sideIdx = Bool.random() ? 14 : (p.count - 15)
            if q[sideIdx] > capMax * 0.55 {
                let dripX = w.rect.minX + CGFloat(sideIdx < 20 ? 3 : p.count - 4)
                bursts.append(BurstParticle(
                    x: dripX,
                    y: w.rect.minY + 3,
                    vx: 0,
                    vy: 1.2,
                    size: 1.9,
                    life: 0,
                    maxLife: 24,
                    theme: .rain,
                    variant: 0,
                    spin: 0
                ))
            }
        }
    }

    stepExtraEffects(bounds, theme: theme)
}

enum Updater {
    private static let lastBannerVersionKey = "snowtop.updater.lastSystemBannerVersion"

    static func alert(_ title: String, _ text: String, ok: String = "OK", cancel: String? = nil) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.alertStyle = .informational
        a.icon = NSApp.applicationIconImage
        a.addButton(withTitle: ok)
        if let c = cancel { a.addButton(withTitle: c) }
        a.window.level = .statusBar
        return a.runModal() == .alertFirstButtonReturn
    }

    private static func postSystemNotificationIfNeeded(_ info: UpdateReleaseInfo) {
        guard Bundle.main.bundlePath.hasSuffix(".app"),
              let bid = Bundle.main.bundleIdentifier, !bid.isEmpty else {
            return
        }
        let defaults = UserDefaults.standard
        if defaults.string(forKey: lastBannerVersionKey) == info.version {
            return
        }
        defaults.set(info.version, forKey: lastBannerVersionKey)

        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Доступно обновление Snowtop v\(info.version)"
            content.body = "\(info.notice) Откройте иконку Snowtop в строке меню и нажмите «Обновить»."
            content.sound = .default
            let req = UNNotificationRequest(
                identifier: "snowtop.update.\(info.version)",
                content: content,
                trigger: nil
            )
            center.add(req, withCompletionHandler: nil)
        }
    }

    static func check(silent: Bool) {
        let encodedVer = appVersion.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? appVersion
        let manifestURL = URL(string: "https://snowtop-chi.vercel.app/api/version?client=\(encodedVer)")!
        var req = URLRequest(url: manifestURL)
        req.timeoutInterval = 6
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("Snowtop/\(appVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: req) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200, let data = data,
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let remoteVer = obj["version"] as? String {
                DispatchQueue.main.async {
                    if let info = UpdateManifestParser.parseVercelManifest(data, currentVersion: appVersion) {
                        handleDiscoveredUpdate(info, silent: silent)
                    } else if !UpdateManifestParser.isVersionNewer(remoteVer, than: appVersion) {
                        UpdateStateStore.shared.availableUpdate = nil
                        if !silent {
                            _ = alert("Snowtop актуален", "У вас уже установлена свежая сборка (v\(appVersion)).")
                        }
                    } else {
                        checkGitHubFallback(silent: silent)
                    }
                }
            } else {
                checkGitHubFallback(silent: silent)
            }
        }.resume()
    }

    private static func checkGitHubFallback(silent: Bool) {
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!)
        req.timeoutInterval = 8
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("Snowtop/\(appVersion)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            DispatchQueue.main.async {
                guard let data = data,
                      let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let tag = j["tag_name"] as? String else {
                    if !silent {
                        _ = alert("Snowtop", "Не удалось проверить обновления. Проверьте подключение к сети.")
                    }
                    return
                }
                if let info = UpdateManifestParser.parseGitHubRelease(data, currentVersion: appVersion) {
                    handleDiscoveredUpdate(info, silent: silent)
                } else if !UpdateManifestParser.isVersionNewer(tag, than: appVersion) {
                    UpdateStateStore.shared.availableUpdate = nil
                    if !silent {
                        _ = alert("Snowtop актуален", "У вас уже установлена свежая сборка (v\(appVersion)).")
                    }
                }
            }
        }.resume()
    }

    private static func handleDiscoveredUpdate(_ info: UpdateReleaseInfo, silent: Bool) {
        UpdateStateStore.shared.availableUpdate = info
        postSystemNotificationIfNeeded(info)

        let defaults = UserDefaults.standard
        let shouldShowModal = !silent || UpdateManifestParser.shouldAutoPromptModal(
            defaults: defaults,
            version: info.version,
            isCritical: info.isCritical
        )
        guard shouldShowModal else { return }

        UpdateManifestParser.recordModalPrompt(defaults: defaults, version: info.version)
        let detail = "\(info.notice)\n\nНажмите «Обновить сейчас»: приложение автоматически скачает свежую сборку v\(info.version), заменит старую версию и перезапустится."
        if alert(info.title, detail, ok: "Обновить сейчас", cancel: "Позже") {
            installAvailable(info)
        }
    }

    static func installAvailable(_ info: UpdateReleaseInfo) {
        guard !UpdateStateStore.shared.isInstalling else { return }
        UpdateStateStore.shared.isInstalling = true
        UpdateStateStore.shared.errorMessage = nil

        var urls: [URL] = [info.downloadURL]
        if let fb = info.fallbackURL, !urls.contains(fb) { urls.append(fb) }
        if let cdn = info.cdnURL, !urls.contains(cdn) { urls.append(cdn) }
        downloadWithFallbacks(urls, index: 0, version: info.version)
    }

    private static func downloadWithFallbacks(_ urls: [URL], index: Int, version: String) {
        guard index < urls.count else {
            DispatchQueue.main.async {
                UpdateStateStore.shared.isInstalling = false
                _ = alert("Snowtop", "Не удалось скачать архив обновления v\(version). Попробуйте ещё раз чуть позже.")
            }
            return
        }
        var req = URLRequest(url: urls[index])
        req.timeoutInterval = 35
        req.setValue("Snowtop/\(appVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.downloadTask(with: req) { tmp, resp, _ in
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 200
            guard let tmp = tmp, (200..<400).contains(status),
                  let attrs = try? FileManager.default.attributesOfItem(atPath: tmp.path),
                  let fileSize = attrs[.size] as? Int, fileSize > 50_000 else {
                downloadWithFallbacks(urls, index: index + 1, version: version)
                return
            }

            let fm = FileManager.default
            let dir = fm.temporaryDirectory.appendingPathComponent("snowtop-update-\(UUID().uuidString)")
            do {
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                let zip = dir.appendingPathComponent("u.zip")
                try fm.moveItem(at: tmp, to: zip)
                DispatchQueue.main.async {
                    applyDownloadedZip(zip: zip, dir: dir, version: version)
                }
            } catch {
                downloadWithFallbacks(urls, index: index + 1, version: version)
            }
        }.resume()
    }

    private static func applyDownloadedZip(zip: URL, dir: URL, version: String) {
        let fm = FileManager.default
        let currentPath = Bundle.main.bundlePath
        let parentDir = (currentPath as NSString).deletingLastPathComponent
        let targetPath = UpdateManifestParser.resolveInstallTargetPath(
            currentBundlePath: currentPath,
            parentWritable: fm.isWritableFile(atPath: parentDir),
            applicationsWritable: fm.isWritableFile(atPath: "/Applications"),
            homeDirectory: NSHomeDirectory()
        )
        let targetParent = (targetPath as NSString).deletingLastPathComponent
        try? fm.createDirectory(atPath: targetParent, withIntermediateDirectories: true)

        AnonymousTelemetry.ping(
            appVersion: version,
            theme: SnowPreferences.shared.theme,
            event: "auto_update"
        )

        let pid = ProcessInfo.processInfo.processIdentifier
        let removeOldCurrent = (targetPath != currentPath && currentPath.hasSuffix(".app") && !currentPath.contains("/AppTranslocation/") && fm.isWritableFile(atPath: parentDir))
            ? "rm -rf \"\(currentPath)\" || true"
            : ":"

        let script = """
        set -e
        cd "\(dir.path)"
        /usr/bin/ditto -x -k "\(zip.path)" out
        NEW="$(ls -d out/*.app | head -1)"
        [ -n "$NEW" ]
        /usr/bin/xattr -dr com.apple.quarantine "$NEW" 2>/dev/null || true
        while kill -0 \(pid) 2>/dev/null; do sleep 0.25; done
        rm -rf "\(targetPath)"
        /usr/bin/ditto "$NEW" "\(targetPath)"
        /usr/bin/xattr -dr com.apple.quarantine "\(targetPath)" 2>/dev/null || true
        \(removeOldCurrent)
        /usr/bin/open "\(targetPath)"
        rm -rf "\(dir.path)" 2>/dev/null || true
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", script]
        do {
            try p.run()
            NSApp.terminate(nil)
        } catch {
            UpdateStateStore.shared.isInstalling = false
            _ = alert("Snowtop", "Ошибка установки обновления: \(error.localizedDescription)")
        }
    }
}

// MARK: - Seasonal Cleaning Tool (Shovel / Squeegee / Rake / Archaeologist Brush)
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
        ctx.scaleBy(x: 0.32, y: 0.32)
        ctx.setShadow(offset: CGSize(width: 1, height: -2), blur: 3, color: NSColor(white: 0, alpha: 0.35).cgColor)

        switch SnowPreferences.shared.theme {
        case .snow:
            drawSnowShovel(ctx)
        case .rain:
            drawRainSqueegee(ctx)
        case .autumn:
            drawAutumnRake(ctx)
        case .desert:
            drawDesertBrush(ctx)
        }
    }

    private func drawSnowShovel(_ ctx: CGContext) {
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

    private func drawRainSqueegee(_ ctx: CGContext) {
        // Ergonomic dark-slate handle
        ctx.setStrokeColor(NSColor(calibratedRed: 0.18, green: 0.24, blue: 0.32, alpha: 1).cgColor)
        ctx.setLineWidth(5.2); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 0, y: 14)); ctx.addLine(to: CGPoint(x: 0, y: 84)); ctx.strokePath()
        // Cyan grip ring
        ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.72, blue: 0.96, alpha: 1).cgColor)
        ctx.fill(CGRect(x: -3.2, y: 66, width: 6.4, height: 14))
        // Brushed aluminum T-channel
        ctx.setFillColor(NSColor(calibratedRed: 0.76, green: 0.82, blue: 0.89, alpha: 1).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -22, y: 7, width: 44, height: 7.5), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
        ctx.fillPath()
        // Flexible aqua rubber wiper lip at y = 0..7
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.74, blue: 0.98, alpha: 1).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -23, y: 0, width: 46, height: 7.5), cornerWidth: 2, cornerHeight: 2, transform: nil))
        ctx.fillPath()
        ctx.setFillColor(NSColor(white: 1, alpha: 0.45).cgColor)
        ctx.fill(CGRect(x: -20, y: 2, width: 40, height: 2))
    }

    private func drawAutumnRake(_ ctx: CGContext) {
        // Warm wooden shaft
        ctx.setStrokeColor(NSColor(calibratedRed: 0.58, green: 0.37, blue: 0.18, alpha: 1).cgColor)
        ctx.setLineWidth(4.4); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 0, y: 26)); ctx.addLine(to: CGPoint(x: 0, y: 90)); ctx.strokePath()
        // Terracotta socket collar
        ctx.setFillColor(NSColor(calibratedRed: 0.80, green: 0.30, blue: 0.16, alpha: 1).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -4, y: 22, width: 8, height: 9), cornerWidth: 2, cornerHeight: 2, transform: nil))
        ctx.fillPath()
        // Fan of 6 golden-amber tines fanning down to y = 0
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.94, green: 0.58, blue: 0.10, alpha: 1).cgColor)
        ctx.setLineWidth(2.4); ctx.setLineCap(.round)
        let targets: [CGFloat] = [-18, -11, -4, 4, 11, 18]
        for tx in targets {
            ctx.move(to: CGPoint(x: tx * 0.22, y: 23))
            ctx.addQuadCurve(to: CGPoint(x: tx, y: 0), control: CGPoint(x: tx * 0.95, y: 12))
            ctx.strokePath()
        }
        // Crossbar stabilizing tines
        ctx.setLineWidth(2.6)
        ctx.move(to: CGPoint(x: -13, y: 11)); ctx.addLine(to: CGPoint(x: 13, y: 11)); ctx.strokePath()
    }

    private func drawDesertBrush(_ ctx: CGContext) {
        // Sculpted walnut archaeologist brush handle
        let handle = CGMutablePath()
        handle.move(to: CGPoint(x: -5, y: 28))
        handle.addQuadCurve(to: CGPoint(x: -3.5, y: 86), control: CGPoint(x: -7, y: 60))
        handle.addQuadCurve(to: CGPoint(x: 3.5, y: 86), control: CGPoint(x: 0, y: 92))
        handle.addQuadCurve(to: CGPoint(x: 5, y: 28), control: CGPoint(x: 7, y: 60))
        handle.closeSubpath()
        ctx.setFillColor(NSColor(calibratedRed: 0.45, green: 0.27, blue: 0.14, alpha: 1).cgColor)
        ctx.addPath(handle); ctx.fillPath()

        // Polished brass ferrule
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.85, green: 0.68, blue: 0.26, alpha: 1).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -8.5, y: 19, width: 17, height: 10), cornerWidth: 2, cornerHeight: 2, transform: nil))
        ctx.fillPath()

        // Flared soft natural camel-hair bristles down to y = 0
        let bristles = CGMutablePath()
        bristles.move(to: CGPoint(x: -8.5, y: 19))
        bristles.addLine(to: CGPoint(x: 8.5, y: 19))
        bristles.addLine(to: CGPoint(x: 14.5, y: 1))
        bristles.addQuadCurve(to: CGPoint(x: -14.5, y: 1), control: CGPoint(x: 0, y: -2))
        bristles.closeSubpath()
        ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.84, blue: 0.62, alpha: 1).cgColor)
        ctx.addPath(bristles); ctx.fillPath()

        ctx.setStrokeColor(NSColor(calibratedRed: 0.72, green: 0.56, blue: 0.32, alpha: 0.65).cgColor)
        ctx.setLineWidth(1.2)
        for bx in stride(from: -10, through: 10, by: 4) {
            ctx.move(to: CGPoint(x: CGFloat(bx) * 0.6, y: 18))
            ctx.addLine(to: CGPoint(x: CGFloat(bx), y: 1.5))
            ctx.strokePath()
        }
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
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        view = ShovelView(frame: NSRect(x: 0, y: 0, width: 120, height: 130))
        window.contentView = view
        view.onGrab = { [weak self] in
            self?.dragging = true
            self?.free = true
            self?.attachedID = nil
            self?.lastTip = nil
            self?.window.ignoresMouseEvents = false
        }
        view.onRelease = { [weak self] in self?.release() }
        reset()
        window.orderFrontRegardless()
    }

    func syncMouseInteractivity(cursor: CGPoint, screenHeight: CGFloat) {
        let prefs = SnowPreferences.shared
        let capture = OverlayHitTesting.shouldCaptureMouse(
            dragging: dragging,
            isEnabled: prefs.isEnabled && prefs.showShovel,
            isVisible: window.isVisible,
            cursorScreenPoint: cursor,
            primaryScreenHeight: screenHeight,
            menuBarHeight: menuBarH,
            windowFrame: window.frame,
            localCenter: CGPoint(x: shovelTip.x, y: shovelTip.y + 12),
            radius: 26
        )
        let shouldIgnore = !capture
        if window.ignoresMouseEvents != shouldIgnore {
            window.ignoresMouseEvents = shouldIgnore
        }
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
            dragging = false
            if !window.ignoresMouseEvents { window.ignoresMouseEvents = true }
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
            if var p = piles[w.id], prefs.theme != .rain {
                let c = Int(attachDX)
                let lo = max(1, c - 14), hi = min(p.count - 1, c + 15)
                if lo < hi {
                    for j in lo..<hi { p[j] = max(p[j], 2.6 * exp(-CGFloat((j - c) * (j - c)) / 30)) }
                    piles[w.id] = p
                }
            }
            place(tip: CGPoint(x: w.rect.minX + attachDX, y: w.rect.minY + attachDY))
        } else if (dragging || free) && !window.isVisible {
            window.orderFrontRegardless()
        }
        guard dragging else { return }
        let t = tip
        let prevX = lastTip?.x ?? t.x
        let deltaX = t.x - prevX
        let x0 = min(t.x, prevX) - 10, x1 = max(t.x, prevX) + 10
        lastTip = t
        for w in wins where !w.excluded {
            guard var p = piles[w.id] else { continue }
            let top = w.rect.minY
            if t.y < top - maxPile - 60 || t.y > top + 44 { continue }
            let keep = max(0, top - t.y)
            var removedTotal: CGFloat = 0
            var changed = false
            for j in 0..<p.count {
                let gx = w.rect.minX + CGFloat(j)
                if gx >= x0 && gx <= x1 && p[j] > keep + 0.01 {
                    removedTotal += (p[j] - keep)
                    p[j] = keep
                    changed = true
                }
            }
            if prefs.theme == .autumn, var leaves = settledLeaves[w.id] {
                let before = leaves.count
                leaves.removeAll { lf in
                    let gx = w.rect.minX + lf.relX
                    return gx >= x0 && gx <= x1 && keep < 1.5
                }
                if leaves.count != before {
                    settledLeaves[w.id] = leaves
                    removedTotal += CGFloat(before - leaves.count) * 2
                }
            }
            if changed {
                piles[w.id] = p
                if removedTotal > 1.8 {
                    let burstN = min(4, max(1, Int(removedTotal / 6)))
                    spawnBurst(at: CGPoint(x: t.x, y: top - 2), count: burstN, theme: prefs.theme, kickX: deltaX, upward: 2.2)
                }
            }
        }
    }
}

// MARK: - Seasonal Mascot (Snowman / Rain Umbrella / Autumn Hedgehog / Desert Blooming Cactus)
let snowmanBase = CGPoint(x: 45, y: 12)

final class SnowmanView: NSView {
    var onGrab: (() -> Void)?
    var onRelease: (() -> Void)?
    var onTap: (() -> Void)?
    var dragOffset = CGPoint.zero
    var downScreenPoint = CGPoint.zero
    var bounceOffset: CGFloat = 0
    var animTick: CGFloat = 0
    var pupilOffset: CGVector = .zero

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let dx = local.x - snowmanBase.x
        let dy = local.y - (snowmanBase.y + 16)
        return (dx * dx + dy * dy <= 25 * 25) ? self : nil
    }

    override func draw(_ dirty: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.translateBy(x: snowmanBase.x, y: snowmanBase.y)
        ctx.scaleBy(x: 0.85, y: 0.85)

        switch SnowPreferences.shared.theme {
        case .snow:
            drawWinterSnowman(ctx)
        case .rain:
            drawRainUmbrella(ctx)
        case .autumn:
            drawAutumnHedgehog(ctx)
        case .desert:
            drawDesertCactus(ctx)
        }
    }

    private func drawWinterSnowman(_ ctx: CGContext) {
        let prefs = SnowPreferences.shared
        let style = prefs.mascotStyle
        let blink = (Int(animTick) % 210) > 204
        let dancing = prefs.musicDance && MusicBeatMonitor.isPlaying
        let danceY: CGFloat = dancing ? abs(sin(animTick * 0.26)) * 2.0 : 0
        let squash = bounceOffset * 0.45

        ctx.saveGState()
        ctx.translateBy(x: 0, y: danceY)
        if dancing { ctx.rotate(by: sin(animTick * 0.13) * 0.05) }

        ctx.setStrokeColor(NSColor(calibratedRed: 0.44, green: 0.28, blue: 0.15, alpha: 1).cgColor)
        ctx.setLineWidth(1.7); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -5, y: 18)); ctx.addLine(to: CGPoint(x: -14, y: 23)); ctx.strokePath()
        ctx.move(to: CGPoint(x: -11, y: 21.5)); ctx.addLine(to: CGPoint(x: -14, y: 25.5)); ctx.strokePath()
        ctx.move(to: CGPoint(x: 5, y: 18)); ctx.addLine(to: CGPoint(x: 14, y: 22.5)); ctx.strokePath()
        ctx.move(to: CGPoint(x: 11, y: 21)); ctx.addLine(to: CGPoint(x: 13.5, y: 25)); ctx.strokePath()

        // Plush 3D-shaded snowballs (classic / icy / golden / gingerbread)
        let rgb = CGColorSpaceCreateDeviceRGB()
        let bodyPalette = MascotStyleRenderer.snowmanBodyColors(for: style.snowmanBody)
        let ballGrad = CGGradient(
            colorsSpace: rgb,
            colors: [
                bodyPalette.light.cgColor,
                bodyPalette.mid.cgColor,
                bodyPalette.shadow.cgColor
            ] as CFArray,
            locations: [0.0, 0.58, 1.0]
        )!
        let balls: [CGRect] = [
            CGRect(x: -9.5, y: -1, width: 19, height: 16.5 - squash),
            CGRect(x: -7.2, y: 12 - squash * 0.5, width: 14.4, height: 13 - squash * 0.4),
            CGRect(x: -5.5, y: 22.5 - squash * 0.8, width: 11, height: 10.2)
        ]
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3.2, color: NSColor(white: 0, alpha: 0.30).cgColor)
        ctx.setStrokeColor(bodyPalette.stroke.cgColor)
        ctx.setLineWidth(0.85)
        for b in balls {
            ctx.saveGState()
            ctx.addEllipse(in: b)
            ctx.clip()
            let lightPt = CGPoint(x: b.minX + b.width * 0.35, y: b.maxY - b.height * 0.25)
            let centerPt = CGPoint(x: b.midX, y: b.midY)
            ctx.drawRadialGradient(ballGrad, startCenter: lightPt, startRadius: 1.0, endCenter: centerPt, endRadius: max(b.width, b.height) * 0.72, options: [.drawsAfterEndLocation])
            ctx.restoreGState()
            ctx.strokeEllipse(in: b)
        }
        ctx.restoreGState()

        ctx.setFillColor(NSColor(calibratedWhite: 0.16, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -1.1, y: 15.5, width: 2.2, height: 2.2))
        ctx.fillEllipse(in: CGRect(x: -1.1, y: 19.2, width: 2.2, height: 2.2))

        let neckY = 23.0 - squash * 0.7
        let headCenter = CGPoint(x: 0, y: 27.6 - squash * 0.8)

        MascotStyleRenderer.drawOutfit(ctx, outfit: style.outfit, torsoCenter: CGPoint(x: 0, y: 17.6 - squash * 0.4), width: 13.8)
        MascotStyleRenderer.drawAccessory(ctx, accessory: style.accessory, neckCenter: CGPoint(x: 0, y: neckY))
        MascotStyleRenderer.drawFace(ctx, face: style.face, headCenter: headCenter, pupilOffset: pupilOffset, blink: blink)

        ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.50, blue: 0.14, alpha: 1).cgColor)
        let nose = CGMutablePath()
        nose.move(to: CGPoint(x: 0, y: headCenter.y - 0.3))
        nose.addLine(to: CGPoint(x: 6.2, y: headCenter.y - 1.4))
        nose.addLine(to: CGPoint(x: 0, y: headCenter.y - 2.3))
        nose.closeSubpath()
        ctx.addPath(nose); ctx.fillPath()

        MascotStyleRenderer.drawHat(ctx, hat: style.hat, crownCenter: CGPoint(x: 0, y: 32.2 - squash * 0.8))
        ctx.restoreGState()
    }

    private func drawRainUmbrella(_ ctx: CGContext) {
        let squash = bounceOffset
        let colors = MascotStyleRenderer.umbrellaColors(for: SnowPreferences.shared.mascotStyle.umbrellaSkin)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3, color: NSColor(white: 0, alpha: 0.32).cgColor)

        // Steel umbrella pole & curved maple J-handle
        ctx.setStrokeColor(NSColor(calibratedRed: 0.72, green: 0.79, blue: 0.88, alpha: 1).cgColor)
        ctx.setLineWidth(2.0); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 0, y: 4)); ctx.addLine(to: CGPoint(x: 0, y: 34 - squash)); ctx.strokePath()

        ctx.setStrokeColor(NSColor(calibratedRed: 0.62, green: 0.39, blue: 0.19, alpha: 1).cgColor)
        ctx.setLineWidth(2.6)
        let hook = CGMutablePath()
        hook.move(to: CGPoint(x: 0, y: 6))
        hook.addLine(to: CGPoint(x: 0, y: 1.5))
        hook.addArc(center: CGPoint(x: 3.5, y: 1.5), radius: 3.5, startAngle: .pi, endAngle: 0, clockwise: false)
        ctx.addPath(hook); ctx.strokePath()

        // Scalloped dome canopy (deflects raindrops!)
        let baseY: CGFloat = 20.0 - squash * 1.2
        let topY: CGFloat = 33.5 - squash * 1.6
        let dome = CGMutablePath()
        dome.move(to: CGPoint(x: -23, y: baseY))
        dome.addQuadCurve(to: CGPoint(x: 0, y: topY), control: CGPoint(x: -17, y: topY))
        dome.addQuadCurve(to: CGPoint(x: 23, y: baseY), control: CGPoint(x: 17, y: topY))
        dome.addQuadCurve(to: CGPoint(x: 8, y: baseY), control: CGPoint(x: 15.5, y: baseY + 3.8))
        dome.addQuadCurve(to: CGPoint(x: -8, y: baseY), control: CGPoint(x: 0, y: baseY + 3.8))
        dome.addQuadCurve(to: CGPoint(x: -23, y: baseY), control: CGPoint(x: -15.5, y: baseY + 3.8))
        dome.closeSubpath()

        ctx.setFillColor(colors.primary.cgColor)
        ctx.addPath(dome); ctx.fillPath()
        ctx.restoreGState()

        // Center contrast stripe
        let centerPanel = CGMutablePath()
        centerPanel.move(to: CGPoint(x: -8, y: baseY))
        centerPanel.addQuadCurve(to: CGPoint(x: 0, y: topY), control: CGPoint(x: -6, y: topY - 2))
        centerPanel.addQuadCurve(to: CGPoint(x: 8, y: baseY), control: CGPoint(x: 6, y: topY - 2))
        centerPanel.addQuadCurve(to: CGPoint(x: -8, y: baseY), control: CGPoint(x: 0, y: baseY + 3.5))
        centerPanel.closeSubpath()
        ctx.setFillColor(colors.stripe.cgColor)
        ctx.addPath(centerPanel); ctx.fillPath()

        // Glossy specular sheen on canopy
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.38).cgColor)
        ctx.setLineWidth(1.4); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -14, y: baseY + 5))
        ctx.addQuadCurve(to: CGPoint(x: -3, y: topY - 2.5), control: CGPoint(x: -11, y: topY - 3))
        ctx.strokePath()

        // Top finial tip
        ctx.setFillColor(NSColor(calibratedRed: 0.85, green: 0.90, blue: 0.96, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -1.6, y: topY - 0.5, width: 3.2, height: 4.2))
    }

    private func drawAutumnHedgehog(_ ctx: CGContext) {
        let breath = sin(animTick * 0.08) * 0.6
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 2.8, color: NSColor(white: 0, alpha: 0.32).cgColor)

        // Tiny paws
        ctx.setFillColor(NSColor(calibratedRed: 0.42, green: 0.27, blue: 0.18, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9.5, y: -1.2, width: 5.2, height: 3.2))
        ctx.fillEllipse(in: CGRect(x: 3.5, y: -1.2, width: 5.2, height: 3.2))

        // Spiky cocoa-brown quill coat
        let quills = CGMutablePath()
        let cx: CGFloat = -2.0, cy: CGFloat = 8.5 + breath * 0.4
        quills.move(to: CGPoint(x: -15, y: 2))
        let spikeAngles: [CGFloat] = [2.75, 2.45, 2.15, 1.85, 1.55, 1.25, 0.95, 0.68]
        for (i, a) in spikeAngles.enumerated() {
            let rOut: CGFloat = (i % 2 == 0) ? 14.8 : 13.6
            let rIn: CGFloat = 10.6
            quills.addLine(to: CGPoint(x: cx + cos(a) * rOut, y: cy + sin(a) * rOut * 0.88))
            let aMid = a - 0.14
            quills.addLine(to: CGPoint(x: cx + cos(aMid) * rIn, y: cy + sin(aMid) * rIn * 0.84))
        }
        quills.addLine(to: CGPoint(x: 8, y: 2))
        quills.closeSubpath()
        ctx.setFillColor(NSColor(calibratedRed: 0.36, green: 0.22, blue: 0.14, alpha: 1).cgColor)
        ctx.addPath(quills); ctx.fillPath()

        // Warm cream belly & pointed snout facing right
        let snout = CGMutablePath()
        snout.move(to: CGPoint(x: -7, y: 0.5))
        snout.addQuadCurve(to: CGPoint(x: 4, y: 12.5 + breath * 0.3), control: CGPoint(x: -2, y: 13))
        snout.addQuadCurve(to: CGPoint(x: 15.5, y: 6.2 + breath * 0.5), control: CGPoint(x: 11, y: 10.5))
        snout.addQuadCurve(to: CGPoint(x: -7, y: 0.5), control: CGPoint(x: 5, y: -0.5))
        snout.closeSubpath()
        ctx.setFillColor(NSColor(calibratedRed: 0.95, green: 0.86, blue: 0.72, alpha: 1).cgColor)
        ctx.addPath(snout); ctx.fillPath()
        ctx.restoreGState()

        // Round ear, shiny eye, and twitching button nose
        ctx.setFillColor(NSColor(calibratedRed: 0.78, green: 0.63, blue: 0.48, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 2.2, y: 9.8, width: 4.0, height: 4.2))
        ctx.setFillColor(NSColor(calibratedWhite: 0.10, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 7.4, y: 7.4, width: 2.3, height: 2.3))
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: 8.1, y: 8.3, width: 0.9, height: 0.9))
        ctx.setFillColor(NSColor(calibratedWhite: 0.12, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 14.2, y: 5.3 + breath * 0.5, width: 2.8, height: 2.6))

        // Bright autumn leaf stuck on hedgehog's spines!
        ctx.saveGState()
        ctx.translateBy(x: -4.5, y: 19.5 + breath * 0.5)
        ctx.rotate(by: 0.35)
        let leaf = CGMutablePath()
        leaf.move(to: CGPoint(x: -6.5, y: 0))
        leaf.addQuadCurve(to: CGPoint(x: 6.5, y: 0), control: CGPoint(x: 0, y: 5.5))
        leaf.addQuadCurve(to: CGPoint(x: -6.5, y: 0), control: CGPoint(x: 0, y: -5.5))
        ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.36, blue: 0.14, alpha: 1).cgColor)
        ctx.addPath(leaf); ctx.fillPath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.99, green: 0.78, blue: 0.25, alpha: 0.9).cgColor)
        ctx.setLineWidth(0.9)
        ctx.move(to: CGPoint(x: -7.5, y: 0)); ctx.addLine(to: CGPoint(x: 5.5, y: 0)); ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawDesertCactus(_ ctx: CGContext) {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 2.8, color: NSColor(white: 0, alpha: 0.30).cgColor)

        // Terracotta desert pot base
        let pot = CGMutablePath()
        pot.move(to: CGPoint(x: -7.5, y: -0.5))
        pot.addLine(to: CGPoint(x: 7.5, y: -0.5))
        pot.addLine(to: CGPoint(x: 9.5, y: 7.5))
        pot.addLine(to: CGPoint(x: -9.5, y: 7.5))
        pot.closeSubpath()
        ctx.setFillColor(NSColor(calibratedRed: 0.78, green: 0.39, blue: 0.22, alpha: 1).cgColor)
        ctx.addPath(pot); ctx.fillPath()
        ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.46, blue: 0.27, alpha: 1).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -10.5, y: 6.8, width: 21, height: 3.2), cornerWidth: 1.4, cornerHeight: 1.4, transform: nil))
        ctx.fillPath()

        // Saguaro green trunk + two classic curved desert arms
        let cactusGreen = NSColor(calibratedRed: 0.15, green: 0.56, blue: 0.28, alpha: 1).cgColor
        ctx.setFillColor(cactusGreen)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -5.2, y: 9, width: 10.4, height: 25.5), cornerWidth: 5.2, cornerHeight: 5.2, transform: nil))
        ctx.fillPath()

        ctx.setStrokeColor(cactusGreen)
        ctx.setLineWidth(5.4); ctx.setLineCap(.round); ctx.setLineJoin(.round)
        // Left arm
        ctx.move(to: CGPoint(x: -4, y: 18))
        ctx.addQuadCurve(to: CGPoint(x: -12.5, y: 22), control: CGPoint(x: -12.5, y: 18))
        ctx.addLine(to: CGPoint(x: -12.5, y: 28))
        ctx.strokePath()
        // Right arm
        ctx.move(to: CGPoint(x: 4, y: 21))
        ctx.addQuadCurve(to: CGPoint(x: 12.2, y: 25), control: CGPoint(x: 12.2, y: 21))
        ctx.addLine(to: CGPoint(x: 12.2, y: 31))
        ctx.strokePath()
        ctx.restoreGState()

        // Subtle sunlit cactus ribs
        ctx.setStrokeColor(NSColor(calibratedRed: 0.42, green: 0.80, blue: 0.48, alpha: 0.55).cgColor)
        ctx.setLineWidth(1.0)
        ctx.move(to: CGPoint(x: -1.8, y: 11)); ctx.addLine(to: CGPoint(x: -1.8, y: 32)); ctx.strokePath()
        ctx.move(to: CGPoint(x: 1.8, y: 11)); ctx.addLine(to: CGPoint(x: 1.8, y: 32)); ctx.strokePath()

        // Desert magenta-coral flower blooming on crown
        ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.27, blue: 0.44, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -4.2, y: 33.5, width: 4.4, height: 4.4))
        ctx.fillEllipse(in: CGRect(x: -0.2, y: 33.5, width: 4.4, height: 4.4))
        ctx.fillEllipse(in: CGRect(x: -2.2, y: 35.2, width: 4.4, height: 4.4))
        ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.82, blue: 0.22, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -1.4, y: 34.6, width: 2.8, height: 2.8))

        let hat = SnowPreferences.shared.mascotStyle.hat
        if hat != .none && hat != .topHat {
            MascotStyleRenderer.drawHat(ctx, hat: hat, crownCenter: CGPoint(x: 0, y: 36.2), scale: 0.95)
        }
    }

    override func mouseDown(with e: NSEvent) {
        guard let w = window else { return }
        let m = NSEvent.mouseLocation
        downScreenPoint = m
        dragOffset = CGPoint(x: m.x - w.frame.minX, y: m.y - w.frame.minY)
        onGrab?()
    }
    override func rightMouseDown(with e: NSEvent) {
        onTap?()
    }
    override func mouseDragged(with e: NSEvent) {
        guard let w = window else { return }
        let m = NSEvent.mouseLocation
        w.setFrameOrigin(NSPoint(x: m.x - dragOffset.x, y: m.y - dragOffset.y))
    }
    override func mouseUp(with e: NSEvent) {
        let m = NSEvent.mouseLocation
        let dist = hypot(m.x - downScreenPoint.x, m.y - downScreenPoint.y)
        onRelease?()
        if dist < 4.0 {
            onTap?()
        }
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class Snowman {
    let window: NSWindow
    let view: SnowmanView
    var dragging = false
    var attachedID: Int? = nil
    var attachDX: CGFloat = 0, attachDY: CGFloat = 0
    var free = false
    var onOpenCustomizer: (() -> Void)?

    init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 90, height: 100), styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = false
        window.level = NSWindow.Level(rawValue: 27)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        view = SnowmanView(frame: NSRect(x: 0, y: 0, width: 90, height: 100))
        window.contentView = view
        view.onGrab = { [weak self] in
            self?.dragging = true
            self?.free = true
            self?.attachedID = nil
            self?.window.ignoresMouseEvents = false
        }
        view.onRelease = { [weak self] in self?.release() }
        view.onTap = { [weak self] in self?.onOpenCustomizer?() }
        reset()
        window.orderFrontRegardless()
    }

    func syncMouseInteractivity(cursor: CGPoint, screenHeight: CGFloat, shovelDragging: Bool) {
        let prefs = SnowPreferences.shared
        let capture = !shovelDragging && OverlayHitTesting.shouldCaptureMouse(
            dragging: dragging,
            isEnabled: prefs.isEnabled && prefs.showSnowman,
            isVisible: window.isVisible,
            cursorScreenPoint: cursor,
            primaryScreenHeight: screenHeight,
            menuBarHeight: menuBarH,
            windowFrame: window.frame,
            localCenter: CGPoint(x: snowmanBase.x, y: snowmanBase.y + 16),
            radius: 25
        )
        let shouldIgnore = !capture
        if window.ignoresMouseEvents != shouldIgnore {
            window.ignoresMouseEvents = shouldIgnore
        }
    }

    func triggerBounce() {
        view.bounceOffset = min(2.4, view.bounceOffset + 0.9)
        view.needsDisplay = true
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
            dragging = false
            if !window.ignoresMouseEvents { window.ignoresMouseEvents = true }
            if window.isVisible { window.orderOut(nil) }
            return
        }
        view.animTick += 1
        let cursor = NSEvent.mouseLocation
        let headAppKit = CGPoint(x: window.frame.minX + snowmanBase.x, y: window.frame.minY + snowmanBase.y + 24)
        view.pupilOffset = eyeLookOffset(petPoint: headAppKit, cursorPoint: cursor, maxOffset: 1.1, deadZone: 140)
        if view.bounceOffset > 0.02 {
            view.bounceOffset *= 0.82
            view.needsDisplay = true
        } else if Int(view.animTick) % 4 == 0 {
            view.needsDisplay = true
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
                if prefs.theme != .rain {
                    let lo = max(1, c - 14), hi = min(p.count - 1, c + 15)
                    if lo < hi {
                        for j in lo..<hi { p[j] = max(p[j], 3.0 * exp(-CGFloat((j - c) * (j - c)) / 34)) }
                        piles[w.id] = p
                    }
                }
                if c >= 0 && c < p.count {
                    let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: c, width: p.count, pileHeight: p[c], isDock: w.isDock)
                    footY = (prefs.theme == .rain) ? (w.rect.minY + 1.0) : (sp.upperY + 2.5)
                }
            }
            place(foot: CGPoint(x: w.rect.minX + attachDX, y: footY))
        } else if (dragging || free) && !window.isVisible {
            window.orderFrontRegardless()
        }
    }
}

private func currentSnowFrame() -> Int { frame }

class SnowView: NSView {
    var origin = CGPoint.zero
    override var isFlipped: Bool { true }

    override func draw(_ dirty: NSRect) {
        let prefs = SnowPreferences.shared
        guard prefs.isEnabled, !isMeetingPaused,
              let ctx = NSGraphicsContext.current?.cgContext else { return }
        let theme = prefs.theme

        ctx.clip(to: CGRect(x: 0, y: menuBarH, width: bounds.width, height: max(0, bounds.height - menuBarH)))
        if !blockers.isEmpty {
            let cp = CGMutablePath(); cp.addRect(bounds)
            for b in blockers { cp.addRect(b.offsetBy(dx: -origin.x, dy: -origin.y)) }
            ctx.addPath(cp); ctx.clip(using: .evenOdd)
        }

        // 0. Atmospheric Corner Frost / Soft Rain Rainbow
        let rgb = CGColorSpaceCreateDeviceRGB()
        if prefs.atmosphereFX {
            if theme == .snow && prefs.flakeLimit >= 340 {
                let frostGrad = CGGradient(
                    colorsSpace: rgb,
                    colors: [
                        NSColor(calibratedRed: 0.84, green: 0.94, blue: 1.0, alpha: 0.16).cgColor,
                        NSColor(calibratedRed: 0.80, green: 0.92, blue: 1.0, alpha: 0.0).cgColor
                    ] as CFArray,
                    locations: [0.0, 1.0]
                )!
                ctx.drawRadialGradient(frostGrad, startCenter: CGPoint(x: 0, y: menuBarH), startRadius: 4, endCenter: CGPoint(x: 0, y: menuBarH), endRadius: 210, options: [])
                ctx.drawRadialGradient(frostGrad, startCenter: CGPoint(x: bounds.width, y: menuBarH), startRadius: 4, endCenter: CGPoint(x: bounds.width, y: menuBarH), endRadius: 210, options: [])
            } else if theme == .rain && prefs.flakeLimit <= 260 {
                let arcCenter = CGPoint(x: bounds.width * 0.78, y: menuBarH + 190)
                let colors: [NSColor] = [
                    NSColor(calibratedRed: 1.0, green: 0.35, blue: 0.35, alpha: 0.08),
                    NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.28, alpha: 0.08),
                    NSColor(calibratedRed: 0.30, green: 0.86, blue: 0.55, alpha: 0.08),
                    NSColor(calibratedRed: 0.32, green: 0.70, blue: 1.0, alpha: 0.08)
                ]
                for (idx, col) in colors.enumerated() {
                    ctx.setStrokeColor(col.cgColor)
                    ctx.setLineWidth(5.5)
                    ctx.addArc(center: arcCenter, radius: 148 - CGFloat(idx) * 5.5, startAngle: .pi, endAngle: 0, clockwise: false)
                    ctx.strokePath()
                }
            }
        }

        // 1. Surface Accumulations (Volumetric Snowdrifts / Glossy Puddles / Leaf Beds / Sand Dunes)
        let topGradColor: NSColor
        let botGradColor: NSColor
        let crestColor: NSColor?
        switch theme {
        case .snow:
            topGradColor = NSColor(calibratedRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.98)
            botGradColor = NSColor(calibratedRed: 0.80, green: 0.90, blue: 0.99, alpha: 0.96)
            crestColor = NSColor(calibratedRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.85)
        case .rain:
            topGradColor = NSColor(calibratedRed: 0.60, green: 0.90, blue: 1.0, alpha: 0.66)
            botGradColor = NSColor(calibratedRed: 0.22, green: 0.56, blue: 0.90, alpha: 0.48)
            crestColor = NSColor(calibratedRed: 0.86, green: 0.97, blue: 1.0, alpha: 0.85)
        case .autumn:
            topGradColor = NSColor(calibratedRed: 0.88, green: 0.48, blue: 0.14, alpha: 0.92)
            botGradColor = NSColor(calibratedRed: 0.56, green: 0.22, blue: 0.08, alpha: 0.88)
            crestColor = NSColor(calibratedRed: 0.96, green: 0.66, blue: 0.18, alpha: 0.74)
        case .desert:
            topGradColor = NSColor(calibratedRed: 0.97, green: 0.86, blue: 0.58, alpha: 0.96)
            botGradColor = NSColor(calibratedRed: 0.74, green: 0.53, blue: 0.25, alpha: 0.94)
            crestColor = NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.72, alpha: 0.88)
        }
        let driftGradient = CGGradient(
            colorsSpace: rgb,
            colors: [topGradColor.cgColor, botGradColor.cgColor] as CFArray,
            locations: [0.0, 1.0]
        )!

        for w in wins where !w.excluded {
            guard let p = piles[w.id], (p.max() ?? 0) > 0.20 else { continue }
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 2.5, color: NSColor(white: 0, alpha: 0.22).cgColor)
            let x0 = w.rect.minX - origin.x
            let n = p.count, step = w.isDock ? 2 : 3
            var run: [Int] = []
            func flush() {
                if run.count > 1 {
                    var up: [CGPoint] = []
                    var dn: [CGPoint] = []
                    up.reserveCapacity(run.count)
                    dn.reserveCapacity(run.count)
                    var minY = CGFloat.greatestFiniteMagnitude
                    var maxY = -CGFloat.greatestFiniteMagnitude
                    for idx in run {
                        let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: idx, width: n, pileHeight: p[idx], isDock: w.isDock)
                        let lx = x0 + CGFloat(idx)
                        let uy = sp.upperY - origin.y
                        let dy = sp.lowerY - origin.y
                        if uy < minY { minY = uy }
                        if dy > maxY { maxY = dy }
                        up.append(CGPoint(x: lx, y: uy))
                        dn.append(CGPoint(x: lx, y: dy))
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

                    // Soft drop shadow first, then clipped volumetric gradient fill
                    ctx.saveGState()
                    ctx.setFillColor(topGradColor.cgColor)
                    ctx.addPath(path); ctx.fillPath()
                    ctx.setShadow(offset: .zero, blur: 0, color: nil)
                    ctx.addPath(path); ctx.clip()
                    ctx.drawLinearGradient(driftGradient, start: CGPoint(x: 0, y: minY), end: CGPoint(x: 0, y: maxY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                    ctx.restoreGState()

                    if let crest = crestColor, up.count > 2 {
                        ctx.saveGState()
                        ctx.setShadow(offset: .zero, blur: 0, color: nil)
                        let topLine = CGMutablePath()
                        topLine.move(to: up[0])
                        for k in 1..<up.count {
                            let mid = CGPoint(x: (up[k-1].x + up[k].x) / 2, y: (up[k-1].y + up[k].y) / 2)
                            topLine.addQuadCurve(to: mid, control: up[k-1])
                        }
                        topLine.addLine(to: up[up.count - 1])
                        ctx.setStrokeColor(crest.cgColor)
                        ctx.setLineWidth(theme == .rain ? 1.2 : 1.4)
                        ctx.addPath(topLine); ctx.strokePath()

                        // Subtle twinkling snow sparkles along winter crest
                        if theme == .snow {
                            let fNum = Double(currentSnowFrame()) * 0.08
                            for k in stride(from: 6, to: up.count - 4, by: 26) {
                                let pulse = sin(fNum + Double(k &+ w.id))
                                if pulse > 0.72 {
                                    let sp = up[k]
                                    let a = CGFloat((pulse - 0.72) * 3.2)
                                    ctx.setFillColor(NSColor.white.withAlphaComponent(min(0.95, a)).cgColor)
                                    ctx.fillEllipse(in: CGRect(x: sp.x - 1.1, y: sp.y - 1.1, width: 2.2, height: 2.2))
                                }
                            }
                        }
                        ctx.restoreGState()
                    }
                }
                run = []
            }
            var j = 0
            while j < n {
                let gx = w.rect.minX + CGFloat(j)
                let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: j, width: n, pileHeight: p[j], isDock: w.isDock)
                if p[j] > 0.14 && !covered(CGPoint(x: gx, y: sp.upperY + 0.5), above: w.zi) && !covered(CGPoint(x: gx, y: sp.lowerY - 0.5), above: w.zi) {
                    run.append(j)
                } else { flush() }
                j += step
            }
            flush()

            // Individual colorful settled autumn leaves pinned along the leaf pile
            if theme == .autumn, let leaves = settledLeaves[w.id], !leaves.isEmpty {
                ctx.setShadow(offset: CGSize(width: 0, height: 0.6), blur: 1.2, color: NSColor(white: 0, alpha: 0.25).cgColor)
                for lf in leaves {
                    let ix = Int(lf.relX)
                    guard ix >= 0, ix < n else { continue }
                    let gx = w.rect.minX + lf.relX
                    let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: ix, width: n, pileHeight: p[ix], isDock: w.isDock)
                    guard !covered(CGPoint(x: gx, y: sp.upperY), above: w.zi) else { continue }
                    drawLeafShape(
                        ctx,
                        x: gx - origin.x,
                        y: sp.upperY - origin.y + 0.8,
                        size: lf.size,
                        angle: lf.angle,
                        flipScale: 0.85,
                        color: autumnPalette[lf.variant % autumnPalette.count]
                    )
                }
            }

            // Rain puddle expanding surface ripples
            if theme == .rain, !ripples.isEmpty {
                ctx.setShadow(offset: .zero, blur: 0, color: nil)
                for rp in ripples where rp.winID == w.id {
                    let ix = Int(rp.relX)
                    guard ix >= 0, ix < n else { continue }
                    let gx = w.rect.minX + rp.relX
                    let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: ix, width: n, pileHeight: p[ix], isDock: w.isDock)
                    guard !covered(CGPoint(x: gx, y: sp.upperY), above: w.zi) else { continue }
                    let rad = rp.maxRadius * rp.age
                    let alpha = (1.0 - rp.age) * 0.75
                    ctx.setStrokeColor(NSColor(calibratedRed: 0.85, green: 0.96, blue: 1.0, alpha: alpha).cgColor)
                    ctx.setLineWidth(1.1)
                    ctx.strokeEllipse(in: CGRect(x: gx - origin.x - rad, y: sp.upperY - origin.y - 1.3, width: rad * 2, height: 2.6))
                }
            }
            ctx.restoreGState()
        }

        // 2. Desert Rolling Tumbleweeds + Autonomous Cleaner + Throwables + Live Events
        if theme == .desert, !tumbleweeds.isEmpty {
            for tw in tumbleweeds {
                if isFlakeOverExcludedFrontWindow(CGPoint(x: tw.x, y: tw.y)) { continue }
                drawTumbleweed(ctx, x: tw.x - origin.x, y: tw.y - origin.y, radius: tw.radius, angle: tw.angle)
            }
        }
        drawExtraEffects(ctx, origin: origin, theme: theme)

        // 3. Falling / Blowing Weather Particles (3-Layer Depth Parallax & Bokeh)
        switch theme {
        case .snow:
            let bokehGrad = CGGradient(
                colorsSpace: rgb,
                colors: [
                    NSColor(white: 1.0, alpha: 0.95).cgColor,
                    NSColor(calibratedRed: 0.84, green: 0.94, blue: 1.0, alpha: 0.45).cgColor,
                    NSColor(calibratedRed: 0.80, green: 0.92, blue: 1.0, alpha: 0.0).cgColor
                ] as CFArray,
                locations: [0.0, 0.55, 1.0]
            )!
            ctx.setShadow(offset: .zero, blur: 1.5, color: NSColor(white: 0, alpha: 0.25).cgColor)
            for f in flakes {
                if isFlakeOverExcludedFrontWindow(CGPoint(x: f.x, y: f.y)) { continue }
                let cx = f.x - origin.x
                let cy = f.y - origin.y
                let r = f.r
                if f.depth == 2 {
                    ctx.saveGState()
                    ctx.setShadow(offset: .zero, blur: 0, color: nil)
                    let center = CGPoint(x: cx, y: cy)
                    ctx.drawRadialGradient(bokehGrad, startCenter: center, startRadius: 0, endCenter: center, endRadius: r * 1.45, options: [])
                    ctx.restoreGState()
                } else {
                    let alpha: CGFloat = f.depth == 0 ? 0.42 : 0.88
                    ctx.setFillColor(NSColor.white.withAlphaComponent(alpha).cgColor)
                    ctx.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
                }
            }

        case .rain:
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ctx.setLineCap(.round)
            for f in flakes {
                if isFlakeOverExcludedFrontWindow(CGPoint(x: f.x, y: f.y)) { continue }
                let lx = f.x - origin.x
                let ly = f.y - origin.y
                let tailX = lx - f.vx * 1.85
                let tailY = ly - f.vy * 1.85
                let depthAlpha: CGFloat = f.depth == 0 ? 0.24 : (f.depth == 1 ? 0.45 : 0.68)
                ctx.setStrokeColor(NSColor(calibratedRed: 0.66, green: 0.89, blue: 1.0, alpha: min(0.86, depthAlpha + f.r * 0.10)).cgColor)
                ctx.setLineWidth(max(0.9, f.r * 0.78))
                ctx.move(to: CGPoint(x: tailX, y: tailY))
                ctx.addLine(to: CGPoint(x: lx, y: ly))
                ctx.strokePath()
            }
            ctx.restoreGState()

        case .autumn:
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 1.8, color: NSColor(white: 0, alpha: 0.25).cgColor)
            for f in flakes {
                if isFlakeOverExcludedFrontWindow(CGPoint(x: f.x, y: f.y)) { continue }
                let flip = max(0.30, abs(cos(f.ph * 0.9)))
                drawLeafShape(
                    ctx,
                    x: f.x - origin.x,
                    y: f.y - origin.y,
                    size: f.r,
                    angle: f.spin,
                    flipScale: flip,
                    color: autumnPalette[f.variant % autumnPalette.count]
                )
            }
            ctx.restoreGState()

        case .desert:
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 1.0, color: NSColor(calibratedRed: 0.35, green: 0.22, blue: 0.06, alpha: 0.22).cgColor)
            ctx.setLineCap(.round)
            for f in flakes {
                if isFlakeOverExcludedFrontWindow(CGPoint(x: f.x, y: f.y)) { continue }
                let col = sandPalette[f.variant % sandPalette.count]
                let lx = f.x - origin.x
                let ly = f.y - origin.y
                if abs(f.vx) > 2.2 {
                    ctx.setStrokeColor(col.cgColor)
                    ctx.setLineWidth(f.r * 1.05)
                    ctx.move(to: CGPoint(x: lx - f.vx * 1.1, y: ly - f.vy * 0.8))
                    ctx.addLine(to: CGPoint(x: lx, y: ly))
                    ctx.strokePath()
                } else {
                    ctx.setFillColor(col.cgColor)
                    ctx.fillEllipse(in: CGRect(x: lx - f.r, y: ly - f.r, width: f.r * 2, height: f.r * 1.7))
                }
            }
            ctx.restoreGState()
        }

        // 4. Interactive Scrape & Splash Burst Particles
        if !bursts.isEmpty {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            for b in bursts {
                if isFlakeOverExcludedFrontWindow(CGPoint(x: b.x, y: b.y)) { continue }
                let fade = max(0, 1.0 - b.life / b.maxLife)
                let lx = b.x - origin.x
                let ly = b.y - origin.y
                switch b.theme {
                case .snow:
                    ctx.setFillColor(NSColor(white: 1.0, alpha: 0.9 * fade).cgColor)
                    ctx.fillEllipse(in: CGRect(x: lx - b.size, y: ly - b.size, width: b.size * 2, height: b.size * 2))
                case .rain:
                    ctx.setFillColor(NSColor(calibratedRed: 0.65, green: 0.90, blue: 1.0, alpha: 0.85 * fade).cgColor)
                    ctx.fillEllipse(in: CGRect(x: lx - b.size, y: ly - b.size, width: b.size * 1.8, height: b.size * 2.2))
                case .autumn:
                    let col = autumnPalette[b.variant % autumnPalette.count].withAlphaComponent(0.95 * fade)
                    drawLeafShape(ctx, x: lx, y: ly, size: b.size, angle: b.spin, flipScale: 0.8, color: col)
                case .desert:
                    ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.82, blue: 0.54, alpha: 0.78 * fade).cgColor)
                    let r = b.size * (1.0 + (1.0 - fade) * 0.6)
                    ctx.fillEllipse(in: CGRect(x: lx - r, y: ly - r, width: r * 2, height: r * 2))
                }
            }
            ctx.restoreGState()
        }
    }

    private func drawLeafShape(_ ctx: CGContext, x: CGFloat, y: CGFloat, size: CGFloat, angle: CGFloat, flipScale: CGFloat, color: NSColor) {
        ctx.saveGState()
        ctx.translateBy(x: x, y: y)
        ctx.rotate(by: angle)
        ctx.scaleBy(x: 1.0, y: flipScale)

        let p = CGMutablePath()
        p.move(to: CGPoint(x: -size * 1.15, y: 0))
        p.addQuadCurve(to: CGPoint(x: size * 1.15, y: 0), control: CGPoint(x: -size * 0.1, y: -size * 0.92))
        p.addQuadCurve(to: CGPoint(x: -size * 1.15, y: 0), control: CGPoint(x: -size * 0.1, y: size * 0.92))
        p.closeSubpath()
        ctx.setFillColor(color.cgColor)
        ctx.addPath(p); ctx.fillPath()

        ctx.setStrokeColor(NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.55, alpha: 0.45).cgColor)
        ctx.setLineWidth(0.75)
        ctx.move(to: CGPoint(x: -size * 1.35, y: 0))
        ctx.addLine(to: CGPoint(x: size * 0.85, y: 0))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawTumbleweed(_ ctx: CGContext, x: CGFloat, y: CGFloat, radius: CGFloat, angle: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: x, y: y)
        ctx.rotate(by: angle)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.66, green: 0.47, blue: 0.24, alpha: 0.92).cgColor)
        ctx.setLineWidth(1.15)
        for i in 0..<5 {
            ctx.saveGState()
            ctx.rotate(by: CGFloat(i) * 0.62)
            ctx.strokeEllipse(in: CGRect(x: -radius, y: -radius * 0.68, width: radius * 2, height: radius * 1.36))
            ctx.restoreGState()
        }
        ctx.setStrokeColor(NSColor(calibratedRed: 0.82, green: 0.64, blue: 0.36, alpha: 0.75).cgColor)
        ctx.setLineWidth(0.9)
        ctx.move(to: CGPoint(x: -radius * 0.8, y: 0)); ctx.addLine(to: CGPoint(x: radius * 0.8, y: 0)); ctx.strokePath()
        ctx.move(to: CGPoint(x: 0, y: -radius * 0.8)); ctx.addLine(to: CGPoint(x: 0, y: radius * 0.8)); ctx.strokePath()
        ctx.restoreGState()
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var overlays: [(NSWindow, SnowView)] = []
    var item: NSStatusItem!
    var shovel: Shovel!
    var snowman: Snowman!
    var pet: DesktopPet!
    let customizer = MascotCustomizerController()
    var popover: NSPopover!
    let popoverVM = PopoverViewModel()
    var themeCancellable: AnyCancellable?
    var updateCancellable: AnyCancellable?
    var styleCancellable: AnyCancellable?
    var liveWeatherCancellable: AnyCancellable?
    var globalMouseMonitor: Any?
    var localMouseMonitor: Any?
    var optionClickMonitor: Any?
    var lastAppliedTheme: WeatherTheme = SnowPreferences.shared.theme

    func applicationDidFinishLaunching(_ n: Notification) {
        setupMainMenu()
        let installLocation = AppInstallService.classify(bundlePath: Bundle.main.bundlePath)
        LaunchAtLoginService.shared.configureOnLaunchIfNeeded(location: installLocation)

        setupOverlays()
        shovel = Shovel()
        snowman = Snowman()
        pet = DesktopPet()
        activeMascotRef = snowman
        MusicBeatMonitor.startIfNeeded()

        customizer.onStyleChanged = { [weak self] in
            self?.snowman?.view.needsDisplay = true
            self?.pet?.view.needsDisplay = true
        }
        snowman.onOpenCustomizer = { [weak self] in
            guard let self = self else { return }
            let pt = CGPoint(x: self.snowman.window.frame.midX, y: self.snowman.window.frame.maxY)
            self.customizer.toggle(near: pt)
        }
        pet.onOpenCustomizer = { [weak self] in
            guard let self = self else { return }
            let pt = CGPoint(x: self.pet.window.frame.midX, y: self.pet.window.frame.maxY)
            self.customizer.toggle(near: pt)
        }

        setupMouseHitTestMonitors()
        setupStatusItemAndPopover()
        refreshWindows()
        syncPopoverHeight()

        if AppInstallService.shouldPromptMoveOnLaunch(location: installLocation) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                self?.promptMoveToApplicationsIfNeeded(location: installLocation)
            }
        }

        themeCancellable = SnowPreferences.shared.$theme
            .receive(on: RunLoop.main)
            .sink { [weak self] newTheme in
                self?.handleThemeChange(newTheme)
            }

        styleCancellable = SnowPreferences.shared.$mascotStyle
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.snowman?.view.needsDisplay = true
                self?.pet?.view.needsDisplay = true
            }

        updateCancellable = UpdateStateStore.shared.$availableUpdate
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                self.syncPopoverHeight()
                self.updateStatusBarIcon(for: SnowPreferences.shared.theme)
            }

        liveWeatherCancellable = SnowPreferences.shared.$liveWeatherSync
            .receive(on: RunLoop.main)
            .sink { enabled in
                if enabled { LiveWeatherService.syncNow() }
            }

        AnonymousTelemetry.ping(appVersion: appVersion, theme: SnowPreferences.shared.theme)
        Updater.check(silent: true)
        Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { _ in
            if SnowPreferences.shared.liveWeatherSync {
                LiveWeatherService.syncNow()
            }
        }
        Timer.scheduledTimer(withTimeInterval: 14400, repeats: true) { _ in
            Updater.check(silent: true)
        }
        Timer.scheduledTimer(withTimeInterval: 86400, repeats: true) { _ in
            AnonymousTelemetry.ping(appVersion: appVersion, theme: SnowPreferences.shared.theme, event: "daily_active")
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            Updater.check(silent: true)
        }
        let t = Timer(timeInterval: 1.0 / 120, repeats: true) { _ in self.tick() }
        RunLoop.main.add(t, forMode: .common)
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
            cachedDockRect = nil
            self.setupOverlays()
        }
    }

    func handleThemeChange(_ newTheme: WeatherTheme) {
        updateStatusBarIcon(for: newTheme)
        shovel?.view.needsDisplay = true
        snowman?.view.needsDisplay = true
        pet?.view.needsDisplay = true
        guard newTheme != lastAppliedTheme else { return }
        lastAppliedTheme = newTheme
        AnonymousTelemetry.ping(appVersion: appVersion, theme: newTheme, event: "theme_change")
        clear()
        flakes.removeAll()
        bursts.removeAll()
        ripples.removeAll()
        tumbleweeds.removeAll()
        thrownProjectiles.removeAll()
        miniSnowmen.removeAll()
        activeLiveEvent = nil
        cleanerBot.active = false
        if let first = overlays.first {
            let all = overlays.map { CGRect(origin: $0.1.origin, size: $0.1.bounds.size) }
            let unionBounds = all.reduce(first.1.bounds.offsetBy(dx: first.1.origin.x, dy: first.1.origin.y)) { $0.union($1) }
            seedInitialParticles(unionBounds, theme: newTheme)
        }
        overlays.forEach { $0.1.needsDisplay = true }
    }

    func updateStatusBarIcon(for theme: WeatherTheme) {
        guard let btn = item?.button else { return }
        let updateInfo = UpdateStateStore.shared.availableUpdate
        let img = NSImage(systemSymbolName: theme.symbolName, accessibilityDescription: "Snowtop")
            ?? NSImage(systemSymbolName: theme.fallbackSymbolName, accessibilityDescription: "Snowtop")

        if let img = img {
            let cfg = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            let sym = img.withSymbolConfiguration(cfg) ?? img
            if let info = updateInfo {
                item.length = 28
                sym.isTemplate = true
                btn.image = sym
                btn.imagePosition = .imageLeading
                let dotAttr: [NSAttributedString.Key: Any] = [
                    .foregroundColor: NSColor.systemOrange,
                    .font: NSFont.systemFont(ofSize: 12, weight: .black),
                    .baselineOffset: 3
                ]
                btn.attributedTitle = NSAttributedString(string: "•", attributes: dotAttr)
                btn.toolTip = "Snowtop: доступно обновление v\(info.version)"
            } else {
                item.length = NSStatusItem.squareLength
                sym.isTemplate = true
                btn.image = sym
                btn.title = ""
                btn.toolTip = "Snowtop v\(appVersion)"
            }
        } else {
            item.length = NSStatusItem.squareLength
            btn.image = nil
            btn.title = updateInfo != nil ? "❄•" : "❄"
        }
    }

    func syncPopoverHeight() {
        var h: CGFloat = 746
        if UpdateStateStore.shared.availableUpdate != nil { h += 74 }
        if AppInstallService.canOfferMoveToApplications() { h += 58 }
        popover?.contentSize = NSSize(width: 356, height: h)
    }

    func unionScreenBounds() -> CGRect {
        guard let first = overlays.first else {
            return NSScreen.screens.first?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        }
        let all = overlays.map { CGRect(origin: $0.1.origin, size: $0.1.bounds.size) }
        return all.reduce(first.1.bounds.offsetBy(dx: first.1.origin.x, dy: first.1.origin.y)) { $0.union($1) }
    }

    func setupMouseHitTestMonitors() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp]
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            self?.updateOverlayMousePassthrough()
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.updateOverlayMousePassthrough()
            return event
        }
        optionClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            guard let self = self,
                  SnowPreferences.shared.isEnabled,
                  event.modifierFlags.contains(.option) else { return }
            let m = NSEvent.mouseLocation
            let cgPoint = CGPoint(x: m.x, y: primaryHeight() - m.y)
            DispatchQueue.main.async {
                if event.modifierFlags.contains(.shift) && SnowPreferences.shared.theme == .snow {
                    spawnSnowmanPair(at: cgPoint, bounds: self.unionScreenBounds())
                } else {
                    spawnThrowable(at: cgPoint, bounds: self.unionScreenBounds(), theme: SnowPreferences.shared.theme)
                }
            }
        }
    }

    func updateOverlayMousePassthrough() {
        for (win, _) in overlays where !win.ignoresMouseEvents {
            win.ignoresMouseEvents = true
        }
        let cursor = NSEvent.mouseLocation
        let screenH = primaryHeight()
        let shovelDrag = shovel?.dragging ?? false
        let snowmanDrag = snowman?.dragging ?? false
        let petDrag = pet?.dragging ?? false
        shovel?.syncMouseInteractivity(cursor: cursor, screenHeight: screenH)
        snowman?.syncMouseInteractivity(cursor: cursor, screenHeight: screenH, shovelDragging: shovelDrag || petDrag)
        pet?.syncMouseInteractivity(cursor: cursor, screenHeight: screenH, otherDragging: shovelDrag || snowmanDrag)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            if let decoded = MascotStyle.decodeShareURL(url) {
                if let theme = decoded.theme {
                    SnowPreferences.shared.theme = theme
                }
                SnowPreferences.shared.mascotStyle = decoded.style
                if let showPet = decoded.showPet {
                    SnowPreferences.shared.showPet = showPet
                }
                SnowPreferences.shared.showSnowman = true
                snowman?.view.needsDisplay = true
                pet?.view.needsDisplay = true
                customizer.show(near: nil)
                return
            }
        }
    }

    func setupMainMenu() {
        let mainMenu = NSMenu()

        // 1. Application Menu (Snowtop: ⌘, / ⌘H / ⌘Q)
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu(title: "Snowtop")
        appMenuItem.submenu = appMenu

        let settingsItem = appMenu.addItem(withTitle: "Настройки Snowtop…", action: #selector(openSettingsFromMenu), keyEquivalent: ",")
        settingsItem.target = self

        if AppInstallService.canOfferMoveToApplications() {
            let moveItem = appMenu.addItem(withTitle: "Перенести в Программы", action: #selector(moveToApplicationsFromMenu), keyEquivalent: "")
            moveItem.target = self
        }

        appMenu.addItem(.separator())
        let hideItem = appMenu.addItem(withTitle: "Скрыть Snowtop", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        hideItem.target = NSApp

        appMenu.addItem(.separator())
        let quitItem = appMenu.addItem(withTitle: "Выйти из Snowtop", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self

        // 2. File / Window Menu (⌘W)
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Окно")
        windowMenuItem.submenu = windowMenu
        let closeItem = windowMenu.addItem(withTitle: "Закрыть окно", action: #selector(closeKeyWindowOrPopover), keyEquivalent: "w")
        closeItem.target = self

        // 3. Edit Menu (Правка: ⌘Z / ⌘⇧Z / ⌘X / ⌘C / ⌘V / ⌘A)
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Правка")
        editMenuItem.submenu = editMenu
        editMenu.addItem(withTitle: "Отменить", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Повторить", action: Selector(("redo:")), keyEquivalent: "Z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Вырезать", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Скопировать", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Вставить", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Выбрать всё", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        NSApp.mainMenu = mainMenu
    }

    func promptMoveToApplicationsIfNeeded(location: AppInstallLocation) {
        let reason: String
        switch location {
        case .translocated:
            reason = "Сейчас Snowtop открыт во временной карантинной папке macOS (AppTranslocation), которая очищается после перезагрузки."
        case .diskImage:
            reason = "Сейчас Snowtop запущен с временного образа диска (/Volumes), который пропадёт после отключения или перезагрузки."
        case .downloadsOrTemp:
            reason = "Сейчас Snowtop запущен из папки «Загрузки» или временной директории."
        case .applications, .developmentOrCustom:
            return
        }
        let message = "\(reason)\n\nПеренести Snowtop.app в папку «Программы» (/Applications), снять карантин и включить автозапуск при входе в систему?"
        if Updater.alert("Перенести Snowtop в «Программы»?", message, ok: "Перенести в Программы", cancel: "Позже") {
            performMoveToApplications()
        }
    }

    func performMoveToApplications() {
        popover?.performClose(nil)
        let currentPath = Bundle.main.bundlePath
        do {
            let installedPath = try AppInstallService.installBundleToApplications(sourceBundlePath: currentPath)
            LaunchAtLoginService.shared.markPendingEnableAfterMove()

            let fm = FileManager.default
            let loc = AppInstallService.classify(bundlePath: currentPath)
            let parentDir = (currentPath as NSString).deletingLastPathComponent
            let shouldRemoveOld = (installedPath != currentPath && loc == .downloadsOrTemp && fm.isWritableFile(atPath: parentDir))
            let cleanupCmd = shouldRemoveOld ? "rm -rf \"\(currentPath)\" 2>/dev/null || true" : ":"
            let pid = ProcessInfo.processInfo.processIdentifier

            let relaunchScript = """
            while kill -0 \(pid) 2>/dev/null; do sleep 0.15; done
            \(cleanupCmd)
            /usr/bin/open "\(installedPath)"
            """
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/sh")
            proc.arguments = ["-c", relaunchScript]
            try proc.run()
            NSApp.terminate(nil)
        } catch {
            _ = Updater.alert("Не удалось перенести Snowtop", error.localizedDescription)
        }
    }

    func setupStatusItemAndPopover() {
        popoverVM.onClearSnow = { [weak self] in self?.clear() }
        popoverVM.onResetShovel = { [weak self] in self?.resetShovel() }
        popoverVM.onResetSnowman = { [weak self] in self?.resetSnowman() }
        popoverVM.onResetPet = { [weak self] in self?.pet?.reset() }
        popoverVM.onOpenCustomizer = { [weak self] in
            self?.popover.performClose(nil)
            self?.customizer.show(near: nil)
        }
        popoverVM.onThrowSnowball = { [weak self] in
            guard let self = self else { return }
            spawnThrowable(bounds: self.unionScreenBounds(), theme: SnowPreferences.shared.theme)
        }
        popoverVM.onSpawnSnowmanPair = { [weak self] in
            guard let self = self else { return }
            if SnowPreferences.shared.theme != .snow {
                SnowPreferences.shared.theme = .snow
            }
            spawnSnowmanPair(bounds: self.unionScreenBounds())
        }
        popoverVM.onTriggerLiveEvent = { [weak self] in
            guard let self = self else { return }
            triggerLiveEventNow(bounds: self.unionScreenBounds(), theme: SnowPreferences.shared.theme)
        }
        popoverVM.onHidePopover = { [weak self] in self?.popover.performClose(nil) }
        popoverVM.onShowPopover = { [weak self] in self?.showPopover() }
        popoverVM.onMoveToApplications = { [weak self] in self?.performMoveToApplications() }

        popover = NSPopover()
        popover.contentSize = NSSize(width: 356, height: 746)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: SnowtopPopoverView(vm: popoverVM))

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.isVisible = true
        if let btn = item.button {
            updateStatusBarIcon(for: SnowPreferences.shared.theme)
            btn.target = self
            btn.action = #selector(statusBarClicked(_:))
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc func statusBarClicked(_ sender: NSStatusBarButton) {
        if let event = NSApp.currentEvent,
           (event.type == .rightMouseUp || event.modifierFlags.contains(.control)) {
            let prefs = SnowPreferences.shared
            let th = prefs.theme
            let menu = NSMenu()
            if let info = UpdateStateStore.shared.availableUpdate {
                let upd = menu.addItem(withTitle: "Обновить Snowtop до v\(info.version)", action: #selector(installUpdateFromMenu), keyEquivalent: "")
                upd.target = self
                menu.addItem(.separator())
            }
            if AppInstallService.canOfferMoveToApplications() {
                let moveItem = menu.addItem(withTitle: "Перенести в Программы", action: #selector(moveToApplicationsFromMenu), keyEquivalent: "")
                moveItem.target = self
                menu.addItem(.separator())
            }

            let settingsItem = menu.addItem(withTitle: "Настройки Snowtop…", action: #selector(openSettingsFromMenu), keyEquivalent: ",")
            settingsItem.target = self
            menu.addItem(.separator())

            let pauseTitle = prefs.isEnabled ? th.pauseActionTitle : th.resumeActionTitle
            menu.addItem(withTitle: pauseTitle, action: #selector(toggleSnow), keyEquivalent: "").target = self
            menu.addItem(withTitle: th.clearButtonTitle, action: #selector(clear), keyEquivalent: "").target = self

            menu.addItem(.separator())
            for candidate in WeatherTheme.allCases {
                let m = menu.addItem(withTitle: "Тема: \(candidate.title)", action: #selector(selectThemeFromMenu(_:)), keyEquivalent: "")
                m.target = self
                m.representedObject = candidate.rawValue
                m.state = (candidate == th) ? .on : .off
            }
            menu.addItem(.separator())

            let shovelItem = menu.addItem(withTitle: th.toolToggleTitle, action: #selector(toggleShovel), keyEquivalent: "")
            shovelItem.target = self
            shovelItem.state = prefs.showShovel ? .on : .off

            let snowmanItem = menu.addItem(withTitle: th.mascotToggleTitle, action: #selector(toggleSnowman), keyEquivalent: "")
            snowmanItem.target = self
            snowmanItem.state = prefs.showSnowman ? .on : .off

            let dockItem = menu.addItem(withTitle: th.dockToggleTitle, action: #selector(toggleDockSnow), keyEquivalent: "")
            dockItem.target = self
            dockItem.state = prefs.dockSnow ? .on : .off

            let petItem = menu.addItem(withTitle: "Питомец-котёнок на экране", action: #selector(togglePet), keyEquivalent: "")
            petItem.target = self
            petItem.state = prefs.showPet ? .on : .off

            let cleanerItem = menu.addItem(withTitle: "Авто-уборщик на Dock", action: #selector(toggleAutoCleaner), keyEquivalent: "")
            cleanerItem.target = self
            cleanerItem.state = prefs.autoCleaner ? .on : .off

            let customItem = menu.addItem(withTitle: "Настроить стиль фигурок…", action: #selector(openCustomizerFromMenu), keyEquivalent: "")
            customItem.target = self

            menu.addItem(withTitle: "Вернуть фигурки на место", action: #selector(resetFigures), keyEquivalent: "").target = self
            menu.addItem(.separator())

            let loginItem = menu.addItem(withTitle: "Запускать при входе в систему", action: #selector(toggleLaunchAtLoginFromMenu), keyEquivalent: "")
            loginItem.target = self
            loginItem.state = LaunchAtLoginService.shared.isEnabled ? .on : .off

            menu.addItem(withTitle: "Проверить обновления…", action: #selector(checkUpdatesFromMenu), keyEquivalent: "").target = self
            menu.addItem(.separator())

            let quitItem = menu.addItem(withTitle: "Выйти из Snowtop", action: #selector(quit), keyEquivalent: "q")
            quitItem.keyEquivalentModifierMask = [.command]
            quitItem.target = self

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

    @objc func selectThemeFromMenu(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let parsed = WeatherTheme(rawValue: raw) {
            SnowPreferences.shared.theme = parsed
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

    func applyCursorSweepIfNeeded() {
        let prefs = SnowPreferences.shared
        let m = NSEvent.mouseLocation
        let currCG = CGPoint(x: m.x, y: primaryHeight() - m.y)
        defer { prevCursorCG = currCG }
        guard prefs.cursorSweep && prefs.isEnabled && !isMeetingPaused,
              let prev = prevCursorCG else { return }

        let dx = currCG.x - prev.x
        for w in wins where !w.excluded {
            guard var p = piles[w.id] else { continue }
            let ix = Int(currCG.x - w.rect.minX)
            guard ix >= 4, ix < p.count - 4 else { continue }
            if let spd = cursorSweepSpeed(prevPoint: prev, currPoint: currCG, windowRect: w.rect, pileAtX: p[ix]),
               !covered(CGPoint(x: currCG.x, y: w.rect.minY + 1), above: w.zi) {
                let rad = 10
                var scooped: CGFloat = 0
                for d in -rad...rad {
                    let j = ix + d
                    if j >= 1 && j < p.count - 1 {
                        let factor = 0.14 * (1.0 - CGFloat(abs(d)) / CGFloat(rad + 1))
                        let delta = p[j] * factor
                        p[j] = max(0, p[j] - delta)
                        scooped += delta
                    }
                }
                if scooped > 0.3 {
                    piles[w.id] = p
                    spawnBurst(at: CGPoint(x: currCG.x, y: w.rect.minY - 2), count: min(4, max(1, Int(spd / 8))), theme: prefs.theme, kickX: dx * 0.35, upward: 2.0)
                }
                break
            }
        }
    }

    var tickN = 0
    func tick() {
        guard let first = overlays.first else { return }
        let prev = wins.map { $0.rect }
        refreshWindows()
        if isMeetingPaused {
            shovel?.window.orderOut(nil)
            snowman?.window.orderOut(nil)
            pet?.window.orderOut(nil)
            overlays.forEach { $0.1.needsDisplay = true }
            return
        }
        applyCursorSweepIfNeeded()
        shovel?.update()
        snowman?.update()
        pet?.update()
        updateOverlayMousePassthrough()
        let moved = prev != wins.map { $0.rect } || (shovel?.dragging ?? false) || (snowman?.dragging ?? false) || (pet?.dragging ?? false)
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
    @objc func togglePet() {
        SnowPreferences.shared.showPet.toggle()
    }
    @objc func toggleAutoCleaner() {
        SnowPreferences.shared.autoCleaner.toggle()
    }
    @objc func openCustomizerFromMenu() {
        customizer.show(near: nil)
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
        SnowPreferences.shared.showPet = true
        shovel.reset()
        snowman.reset()
        pet?.reset()
    }
    @objc func clear() {
        for k in piles.keys { piles[k] = [CGFloat](repeating: 0, count: piles[k]!.count) }
        settledLeaves.removeAll()
        ripples.removeAll()
        waitingSnowballs.removeAll()
        miniSnowmen.removeAll()
        overlays.forEach { $0.1.needsDisplay = true }
    }
    @objc func installUpdateFromMenu() {
        if let info = UpdateStateStore.shared.availableUpdate {
            Updater.installAvailable(info)
        } else {
            Updater.check(silent: false)
        }
    }
    @objc func checkUpdatesFromMenu() {
        Updater.check(silent: false)
    }
    @objc func openSettingsFromMenu() {
        showPopover()
    }
    @objc func moveToApplicationsFromMenu() {
        performMoveToApplications()
    }
    @objc func toggleLaunchAtLoginFromMenu() {
        let next = !LaunchAtLoginService.shared.isEnabled
        popoverVM.setLoginItem(next)
    }
    @objc func closeKeyWindowOrPopover() {
        if popover?.isShown == true {
            popover.performClose(nil)
        } else {
            NSApp.keyWindow?.performClose(nil)
        }
    }
    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let d = AppDelegate()
app.delegate = d
app.run()
