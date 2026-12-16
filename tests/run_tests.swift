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

        let reloaded = ExclusionStore(defaults: defaults, key: "excl")
        expect(reloaded.entries.count == 2, "persisted across reload")
        reloaded.remove(at: 0)
        expect(!reloaded.isExcluded(bundleID: "company.thebrowser.dia", ownerName: "Dia"), "Dia removed")
        expect(reloaded.isExcluded(bundleID: "com.spotify.client", ownerName: "Spotify"), "Spotify still excluded")

        // 2. Drift geometry: menu-docked window (Telegram at y=33, traffic lights at y=38.5) vs free window (y=140)
        let menuBarH: CGFloat = 33
        // Menu-docked window at full pile height (10pt)
        let dockedSpan = driftVerticalSpan(windowTop: 33, menuBarH: menuBarH, ix: 200, width: 1200, pileHeight: 10)
        expect(abs(dockedSpan.upperY - 33) < 0.01, "menu-docked drift never enters menu bar (< 33)")
        expect(dockedSpan.lowerY <= 38.0, "menu-docked overhang (\(dockedSpan.lowerY)) stays strictly above traffic lights & title text (38.5pt)")
        expect(dockedSpan.lowerY >= 36.5, "menu-docked overhang is still clearly visible (~4pt)")

        // Free-floating window at y=140 with full pile height (10pt)
        let freeSpan = driftVerticalSpan(windowTop: 140, menuBarH: menuBarH, ix: 200, width: 1200, pileHeight: 10)
        expect(abs(freeSpan.upperY - 130) < 0.01, "free window grows full 10pt drift upward")
        expect(abs(freeSpan.lowerY - 141.8) < 0.01, "free window base hugs top edge by ~1.8pt without covering titlebar")

        // Rounded corner follow at ix=2
        let cornerSpan = driftVerticalSpan(windowTop: 140, menuBarH: menuBarH, ix: 2, width: 1200, pileHeight: 2)
        expect(cornerSpan.upperY > 138, "corner curves downward smoothly with rounded window corner")

        // 3. Z-order occlusion: excluded Dia in front vs excluded Dia in background
        let fullRect = CGRect(x: 0, y: 33, width: 1512, height: 864)
        let diaFrontBoxes = [
            WindowOcclusionBox(real: fullRect, excluded: true),
            WindowOcclusionBox(real: fullRect, excluded: false)
        ]
        expect(isPointCovered(CGPoint(x: 500, y: 35), above: 1, boxes: diaFrontBoxes, maxPile: 10), "front excluded Dia hides background drift")
        expect(isFlakeMaskedByExcludedFrontWindow(CGPoint(x: 500, y: 200), boxes: diaFrontBoxes), "flakes hidden over front excluded Dia")

        let spotifyFrontBoxes = [
            WindowOcclusionBox(real: fullRect, excluded: false),
            WindowOcclusionBox(real: fullRect, excluded: true)
        ]
        expect(!isFlakeMaskedByExcludedFrontWindow(CGPoint(x: 500, y: 200), boxes: spotifyFrontBoxes), "flakes visible over front Spotify even with excluded Dia behind")
        expect(!isPointCovered(CGPoint(x: 500, y: 35), above: 0, boxes: spotifyFrontBoxes, maxPile: 10), "front Spotify drift not covered by background Dia")

        // 4. AppReportDiagnostic Markdown & GitHub Issue URL
        let diag = AppReportDiagnostic(
            appName: "Telegram",
            bundleID: "com.tdesktop.Telegram",
            appVersion: "11.5",
            windowFrame: CGRect(x: 0, y: 33, width: 1512, height: 864),
            menuBarHeight: 33,
            snowtopVersion: "0.5.0",
            macOSVersion: "15.4"
        )
        let md = diag.formatMarkdown(comment: "Проверка", hasScreenshotInClipboard: true)
        expect(md.contains("com.tdesktop.Telegram"), "bundleID included")
        expect(md.contains("Cmd+V"), "clipboard hint included")
        let url = diag.makeGitHubIssueURL(repo: "LookForExcuses/snowtop", comment: "Баг", hasScreenshotInClipboard: false)
        expect(url != nil && url!.absoluteString.contains("labels=app-compat"), "GitHub issue URL valid")

        // 5. SnowPreferences clamping & persistence
        let prefs = SnowPreferences(defaults: defaults)
        expect(prefs.isEnabled && prefs.showShovel, "defaults enabled")
        prefs.flakeLimit = 9999
        expect(prefs.flakeLimit == 480, "flakeLimit clamped to max 480")
        prefs.maxDrift = 2
        expect(prefs.maxDrift == 5, "maxDrift clamped to min 5")
        prefs.wind = -5
        expect(prefs.wind == -1.2, "wind clamped to -1.2")
        let prefsReloaded = SnowPreferences(defaults: defaults)
        expect(prefsReloaded.flakeLimit == 480 && prefsReloaded.maxDrift == 5 && prefsReloaded.wind == -1.2, "SnowPreferences persisted")
        prefsReloaded.showShovel = false
        prefsReloaded.showSnowman = false
        prefsReloaded.dockSnow = false
        let prefsToggles = SnowPreferences(defaults: defaults)
        expect(!prefsToggles.showShovel && !prefsToggles.showSnowman && !prefsToggles.dockSnow, "Shovel, Snowman and Dock toggles persisted")
        prefsToggles.resetWeather()
        expect(prefsToggles.flakeLimit == 260 && prefsToggles.maxDrift == 10 && prefsToggles.wind == 0 && prefsToggles.showShovel && prefsToggles.showSnowman && prefsToggles.dockSnow, "SnowPreferences reset works")

        // 6. Dock snow visibility & rounded end wrapping
        let screenSize = CGSize(width: 1920, height: 1080)
        let dockCapsule = CGRect(x: 373, y: 997, width: 1173, height: 78)
        // All apps hidden -> Dock snow active
        expect(shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 85, dockRect: dockCapsule, appWindowRects: []), "Dock snow active when all apps hidden")
        // Small floating window above Dock -> Dock snow active
        expect(shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 85, dockRect: dockCapsule, appWindowRects: [CGRect(x: 400, y: 150, width: 600, height: 420)]), "Dock snow active with small non-overlapping window")
        // Maximized / fully expanded app window -> Dock snow cleared
        expect(!shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 85, dockRect: dockCapsule, appWindowRects: [CGRect(x: 0, y: 30, width: 1920, height: 965)]), "Dock snow cleared when any app is fully expanded")
        // Native fullscreen (bottomInset = 0) -> Dock snow cleared
        expect(!shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 0, dockRect: dockCapsule, appWindowRects: []), "Dock snow cleared when Dock is hidden in fullscreen")
        // Window overlapping Dock -> Dock snow cleared
        expect(!shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 85, dockRect: dockCapsule, appWindowRects: [CGRect(x: 500, y: 600, width: 700, height: 420)]), "Dock snow cleared when window overlaps Dock")

        // Rounded Dock end wrap check (ix=4 inside 20pt Dock corner radius)
        let dockEndSpan = driftVerticalSpan(windowTop: 997, menuBarH: 30, ix: 4, width: 1173, pileHeight: 10, isDock: true)
        let dockMidSpan = driftVerticalSpan(windowTop: 997, menuBarH: 30, ix: 500, width: 1173, pileHeight: 10, isDock: true)
        expect(dockEndSpan.upperY > dockMidSpan.upperY + 5, "Dock snow curves downward along rounded capsule ends")
        expect(dockEndSpan.lowerY - dockEndSpan.upperY >= 3.5, "Dock end wrap retains visible snow thickness around capsule corner")

        print("ALL TESTS PASSED")
    }
}
