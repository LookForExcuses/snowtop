import Cocoa

public struct AppEntry: Codable, Equatable, Hashable {
    public var bundleID: String
    public var name: String
    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
    public var key: String { bundleID.isEmpty ? name : bundleID }
}

public final class ExclusionStore {
    public static let shared = ExclusionStore()
    private let defaults: UserDefaults
    private let storageKey: String
    public private(set) var entries: [AppEntry] = []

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
        entries.append(entry)
        entries.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
        return true
    }

    public func remove(at index: Int) {
        guard entries.indices.contains(index) else { return }
        entries.remove(at: index)
        save()
    }

    public func remove(bundleID: String?, ownerName: String) {
        let bid = bundleID ?? ""
        entries.removeAll { e in
            (!bid.isEmpty && !e.bundleID.isEmpty && e.bundleID == bid) ||
            (e.name.caseInsensitiveCompare(ownerName) == .orderedSame)
        }
        save()
    }
}

public struct WindowOcclusionBox {
    public var rect: CGRect
    public var real: CGRect
    public var ledge: Bool
    public var excluded: Bool
    public init(rect: CGRect, real: CGRect, ledge: Bool = false, excluded: Bool = false) {
        self.rect = rect
        self.real = real
        self.ledge = ledge
        self.excluded = excluded
    }
}

public func isPointCovered(_ pt: CGPoint, above idx: Int, boxes: [WindowOcclusionBox], maxPile: CGFloat = 10) -> Bool {
    let limit = min(idx, boxes.count)
    for i in 0..<limit where !boxes[i].ledge {
        let r = CGRect(x: boxes[i].real.minX,
                       y: min(boxes[i].real.minY, boxes[i].rect.minY) - (boxes[i].excluded ? (maxPile + 6) : 0),
                       width: boxes[i].real.width,
                       height: boxes[i].real.height + (boxes[i].excluded ? (maxPile + 6) : max(0, boxes[i].real.minY - boxes[i].rect.minY)))
        if r.contains(pt) { return true }
    }
    return false
}

public func isFlakeMaskedByExcludedFrontWindow(_ pt: CGPoint, boxes: [WindowOcclusionBox]) -> Bool {
    for b in boxes where !b.ledge {
        if b.real.insetBy(dx: -2, dy: -2).contains(pt) {
            return b.excluded
        }
    }
    return false
}

public struct AXElementDump: Equatable {
    public var role: String
    public var subrole: String
    public var frame: CGRect
    public init(role: String, subrole: String = "", frame: CGRect) {
        self.role = role
        self.subrole = subrole
        self.frame = frame
    }
}

public struct AppReportDiagnostic {
    public var appName: String
    public var bundleID: String
    public var appVersion: String
    public var windowFrame: CGRect
    public var axTrusted: Bool
    public var ledgesOn: Bool
    public var detectedLedgesCount: Int
    public var topAXElements: [AXElementDump]
    public var snowtopVersion: String
    public var macOSVersion: String

    public init(appName: String, bundleID: String, appVersion: String, windowFrame: CGRect,
                axTrusted: Bool, ledgesOn: Bool, detectedLedgesCount: Int,
                topAXElements: [AXElementDump], snowtopVersion: String, macOSVersion: String) {
        self.appName = appName
        self.bundleID = bundleID
        self.appVersion = appVersion
        self.windowFrame = windowFrame
        self.axTrusted = axTrusted
        self.ledgesOn = ledgesOn
        self.detectedLedgesCount = detectedLedgesCount
        self.topAXElements = topAXElements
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
            lines.append("> Скриншот скопирован в буфер обмена — нажмите **⌘V (Cmd+V)** прямо в это поле, чтобы вставить картинку.")
        } else {
            lines.append("_Прикрепите или вставьте скриншот (Cmd+V)_")
        }
        lines.append("")
        lines.append("### Диагностика приложения")
        lines.append("- **Приложение:** \(appName) (`\(bundleID.isEmpty ? "unknown" : bundleID)`, v\(appVersion.isEmpty ? "?" : appVersion))")
        lines.append("- **Окно:** `x=\(Int(windowFrame.minX)), y=\(Int(windowFrame.minY)), w=\(Int(windowFrame.width)), h=\(Int(windowFrame.height))`")
        lines.append("- **Snowtop:** `v\(snowtopVersion)` | macOS `\(macOSVersion)`")
        lines.append("- **Accessibility:** `trusted=\(axTrusted)`, `ledgesOn=\(ledgesOn)`, `detectedLedges=\(detectedLedgesCount)`")
        if !topAXElements.isEmpty {
            lines.append("")
            lines.append("<details><summary>AX-элементы в верхней части окна (\(topAXElements.count))</summary>")
            lines.append("")
            lines.append("```")
            for el in topAXElements.prefix(35) {
                let sr = el.subrole.isEmpty ? "" : " (\(el.subrole))"
                let dx = Int(el.frame.minX - windowFrame.minX)
                let dy = Int(el.frame.minY - windowFrame.minY)
                lines.append("\(el.role)\(sr) @ dx=\(dx), dy=\(dy), w=\(Int(el.frame.width)), h=\(Int(el.frame.height))")
            }
            lines.append("```")
            lines.append("</details>")
        }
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
