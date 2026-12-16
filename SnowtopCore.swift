import Cocoa
import Combine

public struct AppEntry: Codable, Equatable, Hashable, Identifiable {
    public var bundleID: String
    public var name: String
    public var id: String { key }
    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
    public var key: String { bundleID.isEmpty ? name : bundleID }
}

public final class SnowPreferences: ObservableObject {
    public static let shared = SnowPreferences()
    private let defaults: UserDefaults

    @Published public var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: "snow.isEnabled") }
    }
    @Published public var flakeLimit: Double {
        didSet {
            let clamped = min(480, max(60, flakeLimit))
            if clamped != flakeLimit { flakeLimit = clamped; return }
            defaults.set(clamped, forKey: "snow.flakeLimit")
        }
    }
    @Published public var maxDrift: Double {
        didSet {
            let clamped = min(18, max(5, maxDrift))
            if clamped != maxDrift { maxDrift = clamped; return }
            defaults.set(clamped, forKey: "snow.maxDrift")
        }
    }
    @Published public var wind: Double {
        didSet {
            let clamped = min(1.2, max(-1.2, wind))
            if clamped != wind { wind = clamped; return }
            defaults.set(clamped, forKey: "snow.wind")
        }
    }
    @Published public var showShovel: Bool {
        didSet { defaults.set(showShovel, forKey: "snow.showShovel") }
    }
    @Published public var showSnowman: Bool {
        didSet { defaults.set(showSnowman, forKey: "snow.showSnowman") }
    }
    @Published public var dockSnow: Bool {
        didSet { defaults.set(dockSnow, forKey: "snow.dockSnow") }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.isEnabled = defaults.object(forKey: "snow.isEnabled") as? Bool ?? true
        let savedFlakes = defaults.object(forKey: "snow.flakeLimit") as? Double ?? 260
        self.flakeLimit = min(480, max(60, savedFlakes))
        let savedDrift = defaults.object(forKey: "snow.maxDrift") as? Double ?? 10
        self.maxDrift = min(18, max(5, savedDrift))
        let savedWind = defaults.object(forKey: "snow.wind") as? Double ?? 0
        self.wind = min(1.2, max(-1.2, savedWind))
        self.showShovel = defaults.object(forKey: "snow.showShovel") as? Bool ?? true
        self.showSnowman = defaults.object(forKey: "snow.showSnowman") as? Bool ?? true
        self.dockSnow = defaults.object(forKey: "snow.dockSnow") as? Bool ?? true
    }

    public func resetWeather() {
        isEnabled = true
        flakeLimit = 260
        maxDrift = 10
        wind = 0
        showShovel = true
        showSnowman = true
        dockSnow = true
    }
}

public final class ExclusionStore: ObservableObject {
    public static let shared = ExclusionStore()
    private let defaults: UserDefaults
    private let storageKey: String
    @Published public private(set) var entries: [AppEntry] = []

    public init(defaults: UserDefaults = .standard, key: String = "excludedAppsV1") {
        self.defaults = defaults
        self.storageKey = key
        load()
    }

    public func load() {
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([AppEntry].self, from: data) {
            entries = decoded
        } else {
            entries = []
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: storageKey)
        }
    }

    public func isExcluded(bundleID: String?, ownerName: String) -> Bool {
        let bid = bundleID ?? ""
        return entries.contains { e in
            (!bid.isEmpty && !e.bundleID.isEmpty && e.bundleID == bid) ||
            (e.name.caseInsensitiveCompare(ownerName) == .orderedSame)
        }
    }

    @discardableResult
    public func add(_ entry: AppEntry) -> Bool {
        guard !isExcluded(bundleID: entry.bundleID, ownerName: entry.name) else { return false }
        var next = entries
        next.append(entry)
        next.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        entries = next
        save()
        return true
    }

    public func remove(at index: Int) {
        guard entries.indices.contains(index) else { return }
        var next = entries
        next.remove(at: index)
        entries = next
        save()
    }

    public func remove(_ entry: AppEntry) {
        entries.removeAll { $0.key == entry.key }
        save()
    }
}

// MARK: - Pure geometry & Dock visibility helpers (tested)

public let snowCornerRadius: CGFloat = 10
public let dockCornerRadius: CGFloat = 20

public func windowCornerInset(_ ix: Int, width n: Int, radius: CGFloat = snowCornerRadius) -> CGFloat {
    let d = CGFloat(min(ix, n - ix))
    if d >= radius { return 0 }
    let t = radius - d
    return radius - (radius * radius - t * t).squareRoot()
}

/// Computes the vertical interval `(upperY, lowerY)` of the snow drift at column `ix`.
/// When `isDock` is true, uses the larger rounded Dock capsule radius (`~20pt`) and wraps smoothly down both rounded ends of the Dock.
public func driftVerticalSpan(
    windowTop: CGFloat,
    menuBarH: CGFloat,
    ix: Int,
    width n: Int,
    pileHeight h: CGFloat,
    isDock: Bool = false
) -> (upperY: CGFloat, lowerY: CGFloat) {
    let rad = isDock ? dockCornerRadius : snowCornerRadius
    let c = windowCornerInset(ix, width: n, radius: rad)
    let edgeY = windowTop + c
    let headroom = max(0, edgeY - menuBarH)
    let upH = min(h, headroom)
    let squeezed = max(0, h - upH)
    let d = CGFloat(min(ix, n - ix))
    if isDock {
        // Smooth wrap around the rounded left/right ends of the Dock capsule
        let endCap = min(1, d / 5.0)
        let cornerWrap = d < rad ? (1.0 - d / rad) * min(h * 0.55, 5.5) : 0
        let downH = (2.2 + cornerWrap) * endCap
        return (edgeY - upH, edgeY + downH)
    } else {
        let edgeFade = min(1, d / 14.0)
        let downH = (1.8 + 0.26 * squeezed) * edgeFade
        return (edgeY - upH, edgeY + downH)
    }
}

