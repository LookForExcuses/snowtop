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

        // 10. WindowServer click-through hit-testing (OverlayHitTesting)
        let figFrame = CGRect(x: 400, y: 800, width: 120, height: 130)
        let figCenter = CGPoint(x: 60, y: 26)
        expect(
            !OverlayHitTesting.shouldCaptureMouse(
                dragging: false,
                isEnabled: true,
                isVisible: true,
                cursorScreenPoint: CGPoint(x: 200, y: 500),
                primaryScreenHeight: 982,
                menuBarHeight: 33,
                windowFrame: figFrame,
                localCenter: figCenter,
                radius: 26
            ),
            "Overlay stays ignoresMouseEvents=true when cursor is over other windows"
        )
        expect(
            !OverlayHitTesting.shouldCaptureMouse(
                dragging: false,
                isEnabled: true,
                isVisible: true,
                cursorScreenPoint: CGPoint(x: 410, y: 910),
                primaryScreenHeight: 982,
                menuBarHeight: 33,
                windowFrame: figFrame,
                localCenter: figCenter,
                radius: 26
            ),
            "Transparent margin inside figurine window passes clicks straight through"
        )
        expect(
            OverlayHitTesting.shouldCaptureMouse(
                dragging: false,
                isEnabled: true,
                isVisible: true,
                cursorScreenPoint: CGPoint(x: 460, y: 826),
                primaryScreenHeight: 982,
                menuBarHeight: 33,
                windowFrame: figFrame,
                localCenter: figCenter,
                radius: 26
            ),
            "Direct hover over shovel/snowman silhouette enables mouse capture"
        )
        expect(
            !OverlayHitTesting.shouldCaptureMouse(
                dragging: false,
                isEnabled: true,
                isVisible: true,
                cursorScreenPoint: CGPoint(x: 460, y: 965),
                primaryScreenHeight: 982,
                menuBarHeight: 33,
                windowFrame: CGRect(x: 400, y: 935, width: 120, height: 130),
                localCenter: figCenter,
                radius: 26
            ),
            "Cursor inside macOS menu bar (cgY < menuBarH) never gets intercepted"
        )
        expect(
            OverlayHitTesting.shouldCaptureMouse(
                dragging: true,
                isEnabled: true,
                isVisible: true,
                cursorScreenPoint: CGPoint(x: 120, y: 300),
                primaryScreenHeight: 982,
                menuBarHeight: 33,
                windowFrame: figFrame,
                localCenter: figCenter,
                radius: 26
            ),
            "Active drag keeps mouse capture until release"
        )

        // 11. AppInstallService path classifier & bundle relocation
        let home = "/Users/tester"
        expect(AppInstallService.classify(bundlePath: "/Applications/Snowtop.app", homeDirectory: home) == .applications, "/Applications classified as .applications")
        expect(AppInstallService.classify(bundlePath: "/Users/tester/Applications/Snowtop.app", homeDirectory: home) == .applications, "~/Applications classified as .applications")
        expect(AppInstallService.classify(bundlePath: "/Volumes/Snowtop/Snowtop.app", homeDirectory: home) == .diskImage, "/Volumes classified as .diskImage")
        expect(AppInstallService.classify(bundlePath: "/private/var/folders/ab/cd/T/AppTranslocation/123/d/Snowtop.app", homeDirectory: home) == .translocated, "AppTranslocation classified as .translocated")
        expect(AppInstallService.classify(bundlePath: "/private/var/folders/ab/cd/T/Snowtop.app", homeDirectory: home) == .translocated, "/private/var/folders classified as .translocated")
        expect(AppInstallService.classify(bundlePath: "/Users/tester/Downloads/Snowtop.app", homeDirectory: home) == .downloadsOrTemp, "~/Downloads classified as .downloadsOrTemp")
        expect(AppInstallService.classify(bundlePath: "/Users/tester/Desktop/Snowtop.app", homeDirectory: home) == .downloadsOrTemp, "~/Desktop classified as .downloadsOrTemp")
        expect(AppInstallService.classify(bundlePath: "/tmp/Snowtop.app", homeDirectory: home) == .downloadsOrTemp, "/tmp classified as .downloadsOrTemp")
        expect(AppInstallService.classify(bundlePath: "/Users/tester/dev/snowtop/snowtop-cli", homeDirectory: home) == .developmentOrCustom, "CLI binary without .app classified as .developmentOrCustom")
        expect(AppInstallService.classify(bundlePath: "/Users/tester/dev/snowtop/dist/Snowtop.app", homeDirectory: home) == .developmentOrCustom, "Custom build dir .app classified as .developmentOrCustom")

        expect(AppInstallService.shouldPromptMoveOnLaunch(location: .downloadsOrTemp), "Prompts move from ~/Downloads")
        expect(AppInstallService.shouldPromptMoveOnLaunch(location: .translocated), "Prompts move from AppTranslocation")
        expect(AppInstallService.shouldPromptMoveOnLaunch(location: .diskImage), "Prompts move from /Volumes")
        expect(!AppInstallService.shouldPromptMoveOnLaunch(location: .applications), "Does not prompt when already in /Applications")
        expect(!AppInstallService.shouldPromptMoveOnLaunch(location: .developmentOrCustom), "Does not prompt during CLI/unit test runs")
        expect(AppInstallService.canOfferMoveToApplications(bundlePath: "/Users/tester/Downloads/Snowtop.app", homeDirectory: home), "Offers menu item when running outside /Applications")
        expect(!AppInstallService.canOfferMoveToApplications(bundlePath: "/Applications/Snowtop.app", homeDirectory: home), "Hides move menu item when running inside /Applications")
        expect(!AppInstallService.canOfferMoveToApplications(bundlePath: "/usr/local/bin/snowtop", homeDirectory: home), "Hides move menu item for non-bundle binary")

        let fm = FileManager.default
        let sandbox = fm.temporaryDirectory.appendingPathComponent("snowtop-install-test-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: sandbox) }
        let fakeSrcApp = sandbox.appendingPathComponent("Downloads/Snowtop.app")
        let fakeAppsDir = sandbox.appendingPathComponent("Applications")
        let fakeHomeDir = sandbox.appendingPathComponent("Home")
        try! fm.createDirectory(at: fakeSrcApp.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
        try! "binary".write(to: fakeSrcApp.appendingPathComponent("Contents/MacOS/snowtop"), atomically: true, encoding: .utf8)

        let installedPrimary = try! AppInstallService.installBundleToApplications(
            sourceBundlePath: fakeSrcApp.path,
            applicationsDirectory: fakeAppsDir.path,
            homeDirectory: fakeHomeDir.path,
            runQuarantineClear: false
        )
        expect(installedPrimary == fakeAppsDir.appendingPathComponent("Snowtop.app").path, "Installs into primary /Applications when writable")
        expect(fm.fileExists(atPath: "\(installedPrimary)/Contents/MacOS/snowtop"), "Copied binary exists in installed bundle")

        // 12. LaunchAtLoginService (SMAppService primary + manual opt-out + injectable Plist fallback)
        final class MockSMBackend: LaunchAtLoginBackend {
            var isRegistered = false
            var shouldFail = false
            var registerCalls = 0
            var unregisterCalls = 0
            func register() throws {
                registerCalls += 1
                if shouldFail { throw NSError(domain: "MockSM", code: -1) }
                isRegistered = true
            }
            func unregister() throws {
                unregisterCalls += 1
                if shouldFail { throw NSError(domain: "MockSM", code: -2) }
                isRegistered = false
            }
        }

        let loginSuite = "dev.lookforexcuses.snowtop.login.\(UUID().uuidString)"
        let loginDefaults = UserDefaults(suiteName: loginSuite)!
        defer { loginDefaults.removePersistentDomain(forName: loginSuite) }

        let mockSM = MockSMBackend()
        let loginSvc = LaunchAtLoginService(defaults: loginDefaults, primaryBackend: mockSM, fallbackBackend: nil)

        // Launching from ~/Downloads must NOT auto-register temporary path
        loginSvc.configureOnLaunchIfNeeded(location: .downloadsOrTemp)
        expect(!loginSvc.isEnabled && !loginSvc.isConfigured && mockSM.registerCalls == 0, "Temporary launch does not register temporary path in SMAppService")

        // First launch from /Applications auto-enables Launch at Login
        loginSvc.configureOnLaunchIfNeeded(location: .applications)
        expect(loginSvc.isEnabled && loginSvc.isConfigured && mockSM.registerCalls == 1, "First launch from /Applications auto-enables Launch at Login")
        expect(loginDefaults.bool(forKey: LaunchAtLoginService.configuredKey) && loginDefaults.bool(forKey: LaunchAtLoginService.enabledKey), "UserDefaults records launchAtLoginConfigured=true & launchAtLoginEnabled=true")

        // User manually disables Launch at Login -> choice respected on next launch
        expect(loginSvc.setEnabled(false), "Manual disable succeeds")
        expect(!loginSvc.isEnabled && loginDefaults.bool(forKey: LaunchAtLoginService.configuredKey) && !loginDefaults.bool(forKey: LaunchAtLoginService.enabledKey), "Manual disable persisted")
        let callsBeforeRestart = mockSM.registerCalls
        loginSvc.configureOnLaunchIfNeeded(location: .applications)
        expect(!loginSvc.isEnabled && mockSM.registerCalls == callsBeforeRestart, "Subsequent launch respects user opt-out and does not re-enable")

        // Injectable Plist fallback backend test (strictly inside sandbox temp dir, never ~/Library/LaunchAgents)
        let plistDir = sandbox.appendingPathComponent("TestLaunchAgents")
        let plistBackend = PlistLaunchAgentBackend(directoryURL: plistDir, label: "dev.lookforexcuses.snowtop.test", executablePath: "/Applications/Snowtop.app/Contents/MacOS/snowtop")
        let failingSM = MockSMBackend()
        failingSM.shouldFail = true
        let fallbackSvc = LaunchAtLoginService(defaults: loginDefaults, primaryBackend: failingSM, fallbackBackend: plistBackend)
        expect(fallbackSvc.setEnabled(true) && fallbackSvc.isEnabled && fm.fileExists(atPath: plistBackend.plistURL.path), "Injectable Plist fallback creates LaunchAgent plist in test directory when primary throws")
        expect(fallbackSvc.setEnabled(false) && !fallbackSvc.isEnabled && !fm.fileExists(atPath: plistBackend.plistURL.path), "Disabling removes fallback plist cleanly")

        // 13. Web & README integrity: zero em-dashes (\u2014) and matching SHA-256 of dist/Snowtop-1.2.2.zip
        let repoRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let textFilesToCheck = [
            "README.md",
            "install.sh",
            "web/index.html",
            "web/app.js",
            "web/styles.css",
            "web/releases.json"
        ]
        for rel in textFilesToCheck {
            let fileURL = repoRoot.appendingPathComponent(rel)
            if fm.fileExists(atPath: fileURL.path) {
                let content = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
                expect(!content.contains("\u{2014}"), "\(rel) contains forbidden em-dash (\\u2014)")
            }
        }

        let distZip = repoRoot.appendingPathComponent("dist/Snowtop-1.4.0.zip")
        let webZip = repoRoot.appendingPathComponent("web/downloads/Snowtop-1.4.0.zip")
        if fm.fileExists(atPath: distZip.path) && fm.fileExists(atPath: webZip.path) {
            func sha256Hex(_ url: URL) -> String {
                let p = Process()
                let out = Pipe()
                p.executableURL = URL(fileURLWithPath: "/usr/bin/shasum")
                p.arguments = ["-a", "256", url.path]
                p.standardOutput = out
                try! p.run()
                p.waitUntilExit()
                let s = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                return s.split(separator: " ").first.map(String.init) ?? ""
            }
            let distHash = sha256Hex(distZip)
            let webHash = sha256Hex(webZip)
            expect(!distHash.isEmpty && distHash == webHash, "dist/Snowtop-1.4.0.zip and web/downloads/Snowtop-1.4.0.zip have identical SHA-256 (\(distHash))")

            let indexHTML = try! String(contentsOf: repoRoot.appendingPathComponent("web/index.html"), encoding: .utf8)
            let releasesJSON = try! String(contentsOf: repoRoot.appendingPathComponent("web/releases.json"), encoding: .utf8)
            let readmeMD = try! String(contentsOf: repoRoot.appendingPathComponent("README.md"), encoding: .utf8)
            expect(indexHTML.contains(distHash), "web/index.html displays exact SHA-256 of Snowtop-1.4.0.zip")
            expect(releasesJSON.contains(distHash), "web/releases.json records exact SHA-256 of Snowtop-1.4.0.zip")
            expect(readmeMD.contains(distHash), "README.md documents exact SHA-256 of Snowtop-1.4.0.zip")
        }

        // 14. v1.3 MascotStyle customization, breeds, bodies, deep-link share codec, eye-tracking, jump arc & snowball physics
        expect(MascotHat.allCases.count == 12, "12 hats available for 4x3 customizer grid")
        expect(CatBreed.allCases.count == 6 && SnowmanBody.allCases.count == 4, "6 cat breeds and 4 snowman body styles available")
        expect(prefs.showPet && prefs.autoCleaner && prefs.liveEvents && prefs.soundEnabled, "v1.3 live pet, autoCleaner, liveEvents and soundEnabled default to true")

        let customStyle = MascotStyle(hat: .santaHat, face: .cool, accessory: .stripedScarf, umbrellaSkin: .berryRose, catBreed: .siamese, snowmanBody: .golden, outfit: .hoodie, petSpecies: .corgi)
        prefs.mascotStyle = customStyle
        prefs.showPet = false
        prefs.autoCleaner = false
        prefs.liveEvents = false
        prefs.soundEnabled = false
        let reloadedV13 = SnowPreferences(defaults: defaults)
        expect(reloadedV13.mascotStyle == customStyle, "MascotStyle with breed & body persisted across reload")
        expect(!reloadedV13.showPet && !reloadedV13.autoCleaner && !reloadedV13.liveEvents && !reloadedV13.soundEnabled, "v1.3 toggles persisted across reload")

        let legacyJSON = "{\"hat\":\"crown\",\"face\":\"happy\",\"accessory\":\"bowtie\",\"umbrellaSkin\":\"mintGlass\"}".data(using: .utf8)!
        let legacyDecoded = try? JSONDecoder().decode(MascotStyle.self, from: legacyJSON)
        expect(legacyDecoded != nil && legacyDecoded?.hat == .crown && legacyDecoded?.catBreed == .black && legacyDecoded?.snowmanBody == .classic, "Legacy MascotStyle JSON decodes cleanly with default catBreed & snowmanBody")

        let shareURL = customStyle.makeShareURL(theme: .autumn, showPet: true)
        expect(shareURL != nil && shareURL!.scheme == "snowtop", "Share URL uses snowtop:// scheme")
        let decodedShare = MascotStyle.decodeShareURL(shareURL!)
        expect(decodedShare != nil && decodedShare?.theme == .autumn && decodedShare?.style == customStyle && decodedShare?.showPet == true, "Share URL round-trips theme, MascotStyle (including breed & body) and pet flag")
        expect(MascotStyle.decodeShareURL(URL(string: "https://example.com/pet")!) == nil, "Non-snowtop URL rejected by share decoder")

        reloadedV13.resetWeather()
        expect(reloadedV13.showPet && reloadedV13.autoCleaner && reloadedV13.liveEvents && reloadedV13.soundEnabled && reloadedV13.mascotStyle == MascotStyle(), "resetWeather restores v1.3 defaults")

        let zeroLook = eyeLookOffset(petPoint: CGPoint(x: 100, y: 100), cursorPoint: CGPoint(x: 100, y: 100), maxOffset: 1.8)
        expect(zeroLook == .zero, "Eye tracking returns zero vector when cursor sits on pet")
        let rightUpLook = eyeLookOffset(petPoint: CGPoint(x: 100, y: 100), cursorPoint: CGPoint(x: 500, y: 400), maxOffset: 1.8, deadZone: 120)
        expect(rightUpLook.dx > 1.0 && rightUpLook.dy > 0.8 && hypot(rightUpLook.dx, rightUpLook.dy) <= 1.81, "Eye tracking clamps magnitude to maxOffset")
        let leftDownLook = eyeLookOffset(petPoint: CGPoint(x: 300, y: 300), cursorPoint: CGPoint(x: 240, y: 300), maxOffset: 2.0, deadZone: 120)
        expect(abs(leftDownLook.dx + 1.0) < 0.01 && abs(leftDownLook.dy) < 0.01, "Eye tracking scales linearly inside deadZone")

        let jStart = petJumpPoint(from: CGPoint(x: 100, y: 200), to: CGPoint(x: 300, y: 200), progress: 0.0, arcHeight: 50)
        let jMid = petJumpPoint(from: CGPoint(x: 100, y: 200), to: CGPoint(x: 300, y: 200), progress: 0.5, arcHeight: 50)
        let jEnd = petJumpPoint(from: CGPoint(x: 100, y: 200), to: CGPoint(x: 300, y: 200), progress: 1.0, arcHeight: 50)
        expect(abs(jStart.x - 100) < 0.01 && abs(jMid.x - 200) < 0.01 && abs(jMid.y - 150) < 0.01 && abs(jEnd.x - 300) < 0.01 && abs(jEnd.y - 200) < 0.01, "Pet jump follows exact parabolic arc peaking at arcHeight above midpoint")

        let targetWin = CGRect(x: 200, y: 160, width: 500, height: 300)
        let hitY = snowballSurfaceImpact(prevY: 145, currY: 155, ballX: 350, windowRect: targetWin, pileAtX: 8, menuBarH: 33, isDock: false)
        expect(hitY != nil && abs(hitY! - 152) < 0.1, "Snowball impacts top of snowdrift at windowTop - pileHeight")
        let missOutside = snowballSurfaceImpact(prevY: 145, currY: 155, ballX: 150, windowRect: targetWin, pileAtX: 8, menuBarH: 33, isDock: false)
        expect(missOutside == nil, "Snowball outside window X range passes without impact")

        // 15. v1.4 Outfit, PetSpecies, Live Weather WMO mapping, CursorSweep, Meeting Auto-Pause & AtmosphereFX
        expect(MascotOutfit.allCases.count == 6 && PetSpecies.allCases.count == 4, "6 mascot outfits and 4 desktop pet species available in v1.4")
        expect(reloadedV13.cursorSweep && reloadedV13.musicDance && reloadedV13.autoPauseMeetings && reloadedV13.atmosphereFX && !reloadedV13.liveWeatherSync, "v1.4 cursorSweep, musicDance, autoPauseMeetings and atmosphereFX default to true while liveWeatherSync is opt-in")

        reloadedV13.cursorSweep = false
        reloadedV13.musicDance = false
        reloadedV13.autoPauseMeetings = false
        reloadedV13.atmosphereFX = false
        reloadedV13.liveWeatherSync = true
        let reloadedV14 = SnowPreferences(defaults: defaults)
        expect(!reloadedV14.cursorSweep && !reloadedV14.musicDance && !reloadedV14.autoPauseMeetings && !reloadedV14.atmosphereFX && reloadedV14.liveWeatherSync, "v1.4 preferences persist across reload")
        reloadedV14.resetWeather()
        expect(reloadedV14.cursorSweep && reloadedV14.musicDance && reloadedV14.autoPauseMeetings && reloadedV14.atmosphereFX && !reloadedV14.liveWeatherSync, "resetWeather restores v1.4 defaults")

        let clearWarm = mapWMOCodeToWeather(wmoCode: 0, windSpeedKmh: 12.0, temperatureC: 27.0)
        expect(clearWarm.theme == .desert && clearWarm.wind > 0.7, "WMO code 0 warm maps to desert sun theme")
        let modRain = mapWMOCodeToWeather(wmoCode: 63, windSpeedKmh: 8.0, temperatureC: 14.0)
        expect(modRain.theme == .rain && modRain.intensity == 280.0, "WMO code 63 (moderate rain) maps to rain theme")
        let snowFall = mapWMOCodeToWeather(wmoCode: 73, windSpeedKmh: 16.0, temperatureC: -2.0)
        expect(snowFall.theme == .snow && snowFall.intensity == 280.0, "WMO code 73 (snowfall) maps to snow theme")
        let mildClouds = mapWMOCodeToWeather(wmoCode: 3, windSpeedKmh: 10.0, temperatureC: 12.0)
        expect(mildClouds.theme == .autumn, "WMO code 3 (overcast mild) maps to autumn wind/leaves theme")

        let fsFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let normalFrame = CGRect(x: 100, y: 100, width: 800, height: 600)
        let meetingScreenSize = CGSize(width: 1440, height: 900)
        expect(shouldAutoPauseForMeetingWindow(ownerName: "zoom.us", windowFrame: fsFrame, screenSize: meetingScreenSize), "Fullscreen Zoom triggers meeting auto-pause")
        expect(shouldAutoPauseForMeetingWindow(ownerName: "Keynote", windowFrame: fsFrame, screenSize: meetingScreenSize), "Fullscreen Keynote triggers presentation auto-pause")
        expect(!shouldAutoPauseForMeetingWindow(ownerName: "zoom.us", windowFrame: normalFrame, screenSize: meetingScreenSize), "Windowed Zoom does not trigger auto-pause")
        expect(!shouldAutoPauseForMeetingWindow(ownerName: "Safari", windowFrame: fsFrame, screenSize: meetingScreenSize), "Fullscreen non-meeting app does not trigger auto-pause")

        let sweepRect = CGRect(x: 100, y: 200, width: 400, height: 300)
        let fastSweep = cursorSweepSpeed(prevPoint: CGPoint(x: 180, y: 198), currPoint: CGPoint(x: 200, y: 198), windowRect: sweepRect, pileAtX: 8.0)
        expect(fastSweep != nil && abs(fastSweep! - 20.0) < 0.01, "Fast cursor swipe across window roof returns positive sweep speed")
        let slowMove = cursorSweepSpeed(prevPoint: CGPoint(x: 180, y: 198), currPoint: CGPoint(x: 182, y: 198), windowRect: sweepRect, pileAtX: 8.0)
        expect(slowMove == nil, "Slow cursor movement does not trigger cursor sweep")
        let noPileSweep = cursorSweepSpeed(prevPoint: CGPoint(x: 180, y: 198), currPoint: CGPoint(x: 220, y: 198), windowRect: sweepRect, pileAtX: 0.4)
        expect(noPileSweep == nil, "Cursor sweep does not trigger when pile is flat")

        print("ALL TESTS PASSED")
    }
}
