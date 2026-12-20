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

        // 2. Drift geometry: menu-docked window vs free window
        let menuBarH: CGFloat = 33
        let dockedSpan = driftVerticalSpan(windowTop: 33, menuBarH: menuBarH, ix: 200, width: 1200, pileHeight: 10)
        expect(abs(dockedSpan.upperY - 33) < 0.01, "menu-docked drift never enters menu bar (< 33)")
        expect(dockedSpan.lowerY <= 38.0, "menu-docked overhang (\(dockedSpan.lowerY)) stays strictly above traffic lights & title text (38.5pt)")
        expect(dockedSpan.lowerY >= 36.5, "menu-docked overhang is still clearly visible (~4pt)")

        let freeSpan = driftVerticalSpan(windowTop: 140, menuBarH: menuBarH, ix: 200, width: 1200, pileHeight: 10)
        expect(abs(freeSpan.upperY - 130) < 0.01, "free window grows full 10pt drift upward")
        expect(abs(freeSpan.lowerY - 141.8) < 0.01, "free window base hugs top edge by ~1.8pt without covering titlebar")

        let cornerSpan = driftVerticalSpan(windowTop: 140, menuBarH: menuBarH, ix: 2, width: 1200, pileHeight: 2)
        expect(cornerSpan.upperY > 138, "corner curves downward smoothly with rounded window corner")

        // 3. Z-order occlusion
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
            snowtopVersion: "1.2.0",
            macOSVersion: "15.4"
        )
        let md = diag.formatMarkdown(comment: "Проверка", hasScreenshotInClipboard: true)
        expect(md.contains("com.tdesktop.Telegram"), "bundleID included")
        expect(md.contains("Cmd+V"), "clipboard hint included")
        let url = diag.makeGitHubIssueURL(repo: "LookForExcuses/snowtop", comment: "Баг", hasScreenshotInClipboard: false)
        expect(url != nil && url!.absoluteString.contains("labels=app-compat"), "GitHub issue URL valid")

        // 5. SnowPreferences clamping, persistence, themes & direction presets
        let prefs = SnowPreferences(defaults: defaults)
        expect(prefs.isEnabled && prefs.showShovel && prefs.theme == .snow, "defaults enabled on snow theme")
        prefs.flakeLimit = 9999
        expect(prefs.flakeLimit == 480, "flakeLimit clamped to max 480")
        prefs.maxDrift = 2
        expect(prefs.maxDrift == 5, "maxDrift clamped to min 5")
        prefs.wind = -9
        expect(prefs.wind == -SnowPreferences.maxWindMagnitude, "wind clamped to -2.4")

        prefs.theme = .desert
        prefs.applyDirectionPreset(.gusts)
        expect(prefs.gustyWind && prefs.activeDirectionPreset == .gusts, "gusts preset enabled")
        prefs.applyDirectionPreset(.left)
        expect(!prefs.gustyWind && prefs.wind < -1.0 && prefs.activeDirectionPreset == .left, "left direction preset applied")
        prefs.applyDirectionPreset(.right)
        expect(!prefs.gustyWind && prefs.wind > 1.0 && prefs.activeDirectionPreset == .right, "right direction preset applied")

        let prefsReloaded = SnowPreferences(defaults: defaults)
        expect(prefsReloaded.theme == .desert && prefsReloaded.flakeLimit == 480 && prefsReloaded.maxDrift == 5 && prefsReloaded.wind > 1.0, "SnowPreferences theme & direction persisted")
        prefsReloaded.showShovel = false
        prefsReloaded.showSnowman = false
        prefsReloaded.dockSnow = false
        let prefsToggles = SnowPreferences(defaults: defaults)
        expect(!prefsToggles.showShovel && !prefsToggles.showSnowman && !prefsToggles.dockSnow, "Shovel, Snowman and Dock toggles persisted")
        prefsToggles.resetWeather()
        expect(prefsToggles.flakeLimit == 260 && prefsToggles.maxDrift == 10 && prefsToggles.wind == 0 && !prefsToggles.gustyWind && prefsToggles.showShovel && prefsToggles.showSnowman && prefsToggles.dockSnow, "SnowPreferences reset works")

        // 6. Multi-season particle trajectories & umbrella canopy deflection
        let rainLeft = particleStepVelocity(theme: .rain, size: 1.6, baseVy: 10, phase: 0, sway: 0, wind: -1.5)
        let rainRight = particleStepVelocity(theme: .rain, size: 1.6, baseVy: 10, phase: 0, sway: 0, wind: 1.5)
        expect(rainLeft.dx < -4.0 && rainRight.dx > 4.0 && rainLeft.dy == 10, "Rain streaks tilt strongly left/right with direction")

        let desertCalmWind = effectiveWind(baseWind: 0, gusty: false, timeSeconds: 1.0, theme: .desert)
        expect(desertCalmWind > 0.3, "Desert carries natural horizontal sand breeze even at 0 slider")

        let gustA = effectiveWind(baseWind: 0, gusty: true, timeSeconds: 1.5, theme: .autumn)
        let gustB = effectiveWind(baseWind: 0, gusty: true, timeSeconds: 8.5, theme: .autumn)
        expect(gustA > 0.5 && gustB < -0.5, "Gusty wind swings between positive and negative gusts over time")

        let umbrellaFoot = CGPoint(x: 300, y: 140)
        expect(hitsUmbrellaCanopy(prevPoint: CGPoint(x: 302, y: 105), currPoint: CGPoint(x: 302, y: 118), umbrellaFoot: umbrellaFoot), "Raindrop crossing umbrella dome center is deflected")
        expect(!hitsUmbrellaCanopy(prevPoint: CGPoint(x: 360, y: 105), currPoint: CGPoint(x: 360, y: 125), umbrellaFoot: umbrellaFoot), "Raindrop outside umbrella canopy passes freely")
        expect(WeatherTheme.rain.pileCapMultiplier < WeatherTheme.snow.pileCapMultiplier, "Rain puddles stay sleeker than snowdrifts")

        // 7. Dock snow visibility & rounded end wrapping
        let screenSize = CGSize(width: 1920, height: 1080)
        let dockCapsule = CGRect(x: 373, y: 997, width: 1173, height: 78)
        expect(shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 85, dockRect: dockCapsule, appWindowRects: []), "Dock snow active when all apps hidden")
        expect(shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 85, dockRect: dockCapsule, appWindowRects: [CGRect(x: 400, y: 150, width: 600, height: 420)]), "Dock snow active with small non-overlapping window")
        expect(!shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 85, dockRect: dockCapsule, appWindowRects: [CGRect(x: 0, y: 30, width: 1920, height: 965)]), "Dock snow cleared when any app is fully expanded")
        expect(!shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 0, dockRect: dockCapsule, appWindowRects: []), "Dock snow cleared when Dock is hidden in fullscreen")
        expect(!shouldShowDockSnow(screenSize: screenSize, menuBarH: 30, bottomInset: 85, dockRect: dockCapsule, appWindowRects: [CGRect(x: 500, y: 600, width: 700, height: 420)]), "Dock snow cleared when window overlaps Dock")

        let dockEndSpan = driftVerticalSpan(windowTop: 997, menuBarH: 30, ix: 4, width: 1173, pileHeight: 10, isDock: true)
        let dockMidSpan = driftVerticalSpan(windowTop: 997, menuBarH: 30, ix: 500, width: 1173, pileHeight: 10, isDock: true)
        expect(dockEndSpan.upperY > dockMidSpan.upperY + 5, "Dock snow curves downward along rounded capsule ends")
        expect(dockEndSpan.lowerY - dockEndSpan.upperY >= 3.5, "Dock end wrap retains visible snow thickness around capsule corner")

        // 8. Anonymous install & active usage telemetry payload
        let telPayload1 = AnonymousTelemetry.makePayload(defaults: defaults, appVersion: "1.2.1", theme: .rain)
        expect(telPayload1["event"] == "first_launch", "First telemetry payload records first_launch")
        expect((telPayload1["installId"]?.count ?? 0) >= 32, "Generated installId is a valid UUID string")
        expect(telPayload1["theme"] == "rain" && telPayload1["appVersion"] == "1.2.1", "Telemetry payload encodes theme & version")
        let telPayload2 = AnonymousTelemetry.makePayload(defaults: defaults, appVersion: "1.2.1", theme: .desert)
        expect(telPayload2["installId"] == telPayload1["installId"] && telPayload2["event"] == "app_launch", "Subsequent launch reuses stable installId and sends app_launch")

        // 9. Auto-updater manifest parser, version comparator & AppTranslocation target resolver
        expect(UpdateManifestParser.isVersionNewer("v1.2.2", than: "1.2.1"), "v1.2.2 is newer than 1.2.1")
        expect(UpdateManifestParser.isVersionNewer("1.2.2", than: "0.4.2"), "1.2.2 is newer than early 0.4.2 build")
        expect(!UpdateManifestParser.isVersionNewer("1.2.2", than: "1.2.2"), "Same version is not newer")
        expect(!UpdateManifestParser.isVersionNewer("1.1.0", than: "1.2.2"), "Older version is not newer")

        let vercelJSON = """
        {
          "version": "1.2.2",
          "tag": "v1.2.2",
          "criticalBelow": "1.2.0",
          "downloadUrl": "https://snowtop-chi.vercel.app/api/download?src=updater",
          "fallbackUrl": "https://github.com/LookForExcuses/snowtop/releases/latest/download/Snowtop-1.2.2.zip",
          "cdnUrl": "https://snowtop-chi.vercel.app/downloads/Snowtop-1.2.2.zip",
          "title": "Доступна актуальная сборка Snowtop v1.2.2",
          "notice": "Исправлена привязка к окнам и челке MacBook."
        }
        """.data(using: .utf8)!
        let parsedCrit = UpdateManifestParser.parseVercelManifest(vercelJSON, currentVersion: "0.5.0")
        expect(parsedCrit != nil && parsedCrit?.version == "1.2.2" && parsedCrit?.isCritical == true, "Early 0.5.0 build parses 1.2.2 manifest as critical update")
        let parsedMinor = UpdateManifestParser.parseVercelManifest(vercelJSON, currentVersion: "1.2.1")
        expect(parsedMinor != nil && parsedMinor?.isCritical == false, "1.2.1 build parses 1.2.2 manifest as normal update")
        expect(UpdateManifestParser.parseVercelManifest(vercelJSON, currentVersion: "1.2.2") == nil, "Up-to-date 1.2.2 build returns nil update")

        let ghJSON = """
        {
          "tag_name": "v1.2.2",
          "body": "## Что нового\\nИсправлена работа поверх всех окон и добавлено автоуведомление.",
          "assets": [
            { "browser_download_url": "https://github.com/LookForExcuses/snowtop/releases/download/v1.2.2/Snowtop-1.2.2.zip" }
          ]
        }
        """.data(using: .utf8)!
        let parsedGH = UpdateManifestParser.parseGitHubRelease(ghJSON, currentVersion: "1.0.0")
        expect(parsedGH != nil && parsedGH?.version == "1.2.2" && parsedGH?.isCritical == true, "GitHub release fallback parses tag, zip URL and critical flag")

        let translocated = "/private/var/folders/xx/yy/T/AppTranslocation/ABC/d/Snowtop.app"
        expect(
            UpdateManifestParser.resolveInstallTargetPath(
                currentBundlePath: translocated,
                parentWritable: false,
                applicationsWritable: true,
                homeDirectory: "/Users/test"
            ) == "/Applications/Snowtop.app",
            "AppTranslocation build upgrades cleanly into /Applications/Snowtop.app"
        )
        expect(
            UpdateManifestParser.resolveInstallTargetPath(
                currentBundlePath: translocated,
                parentWritable: false,
                applicationsWritable: false,
                homeDirectory: "/Users/test"
            ) == "/Users/test/Applications/Snowtop.app",
            "Non-admin AppTranslocation build falls back to ~/Applications/Snowtop.app"
        )
        expect(
            UpdateManifestParser.resolveInstallTargetPath(
                currentBundlePath: "/Applications/Snowtop.app",
                parentWritable: true,
                applicationsWritable: true,
                homeDirectory: "/Users/test"
            ) == "/Applications/Snowtop.app",
            "Installed /Applications/Snowtop.app updates in place"
        )

        expect(UpdateManifestParser.shouldAutoPromptModal(defaults: defaults, version: "1.2.2", isCritical: true, now: 1000), "First prompt for 1.2.2 allowed")
        UpdateManifestParser.recordModalPrompt(defaults: defaults, version: "1.2.2", now: 1000)
        expect(!UpdateManifestParser.shouldAutoPromptModal(defaults: defaults, version: "1.2.2", isCritical: true, now: 2000), "Cooldown suppresses duplicate modal right away")
        expect(UpdateManifestParser.shouldAutoPromptModal(defaults: defaults, version: "1.2.2", isCritical: true, now: 1000 + 4 * 3600 + 5), "Critical update re-prompts after 4 hours")

        print("ALL TESTS PASSED")
    }
}
