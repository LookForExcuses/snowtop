import Cocoa

func expect(_ cond: Bool, _ msg: String) {
    if !cond {
        fputs("FAIL: \(msg)\n", stderr)
        exit(1)
    }
}

@main
struct TestRunner {
    static func main() {
        let suiteName = "dev.lookforexcuses.snowtop.tests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            fputs("FAIL: could not create test UserDefaults\n", stderr)
            exit(1)
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // 1. ExclusionStore add / duplicate / persistence / remove
        let store = ExclusionStore(defaults: defaults, key: "excl")
        expect(store.entries.isEmpty, "initial store empty")
        expect(!store.isExcluded(bundleID: "com.spotify.client", ownerName: "Spotify"), "not excluded initially")

        expect(store.add(AppEntry(bundleID: "com.spotify.client", name: "Spotify")), "first add succeeds")
        expect(!store.add(AppEntry(bundleID: "com.spotify.client", name: "Spotify")), "duplicate add rejected")
        expect(store.isExcluded(bundleID: "com.spotify.client", ownerName: "OtherName"), "excluded by bundleID")
        expect(store.isExcluded(bundleID: "", ownerName: "spotify"), "excluded by case-insensitive name")

        store.add(AppEntry(bundleID: "company.thebrowser.dia", name: "Dia"))
        expect(store.entries.count == 2, "two entries stored")
        expect(store.entries[0].name == "Dia" && store.entries[1].name == "Spotify", "sorted alphabetically")

        // Reload from UserDefaults
        let reloaded = ExclusionStore(defaults: defaults, key: "excl")
        expect(reloaded.entries.count == 2, "persisted across reload")
        expect(reloaded.isExcluded(bundleID: "company.thebrowser.dia", ownerName: "Dia"), "reloaded has Dia")

        reloaded.remove(at: 0)
        expect(reloaded.entries.count == 1, "removed index 0")
        expect(!reloaded.isExcluded(bundleID: "company.thebrowser.dia", ownerName: "Dia"), "Dia no longer excluded")
        expect(reloaded.isExcluded(bundleID: "com.spotify.client", ownerName: "Spotify"), "Spotify still excluded")

        // 2. AppReportDiagnostic Markdown & GitHub Issue URL
        let els = [
            AXElementDump(role: "AXTabGroup", subrole: "", frame: CGRect(x: 180, y: 45, width: 600, height: 28)),
            AXElementDump(role: "AXTextField", subrole: "AXSearchField", frame: CGRect(x: 200, y: 80, width: 420, height: 24))
        ]
        let diag = AppReportDiagnostic(
            appName: "Dia",
            bundleID: "company.thebrowser.dia",
            appVersion: "1.4.2",
            windowFrame: CGRect(x: 100, y: 33, width: 1400, height: 850),
            axTrusted: true,
            ledgesOn: true,
            detectedLedgesCount: 3,
            topAXElements: els,
            snowtopVersion: "0.4.0",
            macOSVersion: "15.4"
        )

        let md = diag.formatMarkdown(comment: "Снег ложится мимо вкладок", hasScreenshotInClipboard: true)
        expect(md.contains("Снег ложится мимо вкладок"), "comment included")
        expect(md.contains("⌘V"), "clipboard hint included")
        expect(md.contains("company.thebrowser.dia"), "bundleID included")
        expect(md.contains("AXTabGroup @ dx=80, dy=12"), "relative AX coordinates included")

        let url = diag.makeGitHubIssueURL(repo: "LookForExcuses/snowtop", comment: "Баг", hasScreenshotInClipboard: false)
        expect(url != nil, "GitHub URL generated")
        expect(url!.absoluteString.hasPrefix("https://github.com/LookForExcuses/snowtop/issues/new?"), "correct GitHub endpoint")
        expect(url!.absoluteString.contains("labels=app-compat"), "label attached")

        // 3. Excluded foreground window occludes snow from background window at identical bounds (Dia over Antigravity case)
        let diaReal = CGRect(x: 0, y: 33, width: 1512, height: 864)
        let agRect = CGRect(x: 0, y: 45, width: 1512, height: 852)
        let boxes = [
            WindowOcclusionBox(rect: diaReal, real: diaReal, ledge: false, excluded: true),
            WindowOcclusionBox(rect: agRect, real: diaReal, ledge: false, excluded: false)
        ]
        // Snow drift on Antigravity (y=42..46) must be covered by excluded Dia in front (zi=0 < 1)
        expect(isPointCovered(CGPoint(x: 500, y: 42), above: 1, boxes: boxes, maxPile: 10), "excluded Dia hides Antigravity drift behind it")
        expect(isPointCovered(CGPoint(x: 500, y: 46), above: 1, boxes: boxes, maxPile: 10), "excluded Dia hides Antigravity top edge behind it")
        expect(!isPointCovered(CGPoint(x: 500, y: 42), above: 0, boxes: boxes, maxPile: 10), "front window itself is not covered")
        expect(isFlakeMaskedByExcludedFrontWindow(CGPoint(x: 500, y: 200), boxes: boxes), "flakes over front excluded Dia are hidden")

        // 4. Non-excluded Spotify in front of excluded fullscreen Dia: flakes and drifts MUST be visible!
        let spotifyFrontBoxes = [
            WindowOcclusionBox(rect: agRect, real: diaReal, ledge: false, excluded: false), // Spotify front (zi=0)
            WindowOcclusionBox(rect: diaReal, real: diaReal, ledge: false, excluded: true)  // Excluded Dia behind (zi=1)
        ]
        expect(!isFlakeMaskedByExcludedFrontWindow(CGPoint(x: 500, y: 200), boxes: spotifyFrontBoxes), "flakes over front Spotify must NOT be hidden by background excluded Dia")
        expect(!isFlakeMaskedByExcludedFrontWindow(CGPoint(x: 500, y: 38), boxes: spotifyFrontBoxes), "flakes falling in top band y=33..45 over front Spotify must NOT be hidden")
        expect(!isPointCovered(CGPoint(x: 500, y: 44), above: 0, boxes: spotifyFrontBoxes, maxPile: 10), "front Spotify drift is not covered by background Dia")

        // 5. Background window ledges (e.g. AI Unlocker buttons at y=200) must be hidden behind ANY fullscreen window (excluded or not)
        expect(isPointCovered(CGPoint(x: 500, y: 200), above: 1, boxes: boxes, maxPile: 10), "background ledges hidden behind excluded Dia")
        expect(isPointCovered(CGPoint(x: 500, y: 200), above: 1, boxes: spotifyFrontBoxes, maxPile: 10), "background ledges hidden behind Spotify")

        print("ALL TESTS PASSED")
    }
}