/// Determines whether snow on the macOS Dock should be active:
/// - Active when all app windows are hidden (`appWindowRects.isEmpty`) or only non-maximized windows are open without overlapping the Dock.
/// - Immediately cleared (`false`) when the Dock is hidden (`bottomInset < 32`), when any window is fullscreen / maximized (`>= 85%` of workspace width & height), or when any window overlaps the Dock area.
public func shouldShowDockSnow(
    screenSize: CGSize,
    menuBarH: CGFloat,
    bottomInset: CGFloat,
    dockRect: CGRect,
    appWindowRects: [CGRect]
) -> Bool {
    guard bottomInset >= 32, dockRect.width >= 120, dockRect.height >= 36 else { return false }
    let workW = screenSize.width
    let workH = max(1, screenSize.height - menuBarH - bottomInset)
    for r in appWindowRects {
        // Fullscreen window
        if r.width >= screenSize.width * 0.95 && r.height >= screenSize.height * 0.95 {
            return false
        }
        // Fully expanded / maximized window filling the desktop workspace
        if r.width >= workW * 0.85 && r.height >= workH * 0.85 {
            return false
        }
        // Window overlapping or touching the Dock capsule
        if r.maxY >= dockRect.minY - 10 && r.maxX > dockRect.minX + 8 && r.minX < dockRect.maxX - 8 {
            return false
        }
    }
    return true
}

public struct WindowOcclusionBox {
    public var real: CGRect
    public var excluded: Bool
    public init(real: CGRect, excluded: Bool = false) {
        self.real = real
        self.excluded = excluded
    }
}

public func isPointCovered(_ pt: CGPoint, above idx: Int, boxes: [WindowOcclusionBox], maxPile: CGFloat = 10) -> Bool {
    let limit = min(idx, boxes.count)
    for i in 0..<limit {
        let topPad: CGFloat = boxes[i].excluded ? (maxPile + 6) : 0
        let r = CGRect(x: boxes[i].real.minX,
                       y: boxes[i].real.minY - topPad,
                       width: boxes[i].real.width,
                       height: boxes[i].real.height + topPad)
        if r.contains(pt) { return true }
    }
    return false
}

public func isFlakeMaskedByExcludedFrontWindow(_ pt: CGPoint, boxes: [WindowOcclusionBox]) -> Bool {
    for b in boxes {
        if b.real.insetBy(dx: -2, dy: -2).contains(pt) {
            return b.excluded
        }
    }
    return false
}

// MARK: - Bug report diagnostics

public struct AppReportDiagnostic {
    public var appName: String
    public var bundleID: String
    public var appVersion: String
    public var windowFrame: CGRect
    public var menuBarHeight: CGFloat
    public var snowtopVersion: String
    public var macOSVersion: String

    public init(appName: String, bundleID: String, appVersion: String, windowFrame: CGRect,
                menuBarHeight: CGFloat, snowtopVersion: String, macOSVersion: String) {
        self.appName = appName
        self.bundleID = bundleID
        self.appVersion = appVersion
        self.windowFrame = windowFrame
        self.menuBarHeight = menuBarHeight
        self.snowtopVersion = snowtopVersion
        self.macOSVersion = macOSVersion
    }

    public func formatMarkdown(comment: String, hasScreenshotInClipboard: Bool) -> String {
        let trimmed = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        var lines: [String] = []
        lines.append("### Описание проблемы")
        lines.append(trimmed.isEmpty ? "_Опишите, что не так со снегом в этом приложении_" : trimmed)
        lines.append("")
        lines.append("### Скриншот")
        if hasScreenshotInClipboard {
            lines.append("> Скриншот скопирован в буфер обмена: нажмите **Cmd+V** прямо в это поле, чтобы вставить картинку.")
        } else {
            lines.append("_Прикрепите или вставьте скриншот (Cmd+V)_")
        }
        lines.append("")
        lines.append("### Диагностика приложения")
        lines.append("- **Приложение:** \(appName) (`\(bundleID.isEmpty ? "unknown" : bundleID)`, v\(appVersion.isEmpty ? "?" : appVersion))")
        lines.append("- **Окно:** `x=\(Int(windowFrame.minX)), y=\(Int(windowFrame.minY)), w=\(Int(windowFrame.width)), h=\(Int(windowFrame.height))` (menuBarH=`\(Int(menuBarHeight))`)")
        lines.append("- **Snowtop:** `v\(snowtopVersion)` | macOS `\(macOSVersion)`")
        return lines.joined(separator: "\n")
    }

    public func makeGitHubIssueURL(repo: String, comment: String, hasScreenshotInClipboard: Bool) -> URL? {
        let title = "[App] \(appName): снег ложится некорректно"
        let body = formatMarkdown(comment: comment, hasScreenshotInClipboard: hasScreenshotInClipboard)
        var comps = URLComponents(string: "https://github.com/\(repo)/issues/new")
        comps?.queryItems = [
            URLQueryItem(name: "title", value: title),
            URLQueryItem(name: "labels", value: "app-compat"),
            URLQueryItem(name: "body", value: body)
        ]
        return comps?.url
    }
}
