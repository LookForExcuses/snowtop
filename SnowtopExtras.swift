import Cocoa
import SwiftUI
import AVFoundation

// MARK: - Subtle Synthesized Micro-Sound Effects (zero external files)

enum SoundEffectKind {
    case meow
    case snowCrunch
    case waterDrop
    case chime
}

enum SoundEffects {
    private static let engine = AVAudioEngine()
    private static let player = AVAudioPlayerNode()
    private static var initialized = false
    private static let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private static var cache: [SoundEffectKind: AVAudioPCMBuffer] = [:]

    static func play(_ kind: SoundEffectKind) {
        guard SnowPreferences.shared.soundEnabled else { return }
        DispatchQueue.main.async {
            if !initialized {
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: format)
                engine.mainMixerNode.outputVolume = 0.22
                initialized = true
            }
            if !engine.isRunning {
                try? engine.start()
            }
            let buf = cache[kind] ?? makeBuffer(for: kind)
            cache[kind] = buf
            if !player.isPlaying { player.play() }
            player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        }
    }

    private static func makeBuffer(for kind: SoundEffectKind) -> AVAudioPCMBuffer {
        let sr = 44100.0
        let duration: Double
        switch kind {
        case .meow: duration = 0.19
        case .snowCrunch: duration = 0.08
        case .waterDrop: duration = 0.10
        case .chime: duration = 0.26
        }
        let count = AVAudioFrameCount(sr * duration)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buf.frameLength = count
        guard let ch = buf.floatChannelData?[0] else { return buf }

        var phase = 0.0
        var phase2 = 0.0
        for i in 0..<Int(count) {
            let t = Double(i) / Double(count)
            let env = sin(.pi * t) * (1.0 - t * 0.35)
            let sample: Double
            switch kind {
            case .meow:
                let freq = 520.0 + sin(.pi * t) * 290.0 - t * 90.0
                phase += 2.0 * .pi * freq / sr
                sample = (sin(phase) * 0.72 + sin(phase * 2.0) * 0.18) * env * 0.28
            case .snowCrunch:
                let noise = Double.random(in: -1.0...1.0)
                phase += 2.0 * .pi * 150.0 / sr
                sample = (noise * 0.45 + sin(phase) * 0.55) * pow(1.0 - t, 1.8) * 0.24
            case .waterDrop:
                let freq = 680.0 + t * 760.0
                phase += 2.0 * .pi * freq / sr
                sample = sin(phase) * pow(1.0 - t, 1.5) * 0.26
            case .chime:
                phase += 2.0 * .pi * 1046.5 / sr
                phase2 += 2.0 * .pi * 1567.98 / sr
                sample = (sin(phase) * 0.6 + sin(phase2) * 0.4) * pow(1.0 - t, 2.0) * 0.22
            }
            ch[i] = Float(sample)
        }
        return buf
    }
}

// MARK: - Music Beat Monitor (Spotify & Apple Music, 0 permissions)

enum MusicBeatMonitor {
    static var isPlaying: Bool = false
    private static var started = false

    static func startIfNeeded() {
        guard !started else { return }
        started = true
        let dnc = DistributedNotificationCenter.default()
        for name in ["com.spotify.client.PlaybackStateChanged", "com.apple.Music.playerInfo"] {
            dnc.addObserver(forName: NSNotification.Name(name), object: nil, queue: .main) { note in
                if let state = note.userInfo?["Player State"] as? String {
                    isPlaying = (state == "Playing")
                }
            }
        }
    }
}

// MARK: - Live Open-Meteo Weather Sync (no API key or CoreLocation prompt)

enum LiveWeatherService {
    private static var isFetching = false

    static func syncNow() {
        guard SnowPreferences.shared.liveWeatherSync, !isFetching else { return }
        isFetching = true
        guard let geoURL = URL(string: "https://ipapi.co/json/") else { isFetching = false; return }
        var geoReq = URLRequest(url: geoURL)
        geoReq.timeoutInterval = 5
        URLSession.shared.dataTask(with: geoReq) { data, _, _ in
            var lat = 55.75, lon = 37.62
            if let d = data,
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               let la = obj["latitude"] as? Double,
               let lo = obj["longitude"] as? Double {
                lat = la; lon = lo
            }
            guard let wxURL = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code,wind_speed_10m") else {
                DispatchQueue.main.async { isFetching = false }
                return
            }
            var wxReq = URLRequest(url: wxURL)
            wxReq.timeoutInterval = 6
            URLSession.shared.dataTask(with: wxReq) { wData, _, _ in
                defer { DispatchQueue.main.async { isFetching = false } }
                guard let wd = wData,
                      let root = try? JSONSerialization.jsonObject(with: wd) as? [String: Any],
                      let cur = root["current"] as? [String: Any] else { return }
                let code = (cur["weather_code"] as? Int) ?? 0
                let temp = (cur["temperature_2m"] as? Double) ?? 5.0
                let windKmh = (cur["wind_speed_10m"] as? Double) ?? 8.0
                let mapped = mapWMOCodeToWeather(wmoCode: code, windSpeedKmh: windKmh, temperatureC: temp)
                DispatchQueue.main.async {
                    guard SnowPreferences.shared.liveWeatherSync else { return }
                    SnowPreferences.shared.theme = mapped.theme
                    SnowPreferences.shared.wind = mapped.wind
                    SnowPreferences.shared.flakeLimit = mapped.intensity
                }
            }.resume()
        }.resume()
    }
}

// MARK: - Shared Mascot Accessory & Face CoreGraphics Renderer

enum MascotStyleRenderer {
    struct CatPalette {
        let fur: NSColor
        let stroke: NSColor
        let pointOrPatch: NSColor?
        let eye: NSColor
        let innerEar: NSColor
        let isTabby: Bool
        let isTuxedo: Bool
        let isCalico: Bool
        let isSiamese: Bool
    }

    static func catPalette(for breed: CatBreed) -> CatPalette {
        switch breed {
        case .black:
            return CatPalette(
                fur: NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.13, alpha: 1),
                stroke: NSColor(calibratedWhite: 0.36, alpha: 0.55),
                pointOrPatch: nil,
                eye: NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.18, alpha: 1),
                innerEar: NSColor(calibratedRed: 0.94, green: 0.56, blue: 0.66, alpha: 0.85),
                isTabby: false, isTuxedo: false, isCalico: false, isSiamese: false
            )
        case .ginger:
            return CatPalette(
                fur: NSColor(calibratedRed: 0.92, green: 0.52, blue: 0.18, alpha: 1),
                stroke: NSColor(calibratedRed: 0.65, green: 0.32, blue: 0.08, alpha: 0.7),
                pointOrPatch: NSColor(calibratedRed: 0.72, green: 0.33, blue: 0.09, alpha: 0.85),
                eye: NSColor(calibratedRed: 0.35, green: 0.84, blue: 0.38, alpha: 1),
                innerEar: NSColor(calibratedRed: 0.98, green: 0.70, blue: 0.74, alpha: 0.9),
                isTabby: true, isTuxedo: false, isCalico: false, isSiamese: false
            )
        case .white:
            return CatPalette(
                fur: NSColor(calibratedRed: 0.97, green: 0.98, blue: 1.0, alpha: 1),
                stroke: NSColor(calibratedRed: 0.74, green: 0.82, blue: 0.92, alpha: 0.85),
                pointOrPatch: nil,
                eye: NSColor(calibratedRed: 0.32, green: 0.72, blue: 0.98, alpha: 1),
                innerEar: NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.76, alpha: 0.9),
                isTabby: false, isTuxedo: false, isCalico: false, isSiamese: false
            )
        case .calico:
            return CatPalette(
                fur: NSColor(calibratedRed: 0.98, green: 0.97, blue: 0.95, alpha: 1),
                stroke: NSColor(calibratedRed: 0.68, green: 0.64, blue: 0.60, alpha: 0.7),
                pointOrPatch: NSColor(calibratedRed: 0.90, green: 0.48, blue: 0.16, alpha: 1),
                eye: NSColor(calibratedRed: 0.94, green: 0.74, blue: 0.16, alpha: 1),
                innerEar: NSColor(calibratedRed: 0.96, green: 0.64, blue: 0.72, alpha: 0.9),
                isTabby: false, isTuxedo: false, isCalico: true, isSiamese: false
            )
        case .siamese:
            return CatPalette(
                fur: NSColor(calibratedRed: 0.93, green: 0.87, blue: 0.76, alpha: 1),
                stroke: NSColor(calibratedRed: 0.62, green: 0.52, blue: 0.42, alpha: 0.7),
                pointOrPatch: NSColor(calibratedRed: 0.28, green: 0.20, blue: 0.16, alpha: 1),
                eye: NSColor(calibratedRed: 0.26, green: 0.68, blue: 0.98, alpha: 1),
                innerEar: NSColor(calibratedRed: 0.60, green: 0.42, blue: 0.42, alpha: 0.85),
                isTabby: false, isTuxedo: false, isCalico: false, isSiamese: true
            )
        case .tuxedo:
            return CatPalette(
                fur: NSColor(calibratedRed: 0.11, green: 0.12, blue: 0.16, alpha: 1),
                stroke: NSColor(calibratedWhite: 0.36, alpha: 0.55),
                pointOrPatch: NSColor.white,
                eye: NSColor(calibratedRed: 0.42, green: 0.88, blue: 0.44, alpha: 1),
                innerEar: NSColor(calibratedRed: 0.94, green: 0.58, blue: 0.68, alpha: 0.85),
                isTabby: false, isTuxedo: true, isCalico: false, isSiamese: false
            )
        }
    }

    static func snowmanBodyColors(for body: SnowmanBody) -> (light: NSColor, mid: NSColor, shadow: NSColor, stroke: NSColor) {
        switch body {
        case .classic:
            return (
                NSColor(calibratedRed: 1.0, green: 1.0, blue: 1.0, alpha: 1),
                NSColor(calibratedRed: 0.91, green: 0.96, blue: 1.0, alpha: 1),
                NSColor(calibratedRed: 0.75, green: 0.86, blue: 0.97, alpha: 1),
                NSColor(calibratedRed: 0.74, green: 0.84, blue: 0.95, alpha: 0.85)
            )
        case .icy:
            return (
                NSColor(calibratedRed: 0.90, green: 0.98, blue: 1.0, alpha: 0.95),
                NSColor(calibratedRed: 0.62, green: 0.90, blue: 1.0, alpha: 0.90),
                NSColor(calibratedRed: 0.32, green: 0.72, blue: 0.94, alpha: 0.90),
                NSColor(calibratedRed: 0.78, green: 0.96, blue: 1.0, alpha: 0.95)
            )
        case .golden:
            return (
                NSColor(calibratedRed: 1.0, green: 0.97, blue: 0.82, alpha: 1),
                NSColor(calibratedRed: 0.98, green: 0.82, blue: 0.36, alpha: 1),
                NSColor(calibratedRed: 0.78, green: 0.54, blue: 0.12, alpha: 1),
                NSColor(calibratedRed: 0.98, green: 0.88, blue: 0.48, alpha: 0.9)
            )
        case .gingerbread:
            return (
                NSColor(calibratedRed: 0.88, green: 0.62, blue: 0.38, alpha: 1),
                NSColor(calibratedRed: 0.72, green: 0.43, blue: 0.22, alpha: 1),
                NSColor(calibratedRed: 0.50, green: 0.28, blue: 0.12, alpha: 1),
                NSColor(calibratedRed: 0.96, green: 0.90, blue: 0.82, alpha: 0.9)
            )
        }
    }

    static func umbrellaColors(for skin: UmbrellaSkin) -> (primary: NSColor, stripe: NSColor) {
        switch skin {
        case .skyGold:
            return (
                NSColor(calibratedRed: 0.16, green: 0.63, blue: 0.95, alpha: 1),
                NSColor(calibratedRed: 0.96, green: 0.76, blue: 0.22, alpha: 0.96)
            )
        case .berryRose:
            return (
                NSColor(calibratedRed: 0.88, green: 0.24, blue: 0.44, alpha: 1),
                NSColor(calibratedRed: 0.99, green: 0.86, blue: 0.90, alpha: 0.96)
            )
        case .mintGlass:
            return (
                NSColor(calibratedRed: 0.14, green: 0.78, blue: 0.64, alpha: 1),
                NSColor(calibratedRed: 0.82, green: 0.98, blue: 0.94, alpha: 0.94)
            )
        case .sunset:
            return (
                NSColor(calibratedRed: 0.95, green: 0.46, blue: 0.16, alpha: 1),
                NSColor(calibratedRed: 0.99, green: 0.84, blue: 0.30, alpha: 0.96)
            )
        }
    }

    static func drawFace(
        _ ctx: CGContext,
        face: MascotFace,
        headCenter: CGPoint,
        pupilOffset: CGVector,
        blink: Bool
    ) {
        let eyeY = headCenter.y + 0.6
        let leftEyeX = headCenter.x - 2.1
        let rightEyeX = headCenter.x + 2.1

        if face == .sleepy || blink {
            ctx.setStrokeColor(NSColor(calibratedWhite: 0.14, alpha: 1).cgColor)
            ctx.setLineWidth(1.2)
            ctx.setLineCap(.round)
            for ex in [leftEyeX, rightEyeX] {
                ctx.move(to: CGPoint(x: ex - 1.3, y: eyeY))
                ctx.addQuadCurve(to: CGPoint(x: ex + 1.3, y: eyeY), control: CGPoint(x: ex, y: eyeY - 1.1))
                ctx.strokePath()
            }
        } else {
            // Subtle white sclera + tracking dark pupil
            ctx.setFillColor(NSColor(calibratedWhite: 0.10, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: leftEyeX - 1.05 + pupilOffset.dx * 0.45, y: eyeY - 1.05 + pupilOffset.dy * 0.45, width: 2.1, height: 2.1))
            ctx.fillEllipse(in: CGRect(x: rightEyeX - 1.05 + pupilOffset.dx * 0.45, y: eyeY - 1.05 + pupilOffset.dy * 0.45, width: 2.1, height: 2.1))
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.85).cgColor)
            ctx.fillEllipse(in: CGRect(x: leftEyeX - 0.3 + pupilOffset.dx * 0.45, y: eyeY + 0.1 + pupilOffset.dy * 0.45, width: 0.75, height: 0.75))
            ctx.fillEllipse(in: CGRect(x: rightEyeX - 0.3 + pupilOffset.dx * 0.45, y: eyeY + 0.1 + pupilOffset.dy * 0.45, width: 0.75, height: 0.75))
        }

        switch face {
        case .classic:
            break
        case .happy:
            ctx.setStrokeColor(NSColor(calibratedWhite: 0.16, alpha: 1).cgColor)
            ctx.setLineWidth(1.05)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: headCenter.x - 2.3, y: headCenter.y - 2.2))
            ctx.addQuadCurve(to: CGPoint(x: headCenter.x + 2.3, y: headCenter.y - 2.2), control: CGPoint(x: headCenter.x, y: headCenter.y - 4.0))
            ctx.strokePath()
        case .blush:
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.44, blue: 0.52, alpha: 0.65).cgColor)
            ctx.fillEllipse(in: CGRect(x: headCenter.x - 4.4, y: headCenter.y - 2.0, width: 2.4, height: 1.5))
            ctx.fillEllipse(in: CGRect(x: headCenter.x + 2.0, y: headCenter.y - 2.0, width: 2.4, height: 1.5))
        case .cool:
            ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.14, alpha: 0.95).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: leftEyeX - 2.1, y: eyeY - 1.4, width: 3.7, height: 2.7), cornerWidth: 0.9, cornerHeight: 0.9, transform: nil))
            ctx.addPath(CGPath(roundedRect: CGRect(x: rightEyeX - 1.6, y: eyeY - 1.4, width: 3.7, height: 2.7), cornerWidth: 0.9, cornerHeight: 0.9, transform: nil))
            ctx.fillPath()
            ctx.setStrokeColor(NSColor(calibratedRed: 0.78, green: 0.84, blue: 0.92, alpha: 0.95).cgColor)
            ctx.setLineWidth(0.75)
            ctx.move(to: CGPoint(x: leftEyeX + 1.5, y: eyeY + 0.6))
            ctx.addLine(to: CGPoint(x: rightEyeX - 1.5, y: eyeY + 0.6))
            ctx.strokePath()
        case .sleepy:
            ctx.setFillColor(NSColor(calibratedRed: 0.65, green: 0.82, blue: 0.98, alpha: 0.42).cgColor)
            ctx.fillEllipse(in: CGRect(x: headCenter.x - 3.8, y: headCenter.y - 2.2, width: 2.0, height: 1.3))
            ctx.fillEllipse(in: CGRect(x: headCenter.x + 1.8, y: headCenter.y - 2.2, width: 2.0, height: 1.3))
        case .mustache:
            ctx.setStrokeColor(NSColor(calibratedRed: 0.28, green: 0.18, blue: 0.11, alpha: 1).cgColor)
            ctx.setLineWidth(1.5)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: headCenter.x, y: headCenter.y - 1.8))
            ctx.addQuadCurve(to: CGPoint(x: headCenter.x - 4.0, y: headCenter.y - 1.7), control: CGPoint(x: headCenter.x - 2.2, y: headCenter.y - 3.0))
            ctx.move(to: CGPoint(x: headCenter.x, y: headCenter.y - 1.8))
            ctx.addQuadCurve(to: CGPoint(x: headCenter.x + 4.0, y: headCenter.y - 1.7), control: CGPoint(x: headCenter.x + 2.2, y: headCenter.y - 3.0))
            ctx.strokePath()
        }
    }

    static func drawAccessory(_ ctx: CGContext, accessory: MascotAccessory, neckCenter: CGPoint) {
        switch accessory {
        case .redScarf, .blueScarf, .stripedScarf:
            let baseColor: NSColor
            switch accessory {
            case .redScarf: baseColor = NSColor(calibratedRed: 0.84, green: 0.22, blue: 0.24, alpha: 1)
            case .blueScarf: baseColor = NSColor(calibratedRed: 0.18, green: 0.52, blue: 0.92, alpha: 1)
            default: baseColor = NSColor(calibratedRed: 0.85, green: 0.24, blue: 0.26, alpha: 1)
            }
            ctx.setFillColor(baseColor.cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: neckCenter.x - 6.0, y: neckCenter.y - 1.4, width: 12.0, height: 3.2), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
            ctx.fillPath()
            let tail = CGMutablePath()
            tail.move(to: CGPoint(x: neckCenter.x + 2.0, y: neckCenter.y - 0.6))
            tail.addLine(to: CGPoint(x: neckCenter.x + 5.4, y: neckCenter.y - 7.2))
            tail.addLine(to: CGPoint(x: neckCenter.x + 2.6, y: neckCenter.y - 7.7))
            tail.addLine(to: CGPoint(x: neckCenter.x + 0.5, y: neckCenter.y - 1.0))
            tail.closeSubpath()
            ctx.addPath(tail)
            ctx.fillPath()
            if accessory == .stripedScarf {
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.92).cgColor)
                ctx.fill(CGRect(x: neckCenter.x - 3.6, y: neckCenter.y - 1.4, width: 2.0, height: 3.2))
                ctx.fill(CGRect(x: neckCenter.x + 0.6, y: neckCenter.y - 1.4, width: 2.0, height: 3.2))
                ctx.fill(CGRect(x: neckCenter.x + 2.2, y: neckCenter.y - 5.2, width: 2.4, height: 1.5))
            }
        case .bowtie:
            ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.18, blue: 0.34, alpha: 1).cgColor)
            let p = CGMutablePath()
            p.move(to: neckCenter)
            p.addLine(to: CGPoint(x: neckCenter.x - 4.5, y: neckCenter.y + 2.2))
            p.addLine(to: CGPoint(x: neckCenter.x - 4.5, y: neckCenter.y - 2.2))
            p.closeSubpath()
            p.move(to: neckCenter)
            p.addLine(to: CGPoint(x: neckCenter.x + 4.5, y: neckCenter.y + 2.2))
            p.addLine(to: CGPoint(x: neckCenter.x + 4.5, y: neckCenter.y - 2.2))
            p.closeSubpath()
            ctx.addPath(p)
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.80, blue: 0.28, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: neckCenter.x - 1.2, y: neckCenter.y - 1.2, width: 2.4, height: 2.4))
        case .goldChain:
            ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.78, blue: 0.20, alpha: 1).cgColor)
            ctx.setLineWidth(1.6)
            ctx.move(to: CGPoint(x: neckCenter.x - 5.2, y: neckCenter.y + 0.5))
            ctx.addQuadCurve(to: CGPoint(x: neckCenter.x + 5.2, y: neckCenter.y + 0.5), control: CGPoint(x: neckCenter.x, y: neckCenter.y - 4.0))
            ctx.strokePath()
            ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.86, blue: 0.35, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: neckCenter.x - 1.6, y: neckCenter.y - 3.6, width: 3.2, height: 3.2))
        case .flower:
            let fx = neckCenter.x - 3.5, fy = neckCenter.y - 1.5
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.38, blue: 0.58, alpha: 1).cgColor)
            for a in stride(from: 0.0, to: 6.28, by: 1.25) {
                ctx.fillEllipse(in: CGRect(x: fx + cos(a) * 1.6 - 1.2, y: fy + sin(a) * 1.6 - 1.2, width: 2.4, height: 2.4))
            }
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.24, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: fx - 1.1, y: fy - 1.1, width: 2.2, height: 2.2))
        }
    }

    static func drawOutfit(_ ctx: CGContext, outfit: MascotOutfit, torsoCenter: CGPoint, width: CGFloat = 14.0) {
        guard outfit != .none else { return }
        ctx.saveGState()
        ctx.translateBy(x: torsoCenter.x, y: torsoCenter.y)
        let hw = width * 0.5
        let rect = CGRect(x: -hw, y: -5.8, width: width, height: 10.6)

        switch outfit {
        case .none:
            break
        case .cozySweater:
            ctx.setFillColor(NSColor(calibratedRed: 0.16, green: 0.48, blue: 0.36, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 4.0, cornerHeight: 4.0, transform: nil))
            ctx.fillPath()
            ctx.setStrokeColor(NSColor(calibratedRed: 0.96, green: 0.82, blue: 0.36, alpha: 0.95).cgColor)
            ctx.setLineWidth(1.3)
            ctx.move(to: CGPoint(x: -hw + 1, y: -0.5))
            ctx.addLine(to: CGPoint(x: -hw * 0.35, y: 1.5))
            ctx.addLine(to: CGPoint(x: 0, y: -0.5))
            ctx.addLine(to: CGPoint(x: hw * 0.35, y: 1.5))
            ctx.addLine(to: CGPoint(x: hw - 1, y: -0.5))
            ctx.strokePath()
        case .santaCoat:
            ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.16, blue: 0.18, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 4.0, cornerHeight: 4.0, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(CGRect(x: -1.4, y: -5.6, width: 2.8, height: 10.2))
            ctx.setFillColor(NSColor(calibratedWhite: 0.14, alpha: 1).cgColor)
            ctx.fill(CGRect(x: -hw, y: -2.0, width: width, height: 2.0))
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.22, alpha: 1).cgColor)
            ctx.fill(CGRect(x: -1.6, y: -2.2, width: 3.2, height: 2.4))
        case .hoodie:
            ctx.setFillColor(NSColor(calibratedRed: 0.24, green: 0.38, blue: 0.72, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 4.2, cornerHeight: 4.2, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.18, green: 0.28, blue: 0.56, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -hw * 0.55, y: -4.8, width: hw * 1.1, height: 4.2), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
            ctx.fillPath()
            ctx.setStrokeColor(NSColor.white.cgColor)
            ctx.setLineWidth(0.9)
            ctx.move(to: CGPoint(x: -1.6, y: 4.2)); ctx.addLine(to: CGPoint(x: -1.6, y: 0.6)); ctx.strokePath()
            ctx.move(to: CGPoint(x: 1.6, y: 4.2)); ctx.addLine(to: CGPoint(x: 1.6, y: 0.6)); ctx.strokePath()
        case .tuxedoVest:
            ctx.setFillColor(NSColor(calibratedRed: 0.12, green: 0.14, blue: 0.20, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 3.8, cornerHeight: 3.8, transform: nil))
            ctx.fillPath()
            let v = CGMutablePath()
            v.move(to: CGPoint(x: -3.2, y: 4.8)); v.addLine(to: CGPoint(x: 3.2, y: 4.8)); v.addLine(to: CGPoint(x: 0, y: -1.2)); v.closeSubpath()
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.addPath(v); ctx.fillPath()
        case .puffer:
            ctx.setFillColor(NSColor(calibratedRed: 0.12, green: 0.62, blue: 0.86, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 4.5, cornerHeight: 4.5, transform: nil))
            ctx.fillPath()
            ctx.setStrokeColor(NSColor(calibratedRed: 0.08, green: 0.42, blue: 0.66, alpha: 0.7).cgColor)
            ctx.setLineWidth(0.9)
            for ry in [-2.6 as CGFloat, 0.2 as CGFloat, 2.8 as CGFloat] {
                ctx.move(to: CGPoint(x: -hw + 1, y: ry)); ctx.addLine(to: CGPoint(x: hw - 1, y: ry)); ctx.strokePath()
            }
        }
        ctx.restoreGState()
    }

    static func drawHat(_ ctx: CGContext, hat: MascotHat, crownCenter: CGPoint, scale: CGFloat = 1.0) {
        guard hat != .none else { return }
        ctx.saveGState()
        ctx.translateBy(x: crownCenter.x, y: crownCenter.y)
        ctx.scaleBy(x: scale, y: scale)

        switch hat {
        case .none:
            break
        case .topHat:
            ctx.setFillColor(NSColor(calibratedRed: 0.11, green: 0.17, blue: 0.26, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -6.6, y: -0.6, width: 13.2, height: 2.2), cornerWidth: 1.1, cornerHeight: 1.1, transform: nil))
            ctx.fillPath()
            ctx.addPath(CGPath(roundedRect: CGRect(x: -4.4, y: 1.0, width: 8.8, height: 6.4), cornerWidth: 1.4, cornerHeight: 1.4, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.28, green: 0.58, blue: 0.92, alpha: 1).cgColor)
            ctx.fill(CGRect(x: -4.4, y: 1.4, width: 8.8, height: 1.6))

        case .santaHat:
            let cone = CGMutablePath()
            cone.move(to: CGPoint(x: -5.6, y: 0.2))
            cone.addQuadCurve(to: CGPoint(x: 6.4, y: 5.8), control: CGPoint(x: -0.5, y: 9.2))
            cone.addQuadCurve(to: CGPoint(x: 5.6, y: 0.2), control: CGPoint(x: 4.5, y: 3.0))
            cone.closeSubpath()
            ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.17, blue: 0.20, alpha: 1).cgColor)
            ctx.addPath(cone)
            ctx.fillPath()
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -6.2, y: -1.0, width: 12.4, height: 2.6), cornerWidth: 1.3, cornerHeight: 1.3, transform: nil))
            ctx.fillPath()
            ctx.fillEllipse(in: CGRect(x: 4.9, y: 4.2, width: 3.2, height: 3.2))

        case .bobbleHat:
            let dome = CGMutablePath()
            dome.move(to: CGPoint(x: -5.5, y: 0))
            dome.addQuadCurve(to: CGPoint(x: 0, y: 6.8), control: CGPoint(x: -5.0, y: 6.5))
            dome.addQuadCurve(to: CGPoint(x: 5.5, y: 0), control: CGPoint(x: 5.0, y: 6.5))
            dome.closeSubpath()
            ctx.setFillColor(NSColor(calibratedRed: 0.20, green: 0.56, blue: 0.94, alpha: 1).cgColor)
            ctx.addPath(dome)
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.96, blue: 1.0, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -6.0, y: -0.9, width: 12.0, height: 2.3), cornerWidth: 1.1, cornerHeight: 1.1, transform: nil))
            ctx.fillPath()
            ctx.fillEllipse(in: CGRect(x: -1.8, y: 6.0, width: 3.6, height: 3.6))

        case .crown:
            let cr = CGMutablePath()
            cr.move(to: CGPoint(x: -5.2, y: -0.2))
            cr.addLine(to: CGPoint(x: -5.6, y: 5.4))
            cr.addLine(to: CGPoint(x: -2.4, y: 2.5))
            cr.addLine(to: CGPoint(x: 0, y: 6.6))
            cr.addLine(to: CGPoint(x: 2.4, y: 2.5))
            cr.addLine(to: CGPoint(x: 5.6, y: 5.4))
            cr.addLine(to: CGPoint(x: 5.2, y: -0.2))
            cr.closeSubpath()
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.76, blue: 0.16, alpha: 1).cgColor)
            ctx.addPath(cr)
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.20, blue: 0.34, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -0.9, y: 0.8, width: 1.8, height: 1.8))

        case .ushanka:
            ctx.setFillColor(NSColor(calibratedRed: 0.36, green: 0.28, blue: 0.22, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -5.8, y: -0.2, width: 11.6, height: 6.2), cornerWidth: 2.8, cornerHeight: 2.8, transform: nil))
            ctx.fillPath()
            ctx.addPath(CGPath(roundedRect: CGRect(x: -6.8, y: -5.2, width: 2.5, height: 6.2), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil))
            ctx.addPath(CGPath(roundedRect: CGRect(x: 4.3, y: -5.2, width: 2.5, height: 6.2), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.72, green: 0.65, blue: 0.58, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -4.8, y: -0.3, width: 9.6, height: 3.0), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil))
            ctx.fillPath()

        case .elfHat:
            let cone = CGMutablePath()
            cone.move(to: CGPoint(x: -5.5, y: 0.2))
            cone.addLine(to: CGPoint(x: -1.2, y: 8.0))
            cone.addLine(to: CGPoint(x: 5.5, y: 0.2))
            cone.closeSubpath()
            ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.66, blue: 0.34, alpha: 1).cgColor)
            ctx.addPath(cone)
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.20, blue: 0.22, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -6.0, y: -0.8, width: 12.0, height: 2.1), cornerWidth: 1.0, cornerHeight: 1.0, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.82, blue: 0.22, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -2.4, y: 7.2, width: 2.6, height: 2.6))

        case .antlers:
            ctx.setStrokeColor(NSColor(calibratedRed: 0.48, green: 0.30, blue: 0.15, alpha: 1).cgColor)
            ctx.setLineWidth(1.6)
            ctx.setLineCap(.round)
            for s in [-1.0 as CGFloat, 1.0 as CGFloat] {
                ctx.move(to: CGPoint(x: 2.8 * s, y: -0.5))
                ctx.addLine(to: CGPoint(x: 6.2 * s, y: 6.6))
                ctx.move(to: CGPoint(x: 4.5 * s, y: 3.2))
                ctx.addLine(to: CGPoint(x: 2.6 * s, y: 6.2))
                ctx.move(to: CGPoint(x: 5.2 * s, y: 4.5))
                ctx.addLine(to: CGPoint(x: 7.8 * s, y: 5.2))
                ctx.strokePath()
            }

        case .headphones:
            ctx.setStrokeColor(NSColor(calibratedRed: 0.18, green: 0.22, blue: 0.28, alpha: 1).cgColor)
            ctx.setLineWidth(1.9)
            ctx.addArc(center: CGPoint(x: 0, y: -3.2), radius: 6.4, startAngle: 0.1, endAngle: .pi - 0.1, clockwise: false)
            ctx.strokePath()
            ctx.setFillColor(NSColor(calibratedRed: 0.22, green: 0.66, blue: 0.98, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -7.5, y: -5.8, width: 2.8, height: 4.4), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil))
            ctx.addPath(CGPath(roundedRect: CGRect(x: 4.7, y: -5.8, width: 2.8, height: 4.4), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil))
            ctx.fillPath()

        case .cap:
            ctx.setFillColor(NSColor(calibratedRed: 0.18, green: 0.48, blue: 0.92, alpha: 1).cgColor)
            let dome = CGMutablePath()
            dome.move(to: CGPoint(x: -5.2, y: 0))
            dome.addQuadCurve(to: CGPoint(x: 0, y: 5.6), control: CGPoint(x: -4.8, y: 5.6))
            dome.addQuadCurve(to: CGPoint(x: 5.2, y: 0), control: CGPoint(x: 4.8, y: 5.6))
            dome.closeSubpath()
            ctx.addPath(dome)
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.12, green: 0.36, blue: 0.76, alpha: 1).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -1.5, y: -0.7, width: 9.2, height: 1.9), cornerWidth: 0.9, cornerHeight: 0.9, transform: nil))
            ctx.fillPath()

        case .viking:
            ctx.setFillColor(NSColor(calibratedRed: 0.56, green: 0.62, blue: 0.70, alpha: 1).cgColor)
            let dome = CGMutablePath()
            dome.move(to: CGPoint(x: -5.5, y: -0.2))
            dome.addQuadCurve(to: CGPoint(x: 0, y: 5.8), control: CGPoint(x: -5.0, y: 5.8))
            dome.addQuadCurve(to: CGPoint(x: 5.5, y: -0.2), control: CGPoint(x: 5.0, y: 5.8))
            dome.closeSubpath()
            ctx.addPath(dome)
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.93, blue: 0.84, alpha: 1).cgColor)
            for s in [-1.0 as CGFloat, 1.0 as CGFloat] {
                let horn = CGMutablePath()
                horn.move(to: CGPoint(x: 4.8 * s, y: 1.5))
                horn.addQuadCurve(to: CGPoint(x: 8.6 * s, y: 6.4), control: CGPoint(x: 8.4 * s, y: 2.4))
                horn.addQuadCurve(to: CGPoint(x: 4.6 * s, y: 3.3), control: CGPoint(x: 7.0 * s, y: 3.8))
                horn.closeSubpath()
                ctx.addPath(horn)
                ctx.fillPath()
            }

        case .pirateHat:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -7.5, y: 0.2))
            p.addQuadCurve(to: CGPoint(x: 0, y: 6.5), control: CGPoint(x: -4.5, y: 5.8))
            p.addQuadCurve(to: CGPoint(x: 7.5, y: 0.2), control: CGPoint(x: 4.5, y: 5.8))
            p.addQuadCurve(to: CGPoint(x: -7.5, y: 0.2), control: CGPoint(x: 0, y: -1.4))
            p.closeSubpath()
            ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.14, blue: 0.18, alpha: 1).cgColor)
            ctx.addPath(p)
            ctx.fillPath()
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: -1.4, y: 1.4, width: 2.8, height: 2.6))
        }
        ctx.restoreGState()
    }
}

// MARK: - Live Desktop Pet Companion (Black Kitten across all 4 seasons)

enum PetBehavior {
    case sitting
    case walking
    case typing
    case playing
    case hunting
    case sleeping
    case jumping
}

let petAnchor = CGPoint(x: 45, y: 14)

final class DesktopPetView: NSView {
    var onGrab: (() -> Void)?
    var onRelease: (() -> Void)?
    var onPetTap: (() -> Void)?
    var onOpenCustomizer: (() -> Void)?

    var dragOffset = CGPoint.zero
    var downScreenPoint = CGPoint.zero
    var behavior: PetBehavior = .sitting
    var facingRight = true
    var animTick: CGFloat = 0
    var bounceOffset: CGFloat = 0
    var heartAlpha: CGFloat = 0
    var heartLift: CGFloat = 0
    var pupilOffset: CGVector = .zero
    var ballPhase: CGFloat = 0

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let dx = local.x - petAnchor.x
        let dy = local.y - (petAnchor.y + 15)
        return (dx * dx + dy * dy <= 26 * 26) ? self : nil
    }

    override func draw(_ dirty: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let theme = SnowPreferences.shared.theme
        let style = SnowPreferences.shared.mascotStyle

        let dancing = SnowPreferences.shared.musicDance && MusicBeatMonitor.isPlaying
        let danceBob: CGFloat = dancing ? abs(sin(animTick * 0.26)) * 2.4 : 0
        let danceTilt: CGFloat = dancing ? sin(animTick * 0.13) * 0.07 : 0

        ctx.saveGState()
        ctx.translateBy(x: petAnchor.x, y: petAnchor.y + bounceOffset + danceBob)
        if dancing {
            ctx.rotate(by: danceTilt)
            let notePhase = (animTick * 0.035).truncatingRemainder(dividingBy: 1.0)
            let noteAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10.5, weight: .bold),
                .foregroundColor: NSColor(calibratedRed: 0.35, green: 0.88, blue: 1.0, alpha: (1.0 - notePhase) * 0.9)
            ]
            NSString(string: "♪").draw(at: NSPoint(x: -10 + sin(notePhase * 6) * 3, y: 30 + notePhase * 16), withAttributes: noteAttrs)
        }

        // Floating heart on pet click
        if heartAlpha > 0.02 {
            ctx.saveGState()
            ctx.translateBy(x: 0, y: 34 + heartLift)
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.28, blue: 0.48, alpha: heartAlpha).cgColor)
            let h = CGMutablePath()
            h.move(to: CGPoint(x: 0, y: -3.5))
            h.addCurve(to: CGPoint(x: -5, y: 2.0), control1: CGPoint(x: -4, y: -0.5), control2: CGPoint(x: -5.5, y: 1.0))
            h.addArc(center: CGPoint(x: -2.5, y: 2.2), radius: 2.5, startAngle: .pi, endAngle: 0, clockwise: true)
            h.addArc(center: CGPoint(x: 2.5, y: 2.2), radius: 2.5, startAngle: .pi, endAngle: 0, clockwise: true)
            h.addCurve(to: CGPoint(x: 0, y: -3.5), control1: CGPoint(x: 5.5, y: 1.0), control2: CGPoint(x: 4, y: -0.5))
            h.closeSubpath()
            ctx.addPath(h)
            ctx.fillPath()
            ctx.restoreGState()
        }

        // Sleeping Zzz particles
        if behavior == .sleeping {
            let phase = (animTick * 0.04).truncatingRemainder(dividingBy: 1.0)
            let zColor = NSColor(calibratedRed: 0.78, green: 0.90, blue: 1.0, alpha: (1.0 - phase) * 0.85)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 9.5, weight: .bold),
                .foregroundColor: zColor
            ]
            NSString(string: "z").draw(at: NSPoint(x: 8 + phase * 5, y: 22 + phase * 14), withAttributes: attrs)
            drawSleepingCat(ctx, theme: theme, style: style)
            ctx.restoreGState()
            return
        }

        // Snowball/leaf/sand toy when playing
        if behavior == .playing {
            let dir: CGFloat = facingRight ? 1 : -1
            let ballX = dir * (16 + sin(ballPhase) * 2.5)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -1), blur: 2, color: NSColor(white: 0, alpha: 0.25).cgColor)
            switch theme {
            case .snow: ctx.setFillColor(NSColor.white.cgColor)
            case .rain: ctx.setFillColor(NSColor(calibratedRed: 0.45, green: 0.85, blue: 1.0, alpha: 0.92).cgColor)
            case .autumn: ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.45, blue: 0.14, alpha: 1).cgColor)
            case .desert: ctx.setFillColor(NSColor(calibratedRed: 0.93, green: 0.76, blue: 0.42, alpha: 1).cgColor)
            }
            ctx.fillEllipse(in: CGRect(x: ballX - 4.5, y: -1, width: 9, height: 9))
            ctx.restoreGState()
        }

        // Tiny glowing keyboard when typing
        if behavior == .typing {
            ctx.saveGState()
            ctx.setFillColor(NSColor(calibratedWhite: 0.18, alpha: 0.95).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -11, y: -1.5, width: 22, height: 4.5), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.48, green: 0.85, blue: 1.0, alpha: 0.85).cgColor)
            for kx in stride(from: -8.5, through: 7.5, by: 3.2) {
                ctx.fill(CGRect(x: kx, y: 0.4, width: 2.0, height: 1.4))
            }
            ctx.restoreGState()
        }

        let dir: CGFloat = facingRight ? 1 : -1
        ctx.scaleBy(x: dir, y: 1.0)
        switch style.petSpecies {
        case .cat:
            drawActiveCat(ctx, theme: theme, style: style, dir: dir)
        case .corgi:
            drawActiveCorgi(ctx, theme: theme, style: style, dir: dir)
        case .penguin:
            drawActivePenguin(ctx, theme: theme, style: style, dir: dir)
        case .fox:
            drawActiveFox(ctx, theme: theme, style: style, dir: dir)
        }
        ctx.restoreGState()
    }

    private func drawActiveCorgi(_ ctx: CGContext, theme: WeatherTheme, style: MascotStyle, dir: CGFloat) {
        let walkSwing: CGFloat = (behavior == .walking || behavior == .hunting) ? sin(animTick * 0.35) * 2.2 : 0
        let bob: CGFloat = (behavior == .walking || behavior == .hunting) ? abs(sin(animTick * 0.35)) * 1.4 : 0
        let fur = NSColor(calibratedRed: 0.90, green: 0.56, blue: 0.22, alpha: 1).cgColor

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3, color: NSColor(white: 0, alpha: 0.35).cgColor)
        // Stubby wagging tail
        ctx.setFillColor(fur)
        ctx.fillEllipse(in: CGRect(x: -11.5, y: 6 + sin(animTick * 0.25) * 2.0, width: 4.5, height: 4.0))
        // Corgi body & fluffy white chest
        ctx.fillEllipse(in: CGRect(x: -9.5, y: 1.5 + bob, width: 19, height: 14.5))
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: 1.0, y: 2.0 + bob, width: 8.0, height: 11.0))
        // White corgi paws
        ctx.fillEllipse(in: CGRect(x: -7.0 - walkSwing, y: -0.8, width: 4.4, height: 3.2))
        ctx.fillEllipse(in: CGRect(x: 2.5 + walkSwing, y: -0.8, width: 4.4, height: 3.2))
        // Head + big upright ears
        let headY = 13.5 + bob
        ctx.setFillColor(fur)
        ctx.fillEllipse(in: CGRect(x: -7.5, y: headY, width: 15, height: 13.0))
        for s in [-1.0 as CGFloat, 1.0 as CGFloat] {
            let ear = CGMutablePath()
            ear.move(to: CGPoint(x: 2.0 * s, y: headY + 10.5))
            ear.addLine(to: CGPoint(x: 6.2 * s, y: headY + 18.5))
            ear.addLine(to: CGPoint(x: 7.4 * s, y: headY + 8.5))
            ear.closeSubpath()
            ctx.setFillColor(fur); ctx.addPath(ear); ctx.fillPath()
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.72, blue: 0.76, alpha: 0.88).cgColor)
            ctx.fillEllipse(in: CGRect(x: 4.2 * s - 1.2, y: headY + 11.2, width: 2.4, height: 3.4))
        }
        // White muzzle blaze
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -3.6, y: headY + 1.0, width: 7.4, height: 5.8))
        ctx.restoreGState()

        MascotStyleRenderer.drawOutfit(ctx, outfit: style.outfit, torsoCenter: CGPoint(x: 0, y: 8.5 + bob), width: 16.0)

        let eyeY = headY + 6.8
        let localDX = pupilOffset.dx * dir
        let localDY = pupilOffset.dy
        for ex in [-2.8 as CGFloat, 2.8 as CGFloat] {
            ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.10, blue: 0.08, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 1.6 + localDX * 0.4, y: eyeY - 1.6 + localDY * 0.4, width: 3.2, height: 3.2))
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 0.5 + localDX * 0.4, y: eyeY + 0.2 + localDY * 0.4, width: 1.1, height: 1.1))
        }
        ctx.setFillColor(NSColor(calibratedWhite: 0.10, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -1.4, y: headY + 3.2, width: 2.8, height: 2.0))
        MascotStyleRenderer.drawHat(ctx, hat: (theme == .snow && style.hat == .topHat) ? .santaHat : style.hat, crownCenter: CGPoint(x: 0, y: headY + 12.6), scale: 0.94)
    }

    private func drawActivePenguin(_ ctx: CGContext, theme: WeatherTheme, style: MascotStyle, dir: CGFloat) {
        let bob: CGFloat = (behavior == .walking || behavior == .hunting) ? abs(sin(animTick * 0.35)) * 1.6 : 0
        let flap = sin(animTick * 0.25) * 0.22
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3, color: NSColor(white: 0, alpha: 0.35).cgColor)
        // Orange webbed feet
        ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.56, blue: 0.12, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -6.5, y: -1.0, width: 5.0, height: 2.8))
        ctx.fillEllipse(in: CGRect(x: 1.5, y: -1.0, width: 5.0, height: 2.8))
        // Slate-black body + white belly
        ctx.setFillColor(NSColor(calibratedRed: 0.15, green: 0.20, blue: 0.28, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9.5, y: 1.0 + bob, width: 19, height: 23.5))
        ctx.setFillColor(NSColor(calibratedRed: 0.97, green: 0.98, blue: 1.0, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -6.2, y: 2.2 + bob, width: 12.4, height: 15.5))
        // Flippers
        ctx.setFillColor(NSColor(calibratedRed: 0.15, green: 0.20, blue: 0.28, alpha: 1).cgColor)
        ctx.saveGState(); ctx.translateBy(x: -8.5, y: 13 + bob); ctx.rotate(by: 0.4 + flap)
        ctx.fillEllipse(in: CGRect(x: -2.0, y: -7.5, width: 4.0, height: 9.0)); ctx.restoreGState()
        ctx.saveGState(); ctx.translateBy(x: 8.5, y: 13 + bob); ctx.rotate(by: -0.4 - flap)
        ctx.fillEllipse(in: CGRect(x: -2.0, y: -7.5, width: 4.0, height: 9.0)); ctx.restoreGState()
        ctx.restoreGState()

        MascotStyleRenderer.drawOutfit(ctx, outfit: style.outfit, torsoCenter: CGPoint(x: 0, y: 8.8 + bob), width: 16.0)
        // Eyes + orange beak
        let eyeY = 19.2 + bob
        let localDX = pupilOffset.dx * dir
        let localDY = pupilOffset.dy
        for ex in [-2.8 as CGFloat, 2.8 as CGFloat] {
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 2.0, y: eyeY - 2.0, width: 4.0, height: 4.0))
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 1.0 + localDX * 0.45, y: eyeY - 1.0 + localDY * 0.45, width: 2.0, height: 2.0))
        }
        ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.58, blue: 0.12, alpha: 1).cgColor)
        let beak = CGMutablePath()
        beak.move(to: CGPoint(x: -2.4, y: 17.5 + bob)); beak.addLine(to: CGPoint(x: 2.4, y: 17.5 + bob)); beak.addLine(to: CGPoint(x: 0, y: 14.5 + bob)); beak.closeSubpath()
        ctx.addPath(beak); ctx.fillPath()
        MascotStyleRenderer.drawHat(ctx, hat: (theme == .snow && style.hat == .topHat) ? .bobbleHat : style.hat, crownCenter: CGPoint(x: 0, y: 24.2 + bob), scale: 0.94)
    }

    private func drawActiveFox(_ ctx: CGContext, theme: WeatherTheme, style: MascotStyle, dir: CGFloat) {
        let walkSwing: CGFloat = (behavior == .walking || behavior == .hunting) ? sin(animTick * 0.35) * 2.2 : 0
        let bob: CGFloat = (behavior == .walking || behavior == .hunting) ? abs(sin(animTick * 0.35)) * 1.4 : 0
        let rust = NSColor(calibratedRed: 0.88, green: 0.38, blue: 0.14, alpha: 1).cgColor

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3, color: NSColor(white: 0, alpha: 0.35).cgColor)
        // Fluffy white-tipped tail
        let wag = sin(animTick * 0.15) * 3.5
        ctx.setStrokeColor(rust); ctx.setLineWidth(4.5); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -7.5, y: 4.5 + bob))
        ctx.addQuadCurve(to: CGPoint(x: -16.0, y: 13.5 + wag + bob), control: CGPoint(x: -15, y: 5.5 + bob))
        ctx.strokePath()
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -18.2, y: 11.4 + wag + bob, width: 4.8, height: 4.5))
        // Body & white chest
        ctx.setFillColor(rust)
        ctx.fillEllipse(in: CGRect(x: -8.5, y: 1.5 + bob, width: 17, height: 15.0))
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -3.2, y: 2.5 + bob, width: 6.4, height: 10.0))
        // Dark socks
        ctx.setFillColor(NSColor(calibratedWhite: 0.14, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -6.5 - walkSwing, y: -0.8, width: 4.2, height: 3.2))
        ctx.fillEllipse(in: CGRect(x: 2.0 + walkSwing, y: -0.8, width: 4.2, height: 3.2))
        // Head + pointed ears
        let headY = 13.8 + bob
        ctx.setFillColor(rust)
        ctx.fillEllipse(in: CGRect(x: -7.5, y: headY, width: 15, height: 13.0))
        for s in [-1.0 as CGFloat, 1.0 as CGFloat] {
            let ear = CGMutablePath()
            ear.move(to: CGPoint(x: 2.2 * s, y: headY + 11.0))
            ear.addLine(to: CGPoint(x: 5.8 * s, y: headY + 18.2))
            ear.addLine(to: CGPoint(x: 7.0 * s, y: headY + 9.2))
            ear.closeSubpath()
            ctx.setFillColor(NSColor(calibratedWhite: 0.14, alpha: 1).cgColor)
            ctx.addPath(ear); ctx.fillPath()
        }
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -5.8, y: headY + 1.0, width: 11.6, height: 5.2))
        ctx.restoreGState()

        MascotStyleRenderer.drawOutfit(ctx, outfit: style.outfit, torsoCenter: CGPoint(x: 0, y: 8.5 + bob), width: 15.0)
        let eyeY = headY + 6.6
        let localDX = pupilOffset.dx * dir
        let localDY = pupilOffset.dy
        for ex in [-2.8 as CGFloat, 2.8 as CGFloat] {
            ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.72, blue: 0.16, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 1.9, y: eyeY - 1.8, width: 3.8, height: 3.6))
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 1.0 + localDX * 0.45, y: eyeY - 1.0 + localDY * 0.45, width: 2.0, height: 2.0))
        }
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillEllipse(in: CGRect(x: -1.2, y: headY + 3.0, width: 2.4, height: 1.8))
        MascotStyleRenderer.drawHat(ctx, hat: (theme == .snow && style.hat == .topHat) ? .elfHat : style.hat, crownCenter: CGPoint(x: 0, y: headY + 12.6), scale: 0.94)
    }

    private func drawSleepingCat(_ ctx: CGContext, theme: WeatherTheme, style: MascotStyle) {
        let breath = sin(animTick * 0.07) * 0.65
        let pal = MascotStyleRenderer.catPalette(for: style.catBreed)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3, color: NSColor(white: 0, alpha: 0.35).cgColor)
        ctx.setFillColor(pal.fur.cgColor)
        ctx.setStrokeColor(pal.stroke.cgColor)
        ctx.setLineWidth(0.75)

        let body = CGRect(x: -12.5, y: -0.5, width: 25, height: 13.5 + breath)
        ctx.fillEllipse(in: body)
        ctx.strokeEllipse(in: body)

        // Curled tail
        ctx.setStrokeColor((pal.isSiamese ? (pal.pointOrPatch ?? pal.fur) : pal.fur).cgColor)
        ctx.setLineWidth(3.0)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -11, y: 4))
        ctx.addQuadCurve(to: CGPoint(x: 4, y: 1.5), control: CGPoint(x: -6, y: -1.5))
        ctx.strokePath()

        // Tucked head
        let head = CGRect(x: 2, y: 3.5 + breath * 0.4, width: 12.5, height: 11)
        ctx.setFillColor(pal.fur.cgColor)
        ctx.fillEllipse(in: head)

        // Ears
        ctx.setFillColor((pal.isSiamese ? (pal.pointOrPatch ?? pal.fur) : pal.fur).cgColor)
        for ex in [4.0 as CGFloat, 10.5 as CGFloat] {
            let ear = CGMutablePath()
            ear.move(to: CGPoint(x: ex - 2.2, y: 12.5))
            ear.addLine(to: CGPoint(x: ex, y: 17.0))
            ear.addLine(to: CGPoint(x: ex + 2.2, y: 12.5))
            ear.closeSubpath()
            ctx.addPath(ear)
            ctx.fillPath()
        }
        ctx.restoreGState()

        // Cozy closed eyes
        ctx.setStrokeColor(pal.eye.withAlphaComponent(0.92).cgColor)
        ctx.setLineWidth(1.0)
        ctx.move(to: CGPoint(x: 5.2, y: 8.5)); ctx.addQuadCurve(to: CGPoint(x: 7.6, y: 8.5), control: CGPoint(x: 6.4, y: 7.5))
        ctx.move(to: CGPoint(x: 9.2, y: 8.5)); ctx.addQuadCurve(to: CGPoint(x: 11.6, y: 8.5), control: CGPoint(x: 10.4, y: 7.5))
        ctx.strokePath()

        let activeHat: MascotHat = (theme == .snow && style.hat == .topHat) ? .santaHat : style.hat
        MascotStyleRenderer.drawHat(ctx, hat: activeHat, crownCenter: CGPoint(x: 8.2, y: 14.0), scale: 0.86)
    }

    private func drawActiveCat(_ ctx: CGContext, theme: WeatherTheme, style: MascotStyle, dir: CGFloat) {
        let walkSwing: CGFloat = (behavior == .walking || behavior == .hunting) ? sin(animTick * 0.35) * 2.4 : (behavior == .jumping ? 4.2 : 0)
        let bob: CGFloat = (behavior == .walking || behavior == .hunting) ? abs(sin(animTick * 0.35)) * 1.4 : (behavior == .jumping ? 2.5 : 0)
        let typePaw: CGFloat = (behavior == .typing) ? sin(animTick * 0.85) * 1.8 : 0
        let pal = MascotStyleRenderer.catPalette(for: style.catBreed)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1.5), blur: 3, color: NSColor(white: 0, alpha: 0.35).cgColor)

        // Wagging tail
        let wag = behavior == .jumping ? -4.0 : sin(animTick * 0.14) * 4.0
        ctx.setStrokeColor((pal.isSiamese ? (pal.pointOrPatch ?? pal.fur) : pal.fur).cgColor)
        ctx.setLineWidth(3.1)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -7.5, y: 4.5 + bob))
        ctx.addQuadCurve(to: CGPoint(x: -14.5, y: 14.5 + wag + bob), control: CGPoint(x: -15, y: 5.5 + bob))
        ctx.strokePath()

        // Plush cat body
        let fur = pal.fur.cgColor
        ctx.setFillColor(fur)
        ctx.setStrokeColor(pal.stroke.cgColor)
        ctx.setLineWidth(0.75)
        let bodyRect = CGRect(x: -8.5, y: 1.5 + bob, width: 17, height: 15.5)
        ctx.fillEllipse(in: bodyRect)
        ctx.strokeEllipse(in: bodyRect)

        // Tuxedo white bib or Calico patches on body
        if pal.isTuxedo {
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: -3.2, y: 3.5 + bob, width: 6.4, height: 9.5))
        } else if pal.isCalico, let patch = pal.pointOrPatch {
            ctx.setFillColor(patch.cgColor)
            ctx.fillEllipse(in: CGRect(x: -6.5, y: 6.5 + bob, width: 6.0, height: 5.2))
            ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.14, blue: 0.16, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 1.5, y: 4.0 + bob, width: 5.2, height: 4.8))
        } else if pal.isTabby, let stripe = pal.pointOrPatch {
            ctx.setStrokeColor(stripe.cgColor)
            ctx.setLineWidth(1.2)
            ctx.move(to: CGPoint(x: -6.5, y: 9 + bob)); ctx.addLine(to: CGPoint(x: -2.0, y: 10 + bob)); ctx.strokePath()
            ctx.move(to: CGPoint(x: -7.0, y: 6 + bob)); ctx.addLine(to: CGPoint(x: -2.5, y: 7 + bob)); ctx.strokePath()
        }

        // Little paws (white socks for tuxedo)
        ctx.setFillColor(pal.isTuxedo ? NSColor.white.cgColor : fur)
        ctx.fillEllipse(in: CGRect(x: -6.5 - walkSwing, y: -0.8, width: 4.5, height: 3.4))
        ctx.fillEllipse(in: CGRect(x: 2.0 + walkSwing, y: -0.8 + abs(typePaw), width: 4.5, height: 3.4))
        if behavior == .typing {
            ctx.fillEllipse(in: CGRect(x: -2.0, y: 3.2 - typePaw, width: 4.0, height: 3.0))
        }

        // Round cat head
        let headY = 14.0 + bob
        let headRect = CGRect(x: -7.5, y: headY, width: 15, height: 13.5)
        ctx.setFillColor(fur)
        ctx.fillEllipse(in: headRect)
        ctx.strokeEllipse(in: headRect)

        // Breed face accents (Siamese mask, Calico ear spot, Tabby forehead stripes)
        if pal.isSiamese, let pt = pal.pointOrPatch {
            ctx.setFillColor(pt.cgColor)
            ctx.fillEllipse(in: CGRect(x: -4.8, y: headY + 2.2, width: 9.6, height: 6.4))
        } else if pal.isCalico, let patch = pal.pointOrPatch {
            ctx.setFillColor(patch.cgColor)
            ctx.fillEllipse(in: CGRect(x: 1.4, y: headY + 7.2, width: 5.2, height: 4.6))
        } else if pal.isTabby, let stripe = pal.pointOrPatch {
            ctx.setStrokeColor(stripe.cgColor)
            ctx.setLineWidth(1.0)
            for sx in [-1.8 as CGFloat, 0.0 as CGFloat, 1.8 as CGFloat] {
                ctx.move(to: CGPoint(x: sx, y: headY + 9.8)); ctx.addLine(to: CGPoint(x: sx, y: headY + 12.2)); ctx.strokePath()
            }
        }

        // Pointed ears with warm pink inner triangles
        let earColor = pal.isSiamese ? (pal.pointOrPatch ?? pal.fur).cgColor : fur
        for s in [-1.0 as CGFloat, 1.0 as CGFloat] {
            let ear = CGMutablePath()
            ear.move(to: CGPoint(x: 2.2 * s, y: headY + 11.2))
            ear.addLine(to: CGPoint(x: 5.4 * s, y: headY + 17.5))
            ear.addLine(to: CGPoint(x: 6.8 * s, y: headY + 9.8))
            ear.closeSubpath()
            ctx.setFillColor(earColor)
            ctx.addPath(ear)
            ctx.fillPath()

            let inner = CGMutablePath()
            inner.move(to: CGPoint(x: 3.3 * s, y: headY + 11.6))
            inner.addLine(to: CGPoint(x: 5.2 * s, y: headY + 15.6))
            inner.addLine(to: CGPoint(x: 6.0 * s, y: headY + 10.8))
            inner.closeSubpath()
            ctx.setFillColor(pal.innerEar.cgColor)
            ctx.addPath(inner)
            ctx.fillPath()
        }
        ctx.restoreGState()

        // Seasonal cozy scarf or outfit
        MascotStyleRenderer.drawOutfit(ctx, outfit: style.outfit, torsoCenter: CGPoint(x: 0, y: 8.8 + bob), width: 15.0)
        let scarfColor: NSColor
        switch theme {
        case .snow: scarfColor = NSColor(calibratedRed: 0.86, green: 0.20, blue: 0.22, alpha: 1)
        case .rain: scarfColor = NSColor(calibratedRed: 0.96, green: 0.78, blue: 0.16, alpha: 1)
        case .autumn: scarfColor = NSColor(calibratedRed: 0.90, green: 0.44, blue: 0.12, alpha: 1)
        case .desert: scarfColor = NSColor(calibratedRed: 0.20, green: 0.64, blue: 0.82, alpha: 1)
        }
        ctx.setFillColor(scarfColor.cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -6.2, y: headY - 0.8, width: 12.4, height: 2.8), cornerWidth: 1.3, cornerHeight: 1.3, transform: nil))
        ctx.fillPath()

        // Big expressive breed-colored eyes tracking cursor!
        let blink = (Int(animTick) % 190) > 183
        let eyeY = headY + 6.6
        if blink {
            ctx.setStrokeColor(pal.eye.cgColor)
            ctx.setLineWidth(1.2)
            for ex in [-2.8 as CGFloat, 2.8 as CGFloat] {
                ctx.move(to: CGPoint(x: ex - 1.8, y: eyeY))
                ctx.addLine(to: CGPoint(x: ex + 1.8, y: eyeY))
                ctx.strokePath()
            }
        } else {
            let localDX = pupilOffset.dx * dir
            let localDY = pupilOffset.dy
            for ex in [-2.8 as CGFloat, 2.8 as CGFloat] {
                ctx.setFillColor(pal.eye.cgColor)
                ctx.fillEllipse(in: CGRect(x: ex - 2.2, y: eyeY - 2.0, width: 4.4, height: 4.1))
                ctx.setFillColor(NSColor.black.cgColor)
                ctx.fillEllipse(in: CGRect(x: ex - 1.15 + localDX * 0.55, y: eyeY - 1.25 + localDY * 0.55, width: 2.3, height: 2.5))
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fillEllipse(in: CGRect(x: ex - 0.35 + localDX * 0.55, y: eyeY + 0.15 + localDY * 0.55, width: 1.0, height: 1.0))
            }
        }

        // Desert cool shades or cute pink nose
        if theme == .desert || style.face == .cool {
            ctx.setFillColor(NSColor(calibratedRed: 0.05, green: 0.07, blue: 0.12, alpha: 0.88).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -5.4, y: eyeY - 1.7, width: 4.7, height: 3.3), cornerWidth: 1.0, cornerHeight: 1.0, transform: nil))
            ctx.addPath(CGPath(roundedRect: CGRect(x: 0.7, y: eyeY - 1.7, width: 4.7, height: 3.3), cornerWidth: 1.0, cornerHeight: 1.0, transform: nil))
            ctx.fillPath()
        }
        ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.58, blue: 0.68, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -1.1, y: headY + 3.1, width: 2.2, height: 1.6))

        // Cat hat synced with style (Santa hat default in winter for Koi Art vibe)
        let catHat: MascotHat = (theme == .snow && style.hat == .topHat) ? .santaHat : style.hat
        MascotStyleRenderer.drawHat(ctx, hat: catHat, crownCenter: CGPoint(x: 0, y: headY + 13.0), scale: 0.95)
    }

    override func mouseDown(with e: NSEvent) {
        guard let w = window else { return }
        let m = NSEvent.mouseLocation
        downScreenPoint = m
        dragOffset = CGPoint(x: m.x - w.frame.minX, y: m.y - w.frame.minY)
        if e.clickCount >= 2 {
            onOpenCustomizer?()
            return
        }
        onGrab?()
    }

    override func rightMouseDown(with e: NSEvent) {
        onOpenCustomizer?()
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
        if dist < 4.0 && e.clickCount < 2 {
            onPetTap?()
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class DesktopPet {
    let window: NSWindow
    let view: DesktopPetView
    var dragging = false
    var attachedID: Int? = nil
    var attachDX: CGFloat = 0
    var free = false
    var stateTicksLeft = 220
    var walkDir: CGFloat = 1
    var onOpenCustomizer: (() -> Void)?
    var jumpFrom: CGPoint = .zero
    var jumpTo: CGPoint = .zero
    var jumpTargetWinID: Int? = nil
    var jumpTargetDX: CGFloat = 0
    var jumpProgress: CGFloat = 0

    init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 90, height: 100), styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = NSWindow.Level(rawValue: 27)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        view = DesktopPetView(frame: NSRect(x: 0, y: 0, width: 90, height: 100))
        window.contentView = view

        view.onGrab = { [weak self] in
            self?.dragging = true
            self?.free = true
            self?.attachedID = nil
            self?.view.behavior = .sitting
            self?.window.ignoresMouseEvents = false
        }
        view.onRelease = { [weak self] in self?.release() }
        view.onPetTap = { [weak self] in
            self?.petTapped()
        }
        view.onOpenCustomizer = { [weak self] in
            self?.onOpenCustomizer?()
        }
        reset()
        window.orderFrontRegardless()
    }

    func petTapped() {
        view.heartAlpha = 1.0
        view.heartLift = 0
        view.bounceOffset = 4.5
        if view.behavior == .sleeping {
            view.behavior = .sitting
            stateTicksLeft = 200
        }
        SoundEffects.play(.meow)
        view.needsDisplay = true
    }

    func syncMouseInteractivity(cursor: CGPoint, screenHeight: CGFloat, otherDragging: Bool) {
        let prefs = SnowPreferences.shared
        let capture = !otherDragging && OverlayHitTesting.shouldCaptureMouse(
            dragging: dragging,
            isEnabled: prefs.isEnabled && prefs.showPet,
            isVisible: window.isVisible,
            cursorScreenPoint: cursor,
            primaryScreenHeight: screenHeight,
            menuBarHeight: menuBarH,
            windowFrame: window.frame,
            localCenter: CGPoint(x: petAnchor.x, y: petAnchor.y + 15),
            radius: 26
        )
        let shouldIgnore = !capture
        if window.ignoresMouseEvents != shouldIgnore {
            window.ignoresMouseEvents = shouldIgnore
        }
    }

    func reset() {
        attachedID = nil
        free = false
        view.behavior = .sitting
        stateTicksLeft = 180
        view.needsDisplay = true
    }

    var foot: CGPoint {
        CGPoint(x: window.frame.minX + petAnchor.x, y: primaryHeight() - (window.frame.minY + petAnchor.y))
    }

    func place(foot t: CGPoint) {
        window.setFrameOrigin(NSPoint(x: t.x - petAnchor.x, y: primaryHeight() - t.y - petAnchor.y))
    }

    func release() {
        dragging = false
        let t = foot
        for w in wins where !w.excluded {
            if covered(t, above: w.zi) { continue }
            let ix = Int(t.x - w.rect.minX)
            guard let p = piles[w.id], ix >= 14, ix < p.count - 14 else { continue }
            let top = w.rect.minY
            if t.y > top - maxPile - 36 && t.y < top + 28 {
                attachedID = w.id
                attachDX = t.x - w.rect.minX
                free = false
                return
            }
        }
    }

    private func tryStartWindowJump(from currentWin: Win) -> Bool {
        let currentFoot = CGPoint(x: currentWin.rect.minX + attachDX, y: currentWin.rect.minY)
        let candidates = wins.filter { w in
            guard !w.excluded, w.id != currentWin.id, w.rect.width > 180 else { return false }
            let targetX = w.rect.minX + min(max(44, attachDX - (w.rect.minX - currentWin.rect.minX)), w.rect.width - 44)
            let targetPt = CGPoint(x: targetX, y: w.rect.minY)
            guard !covered(CGPoint(x: targetPt.x, y: targetPt.y + 1), above: w.zi) else { return false }
            return hypot(targetPt.x - currentFoot.x, targetPt.y - currentFoot.y) < 560
        }
        guard let destWin = candidates.randomElement() else { return false }
        let targetDX = CGFloat.random(in: 42...(destWin.rect.width - 42))
        let destPt = CGPoint(x: destWin.rect.minX + targetDX, y: destWin.rect.minY + 1.5)
        jumpFrom = currentFoot
        jumpTo = destPt
        jumpTargetWinID = destWin.id
        jumpTargetDX = targetDX
        jumpProgress = 0
        view.behavior = .jumping
        view.facingRight = destPt.x >= currentFoot.x
        stateTicksLeft = 45
        return true
    }

    private func pickNextBehavior(on win: Win) {
        let theme = SnowPreferences.shared.theme
        if theme == .rain, let m = activeMascotRef, m.attachedID == win.id, abs(m.attachDX - attachDX) > 16 {
            // Walk toward the mini umbrella in rain!
            view.behavior = .walking
            walkDir = m.attachDX > attachDX ? 1 : -1
            view.facingRight = walkDir > 0
            stateTicksLeft = Int(abs(m.attachDX - attachDX) * 1.4) + 20
            return
        }

        let roll = Int.random(in: 0..<100)
        if roll < 18, tryStartWindowJump(from: win) {
            return
        } else if roll < 40 {
            view.behavior = .sitting
            stateTicksLeft = Int.random(in: 180...320)
        } else if roll < 60 {
            view.behavior = .walking
            walkDir = Bool.random() ? 1 : -1
            view.facingRight = walkDir > 0
            stateTicksLeft = Int.random(in: 90...200)
        } else if roll < 74 {
            view.behavior = .typing
            stateTicksLeft = Int.random(in: 140...240)
        } else if roll < 86 {
            view.behavior = .playing
            stateTicksLeft = Int.random(in: 140...230)
        } else if roll < 94, let m = activeMascotRef, m.attachedID == win.id {
            view.behavior = .hunting
            walkDir = m.attachDX > attachDX ? 1 : -1
            view.facingRight = walkDir > 0
            stateTicksLeft = 140
        } else {
            view.behavior = .sleeping
            stateTicksLeft = Int.random(in: 220...380)
        }
    }

    func update() {
        let prefs = SnowPreferences.shared
        guard prefs.showPet && prefs.isEnabled else {
            dragging = false
            if !window.ignoresMouseEvents { window.ignoresMouseEvents = true }
            if window.isVisible { window.orderOut(nil) }
            return
        }

        view.animTick += 1
        view.ballPhase += 0.14
        if view.bounceOffset > 0.05 { view.bounceOffset *= 0.84 } else { view.bounceOffset = 0 }
        if view.heartAlpha > 0.02 {
            view.heartAlpha *= 0.94
            view.heartLift += 0.45
        } else {
            view.heartAlpha = 0
        }

        // Update real-time eye tracking toward mouse cursor in AppKit coordinates
        let cursor = NSEvent.mouseLocation
        let headAppKit = CGPoint(x: window.frame.minX + petAnchor.x, y: window.frame.minY + petAnchor.y + 20)
        view.pupilOffset = eyeLookOffset(petPoint: headAppKit, cursorPoint: cursor, maxOffset: 1.8, deadZone: 140)

        if attachedID == nil && !dragging && !free {
            if let dock = wins.first(where: { $0.isDock && !$0.excluded && $0.rect.width > 200 }) {
                attachedID = dock.id
                attachDX = dock.rect.width * 0.42
            } else if let w = wins.first(where: { !$0.excluded && $0.rect.width > 240 && !covered(CGPoint(x: $0.rect.minX + $0.rect.width * 0.45, y: $0.rect.minY + 1), above: $0.zi) }) {
                attachedID = w.id
                attachDX = w.rect.width * 0.45
            }
        }

        if view.behavior == .jumping, !dragging {
            if !window.isVisible { window.orderFrontRegardless() }
            jumpProgress += 0.042
            let arc = max(42, abs(jumpTo.x - jumpFrom.x) * 0.22)
            let pt = petJumpPoint(from: jumpFrom, to: jumpTo, progress: jumpProgress, arcHeight: arc)
            place(foot: pt)
            if jumpProgress >= 1.0 {
                if let tid = jumpTargetWinID, wins.contains(where: { $0.id == tid && !$0.excluded }) {
                    attachedID = tid
                    attachDX = jumpTargetDX
                }
                view.behavior = .sitting
                view.bounceOffset = 2.5
                stateTicksLeft = 180
                spawnBurst(at: jumpTo, count: 4, theme: prefs.theme, upward: 1.6)
                SoundEffects.play(prefs.theme == .rain ? .waterDrop : .snowCrunch)
            }
            view.needsDisplay = true
            return
        }

        if let id = attachedID, !dragging {
            guard let w = wins.first(where: { $0.id == id && !$0.excluded }),
                  !covered(CGPoint(x: w.rect.minX + attachDX, y: w.rect.minY + 1), above: w.zi) else {
                attachedID = nil
                window.orderOut(nil)
                return
            }
            if !window.isVisible { window.orderFrontRegardless() }

            stateTicksLeft -= 1
            if stateTicksLeft <= 0 {
                pickNextBehavior(on: w)
            }

            if view.behavior == .walking {
                let nextX = attachDX + walkDir * 0.65
                if nextX < 28 || nextX > w.rect.width - 28 || covered(CGPoint(x: w.rect.minX + nextX, y: w.rect.minY + 1), above: w.zi) {
                    walkDir *= -1
                    view.facingRight = walkDir > 0
                } else {
                    attachDX = nextX
                }
            } else if view.behavior == .hunting, let m = activeMascotRef, m.attachedID == w.id {
                let diff = m.attachDX - attachDX
                if abs(diff) < 26 {
                    m.triggerBounce()
                    spawnBurst(at: CGPoint(x: w.rect.minX + m.attachDX, y: w.rect.minY - 4), count: 5, theme: prefs.theme, upward: 2.4)
                    view.bounceOffset = 4.0
                    view.behavior = .sitting
                    stateTicksLeft = 180
                } else {
                    walkDir = diff > 0 ? 1 : -1
                    view.facingRight = walkDir > 0
                    attachDX += walkDir * 0.95
                }
            } else if view.behavior == .sitting {
                view.facingRight = cursor.x >= headAppKit.x
            }

            var footY = w.rect.minY + 1.5
            if let p = piles[w.id] {
                let c = max(0, min(p.count - 1, Int(attachDX)))
                let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: c, width: p.count, pileHeight: p[c], isDock: w.isDock)
                footY = (prefs.theme == .rain) ? (w.rect.minY + 1.0) : (sp.upperY + 2.5)
            }
            place(foot: CGPoint(x: w.rect.minX + attachDX, y: footY))
        } else if (dragging || free) && !window.isVisible {
            window.orderFrontRegardless()
        }

        view.needsDisplay = true
    }
}

// MARK: - Autonomous Dock/Window Cleaner, Throwables, Mini-Snowmen & Live Events

struct AutoCleanerBot {
    var winID: Int
    var relX: CGFloat
    var dir: CGFloat
    var active: Bool
    var cooldown: Int
    var wheelPhase: CGFloat = 0
}

struct ThrownProjectile {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var radius: CGFloat
    var bounces: Int
    var theme: WeatherTheme
    var spin: CGFloat = 0
    var builderRole: Int = 0 // 0 = normal, 1 = snowman bottom ball, 2 = snowman top ball
}

struct WaitingSnowball {
    var winID: Int
    var relX: CGFloat
    var ttl: Int
}

struct MiniSnowman {
    var winID: Int
    var relX: CGFloat
    var age: Int
    var maxAge: Int
    var scale: CGFloat
    var isPermanent: Bool = false
}

enum LiveEventKind {
    case santaSleigh(x: CGFloat, y: CGFloat, dir: CGFloat, tick: Int)
    case yeti(winID: Int, relX: CGFloat, tick: Int, smashed: Bool)
    case elves(winID: Int, relX: CGFloat, dir: CGFloat, tick: Int)
    case paperBoat(winID: Int, relX: CGFloat, dir: CGFloat, tick: Int)
    case shootingStar(x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat, tick: Int)
}

var cleanerBot = AutoCleanerBot(winID: 0, relX: 0, dir: 1, active: false, cooldown: 240)
var thrownProjectiles: [ThrownProjectile] = []
var waitingSnowballs: [WaitingSnowball] = []
var miniSnowmen: [MiniSnowman] = []
var activeLiveEvent: LiveEventKind? = nil
var liveEventCooldown = 720

private func resolveSnowballDropOrigin(near targetPoint: CGPoint?, bounds: CGRect, dropHeight: CGFloat) -> (x: CGFloat, startY: CGFloat) {
    if let pt = targetPoint {
        let clampedX = min(max(bounds.minX + 20, pt.x), bounds.maxX - 20)
        // Find topmost uncovered window whose horizontal span covers pt.x
        let underPoint = wins.first { w in
            !w.excluded && clampedX >= w.rect.minX + 12 && clampedX <= w.rect.maxX - 12 &&
            w.rect.minY >= pt.y - 30 && !covered(CGPoint(x: clampedX, y: w.rect.minY + 1), above: w.zi)
        } ?? wins.first { w in
            !w.excluded && clampedX >= w.rect.minX + 12 && clampedX <= w.rect.maxX - 12 &&
            !covered(CGPoint(x: clampedX, y: w.rect.minY + 1), above: w.zi)
        }
        if let w = underPoint {
            let y = max(bounds.minY - 12, min(pt.y - 40, w.rect.minY - dropHeight))
            return (clampedX, y)
        }
        return (clampedX, max(bounds.minY - 12, pt.y - 50))
    }

    let preferredWin = wins.first(where: {
        !$0.excluded && $0.rect.width > 180 && $0.rect.minY >= menuBarH + 45 &&
        !covered(CGPoint(x: $0.rect.midX, y: $0.rect.minY + 1), above: $0.zi)
    }) ?? wins.first(where: {
        !$0.excluded && $0.rect.width > 180 &&
        !covered(CGPoint(x: $0.rect.midX, y: $0.rect.minY + 1), above: $0.zi)
    })

    if let w = preferredWin {
        let x = w.rect.minX + CGFloat.random(in: 42...(w.rect.width - 42))
        let y = max(bounds.minY - 12, w.rect.minY - dropHeight)
        return (x, y)
    }
    return (CGFloat.random(in: (bounds.minX + 140)...(bounds.maxX - 140)), bounds.minY - 8)
}

func spawnThrowable(at targetPoint: CGPoint? = nil, bounds: CGRect, theme: WeatherTheme) {
    let origin = resolveSnowballDropOrigin(near: targetPoint, bounds: bounds, dropHeight: 62)
    thrownProjectiles.append(ThrownProjectile(
        x: origin.x,
        y: origin.startY,
        vx: CGFloat.random(in: -0.9...0.9),
        vy: 1.6,
        radius: theme == .snow ? 6.4 : 4.6,
        bounces: 0,
        theme: theme,
        builderRole: 0
    ))
}

/// Drops two snowballs that bounce onto a window roof and assemble into a full permanent snowman (DfzbIp2tbLc style).
func spawnSnowmanPair(at targetPoint: CGPoint? = nil, bounds: CGRect) {
    let origin = resolveSnowballDropOrigin(near: targetPoint, bounds: bounds, dropHeight: 74)
    thrownProjectiles.append(ThrownProjectile(x: origin.x - 2, y: origin.startY, vx: 0.10, vy: 1.8, radius: 7.8, bounces: 0, theme: .snow, builderRole: 1))
    thrownProjectiles.append(ThrownProjectile(x: origin.x + 2, y: origin.startY - 30, vx: -0.10, vy: 1.5, radius: 5.8, bounces: 0, theme: .snow, builderRole: 2))
}

func triggerLiveEventNow(bounds: CGRect, theme: WeatherTheme) {
    switch theme {
    case .snow:
        let roll = Int.random(in: 0..<3)
        if roll == 0 {
            let goRight = Bool.random()
            let sx = goRight ? (bounds.minX - 90) : (bounds.maxX + 90)
            let sy = bounds.minY + menuBarH + CGFloat.random(in: 45...120)
            activeLiveEvent = .santaSleigh(x: sx, y: sy, dir: goRight ? 1 : -1, tick: 0)
            SoundEffects.play(.chime)
        } else if roll == 1, let w = wins.first(where: { !$0.excluded && $0.rect.width > 280 }) {
            let rx = CGFloat.random(in: 40...(w.rect.width - 40))
            activeLiveEvent = .yeti(winID: w.id, relX: rx, tick: 0, smashed: false)
        } else if let w = wins.first(where: { !$0.excluded && $0.rect.width > 260 }) {
            activeLiveEvent = .elves(winID: w.id, relX: 28, dir: 1, tick: 0)
        }
    case .rain:
        if let w = wins.first(where: { !$0.excluded && $0.rect.width > 240 }) {
            activeLiveEvent = .paperBoat(winID: w.id, relX: 30, dir: 1, tick: 0)
        }
    case .autumn:
        if let w = wins.first(where: { !$0.excluded && $0.rect.width > 240 }) {
            for i in 0..<18 {
                let fx = w.rect.minX + CGFloat(i) * (w.rect.width / 18)
                flakes.append(makeParticle(x: fx, y: max(bounds.minY, w.rect.minY - 60), theme: .autumn))
            }
        }
    case .desert:
        activeLiveEvent = .shootingStar(
            x: bounds.minX + CGFloat.random(in: 80...280),
            y: bounds.minY + menuBarH + 30,
            vx: 6.8,
            vy: 2.2,
            tick: 0
        )
    }
}

func stepExtraEffects(_ bounds: CGRect, theme: WeatherTheme) {
    let prefs = SnowPreferences.shared

    // 1. Autonomous Cleaner Bot
    if prefs.autoCleaner {
        if !cleanerBot.active {
            cleanerBot.cooldown -= 1
            if cleanerBot.cooldown <= 0 {
                let target = wins.first(where: { $0.isDock && !$0.excluded && $0.rect.width > 180 })
                    ?? wins.first(where: { !$0.excluded && $0.rect.width > 260 && !covered(CGPoint(x: $0.rect.midX, y: $0.rect.minY + 1), above: $0.zi) })
                if let w = target {
                    let fromLeft = Bool.random()
                    cleanerBot = AutoCleanerBot(
                        winID: w.id,
                        relX: fromLeft ? 20 : (w.rect.width - 20),
                        dir: fromLeft ? 1 : -1,
                        active: true,
                        cooldown: 0,
                        wheelPhase: 0
                    )
                } else {
                    cleanerBot.cooldown = 180
                }
            }
        } else if let w = wins.first(where: { $0.id == cleanerBot.winID && !$0.excluded }) {
            cleanerBot.relX += cleanerBot.dir * 1.15
            cleanerBot.wheelPhase += 0.25
            if var p = piles[w.id] {
                let cx = Int(cleanerBot.relX + cleanerBot.dir * 10)
                var cleared: CGFloat = 0
                for d in -8...8 {
                    let idx = cx + d
                    if idx >= 1 && idx < p.count - 1 && p[idx] > 0.6 {
                        cleared += p[idx] - 0.5
                        p[idx] = 0.5
                    }
                }
                if cleared > 0.5 {
                    piles[w.id] = p
                    if Int.random(in: 0..<3) == 0 {
                        spawnBurst(at: CGPoint(x: w.rect.minX + cleanerBot.relX + cleanerBot.dir * 12, y: w.rect.minY - 3), count: 2, theme: theme, kickX: cleanerBot.dir * 2.2, upward: 2.0)
                    }
                }
            }
            if cleanerBot.relX < 14 || cleanerBot.relX > w.rect.width - 14 {
                cleanerBot.active = false
                cleanerBot.cooldown = Int.random(in: 540...880)
            }
        } else {
            cleanerBot.active = false
            cleanerBot.cooldown = 240
        }
    } else {
        cleanerBot.active = false
    }

    // 2. Thrown Snowballs / Projectiles
    if !thrownProjectiles.isEmpty {
        var nextProj: [ThrownProjectile] = []
        for var b in thrownProjectiles {
            let py = b.y
            b.vy += 0.28
            b.x += b.vx
            b.y += b.vy
            b.spin += b.vx * 0.08
            if b.y > bounds.maxY + 20 || b.x < bounds.minX - 40 || b.x > bounds.maxX + 40 { continue }

            var landed = false
            for w in wins where !w.excluded {
                let ix = Int(b.x - w.rect.minX)
                guard let p = piles[w.id], ix >= 2, ix < p.count - 2 else { continue }
                if let impactY = snowballSurfaceImpact(prevY: py, currY: b.y, ballX: b.x, windowRect: w.rect, pileAtX: p[ix], menuBarH: menuBarH, isDock: w.isDock),
                   !covered(CGPoint(x: b.x, y: w.rect.minY + 1), above: w.zi) {
                    spawnBurst(at: CGPoint(x: b.x, y: impactY), count: 6, theme: b.theme, kickX: b.vx * 0.4, upward: 2.4)
                    if b.bounces == 0 {
                        SoundEffects.play(b.theme == .rain ? .waterDrop : .snowCrunch)
                    }
                    if b.theme == .rain {
                        ripples.append(SurfaceRipple(winID: w.id, relX: CGFloat(ix), age: 0, maxRadius: 14))
                    }
                    if b.bounces < 1 {
                        b.y = impactY - 2
                        b.vy = -max(2.6, abs(b.vy) * 0.48)
                        b.vx *= 0.72
                        b.bounces += 1
                    } else {
                        var np = p
                        for d in -10...10 {
                            let j = ix + d
                            if j >= 1 && j < np.count - 1 {
                                np[j] = min(maxPile * 1.15, np[j] + 2.8 * exp(-CGFloat(d * d) / 28))
                            }
                        }
                        piles[w.id] = np
                        let relX = b.x - w.rect.minX
                        if b.builderRole == 1 {
                            waitingSnowballs.append(WaitingSnowball(winID: w.id, relX: relX, ttl: 150))
                        } else if b.builderRole == 2 {
                            if let idx = waitingSnowballs.firstIndex(where: { $0.winID == w.id && abs($0.relX - relX) < 42 }) {
                                let baseX = waitingSnowballs[idx].relX
                                waitingSnowballs.remove(at: idx)
                                if miniSnowmen.count >= 4 { miniSnowmen.removeFirst() }
                                miniSnowmen.append(MiniSnowman(winID: w.id, relX: baseX, age: 0, maxAge: 999_999, scale: 0.94, isPermanent: true))
                                spawnBurst(at: CGPoint(x: w.rect.minX + baseX, y: impactY - 6), count: 10, theme: .snow, upward: 2.8)
                                SoundEffects.play(.chime)
                            } else if miniSnowmen.count < 4 {
                                miniSnowmen.append(MiniSnowman(winID: w.id, relX: relX, age: 0, maxAge: 1400, scale: 0.74, isPermanent: false))
                            }
                        } else if b.theme == .snow && miniSnowmen.count < 4 && w.rect.width > 180 {
                            if let idx = waitingSnowballs.firstIndex(where: { $0.winID == w.id && abs($0.relX - relX) < 30 }) {
                                let baseX = waitingSnowballs[idx].relX
                                waitingSnowballs.remove(at: idx)
                                miniSnowmen.append(MiniSnowman(winID: w.id, relX: baseX, age: 0, maxAge: 999_999, scale: 0.92, isPermanent: true))
                                SoundEffects.play(.chime)
                            } else {
                                waitingSnowballs.append(WaitingSnowball(winID: w.id, relX: relX, ttl: 240))
                            }
                        }
                        landed = true
                    }
                    break
                }
            }
            if !landed {
                nextProj.append(b)
            }
        }
        thrownProjectiles = nextProj
    }

    // 3. Waiting snowballs & Mini-Snowmen aging
    if !waitingSnowballs.isEmpty {
        waitingSnowballs = waitingSnowballs.compactMap { wb in
            var nw = wb
            nw.ttl -= 1
            return nw.ttl > 0 ? nw : nil
        }
    }
    if !miniSnowmen.isEmpty {
        miniSnowmen = miniSnowmen.compactMap { ms in
            guard wins.contains(where: { $0.id == ms.winID && !$0.excluded }) else { return nil }
            if ms.isPermanent { return ms }
            var next = ms
            next.age += 1
            return next.age < next.maxAge ? next : nil
        }
    }

    // 4. Live Events
    if prefs.liveEvents {
        if activeLiveEvent == nil {
            liveEventCooldown -= 1
            if liveEventCooldown <= 0 {
                triggerLiveEventNow(bounds: bounds, theme: theme)
                liveEventCooldown = Int.random(in: 1800...2800)
            }
        } else {
            switch activeLiveEvent! {
            case .santaSleigh(var x, let y, let dir, var tick):
                x += dir * 2.4
                tick += 1
                if tick % 3 == 0 {
                    spawnBurst(at: CGPoint(x: x - dir * 16, y: y + 4), count: 1, theme: .desert, kickX: -dir * 0.5, upward: 0.4)
                }
                if x < bounds.minX - 160 || x > bounds.maxX + 160 {
                    activeLiveEvent = nil
                } else {
                    activeLiveEvent = .santaSleigh(x: x, y: y, dir: dir, tick: tick)
                }
            case .yeti(let wid, let relX, var tick, var smashed):
                tick += 1
                if !smashed && tick == 65, let w = wins.first(where: { $0.id == wid && !$0.excluded }) {
                    smashed = true
                    spawnBurst(at: CGPoint(x: w.rect.minX + relX, y: w.rect.minY - 6), count: 14, theme: .snow, upward: 3.6)
                    miniSnowmen.removeAll { $0.winID == wid && abs($0.relX - relX) < 40 }
                    if var p = piles[wid] {
                        let c = Int(relX)
                        for d in -18...18 {
                            let j = c + d
                            if j >= 1 && j < p.count - 1 { p[j] *= 0.25 }
                        }
                        piles[wid] = p
                    }
                }
                if tick > 150 || !wins.contains(where: { $0.id == wid && !$0.excluded }) {
                    activeLiveEvent = nil
                } else {
                    activeLiveEvent = .yeti(winID: wid, relX: relX, tick: tick, smashed: smashed)
                }
            case .elves(let wid, var relX, let dir, var tick):
                tick += 1
                relX += dir * 0.9
                if let w = wins.first(where: { $0.id == wid && !$0.excluded }), relX < w.rect.width - 24 {
                    if tick == 95 && miniSnowmen.count < 3 {
                        miniSnowmen.append(MiniSnowman(winID: wid, relX: relX + 14, age: 0, maxAge: 1400, scale: 0.78))
                        spawnBurst(at: CGPoint(x: w.rect.minX + relX + 14, y: w.rect.minY - 5), count: 7, theme: .snow, upward: 2.2)
                    }
                    activeLiveEvent = .elves(winID: wid, relX: relX, dir: dir, tick: tick)
                } else {
                    activeLiveEvent = nil
                }
            case .paperBoat(let wid, var relX, let dir, var tick):
                tick += 1
                relX += dir * 0.7
                if let w = wins.first(where: { $0.id == wid && !$0.excluded }), relX < w.rect.width - 24 {
                    if tick % 30 == 0 {
                        ripples.append(SurfaceRipple(winID: wid, relX: relX, age: 0, maxRadius: 8))
                    }
                    activeLiveEvent = .paperBoat(winID: wid, relX: relX, dir: dir, tick: tick)
                } else {
                    activeLiveEvent = nil
                }
            case .shootingStar(var x, var y, let vx, let vy, var tick):
                x += vx
                y += vy
                tick += 1
                if tick > 55 || x > bounds.maxX + 40 {
                    activeLiveEvent = nil
                } else {
                    activeLiveEvent = .shootingStar(x: x, y: y, vx: vx, vy: vy, tick: tick)
                }
            }
        }
    } else {
        activeLiveEvent = nil
    }
}

func drawExtraEffects(_ ctx: CGContext, origin: CGPoint, theme: WeatherTheme) {
    // 0. Waiting base snowballs (awaiting second snowball to assemble into a snowman)
    for wb in waitingSnowballs {
        guard let w = wins.first(where: { $0.id == wb.winID && !$0.excluded }),
              let p = piles[wb.winID] else { continue }
        let ix = max(0, min(p.count - 1, Int(wb.relX)))
        let gx = w.rect.minX + wb.relX
        let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: ix, width: p.count, pileHeight: p[ix], isDock: w.isDock)
        guard !covered(CGPoint(x: gx, y: sp.upperY), above: w.zi) else { continue }
        ctx.saveGState()
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.setShadow(offset: CGSize(width: 0, height: 1.2), blur: 2.5, color: NSColor(white: 0, alpha: 0.25).cgColor)
        ctx.fillEllipse(in: CGRect(x: gx - origin.x - 6.5, y: sp.upperY - origin.y - 11, width: 13, height: 12))
        ctx.restoreGState()
    }

    // 1. Mini-Snowmen & Assembled Snowmen (flipped SnowView coordinates: y grows downward!)
    let bodyPalette = MascotStyleRenderer.snowmanBodyColors(for: SnowPreferences.shared.mascotStyle.snowmanBody)
    for ms in miniSnowmen {
        guard let w = wins.first(where: { $0.id == ms.winID && !$0.excluded }),
              let p = piles[ms.winID] else { continue }
        let ix = max(0, min(p.count - 1, Int(ms.relX)))
        let gx = w.rect.minX + ms.relX
        let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: ix, width: p.count, pileHeight: p[ix], isDock: w.isDock)
        guard !covered(CGPoint(x: gx, y: sp.upperY), above: w.zi) else { continue }

        let fade = (!ms.isPermanent && ms.age > ms.maxAge - 120) ? CGFloat(ms.maxAge - ms.age) / 120.0 : 1.0
        ctx.saveGState()
        ctx.translateBy(x: gx - origin.x, y: sp.upperY - origin.y + 1)
        ctx.scaleBy(x: ms.scale, y: ms.scale)
        ctx.setAlpha(fade)
        ctx.setShadow(offset: CGSize(width: 0, height: 1.5), blur: 3, color: NSColor(white: 0, alpha: 0.28).cgColor)
        ctx.setFillColor(bodyPalette.light.cgColor)
        ctx.setStrokeColor(bodyPalette.stroke.cgColor)
        ctx.setLineWidth(0.75)
        let lower = CGRect(x: -7.5, y: -13, width: 15, height: 13.5)
        let upper = CGRect(x: -5.4, y: -22, width: 10.8, height: 10.2)
        ctx.fillEllipse(in: lower); ctx.strokeEllipse(in: lower)
        ctx.fillEllipse(in: upper); ctx.strokeEllipse(in: upper)
        ctx.setFillColor(NSColor(calibratedRed: 0.85, green: 0.22, blue: 0.24, alpha: 1).cgColor)
        ctx.fill(CGRect(x: -5.2, y: -13.2, width: 10.4, height: 2.2))
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillEllipse(in: CGRect(x: -2.2, y: -18.5, width: 1.4, height: 1.4))
        ctx.fillEllipse(in: CGRect(x: 0.8, y: -18.5, width: 1.4, height: 1.4))
        ctx.setFillColor(NSColor.orange.cgColor)
        ctx.fillEllipse(in: CGRect(x: -0.6, y: -17.0, width: 3.4, height: 1.4))
        if ms.isPermanent {
            // Cozy Santa cap on assembled snowman
            ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.17, blue: 0.20, alpha: 1).cgColor)
            let cap = CGMutablePath()
            cap.move(to: CGPoint(x: -5.0, y: -21.5)); cap.addLine(to: CGPoint(x: 2.0, y: -28.5)); cap.addLine(to: CGPoint(x: 5.0, y: -21.5)); cap.closeSubpath()
            ctx.addPath(cap); ctx.fillPath()
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(CGRect(x: -5.4, y: -22.2, width: 10.8, height: 2.0))
            ctx.fillEllipse(in: CGRect(x: 1.2, y: -29.8, width: 2.6, height: 2.6))
        }
        ctx.restoreGState()
    }

    // 2. Autonomous Cleaner Bot
    if cleanerBot.active, let w = wins.first(where: { $0.id == cleanerBot.winID && !$0.excluded }),
       let p = piles[w.id] {
        let ix = max(0, min(p.count - 1, Int(cleanerBot.relX)))
        let gx = w.rect.minX + cleanerBot.relX
        let sp = driftVerticalSpan(windowTop: w.rect.minY, menuBarH: menuBarH, ix: ix, width: p.count, pileHeight: p[ix], isDock: w.isDock)
        if !covered(CGPoint(x: gx, y: sp.upperY), above: w.zi) {
            ctx.saveGState()
            ctx.translateBy(x: gx - origin.x, y: sp.upperY - origin.y + 1)
            ctx.scaleBy(x: cleanerBot.dir, y: 1.0)
            ctx.setShadow(offset: CGSize(width: 0, height: 1.2), blur: 2.5, color: NSColor(white: 0, alpha: 0.30).cgColor)

            switch theme {
            case .snow:
                // Yellow snowplow!
                ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.78, blue: 0.14, alpha: 1).cgColor)
                ctx.addPath(CGPath(roundedRect: CGRect(x: -11, y: -9, width: 19, height: 6.5), cornerWidth: 2, cornerHeight: 2, transform: nil))
                ctx.fillPath()
                ctx.setFillColor(NSColor(calibratedRed: 0.85, green: 0.93, blue: 1.0, alpha: 0.95).cgColor)
                ctx.addPath(CGPath(roundedRect: CGRect(x: -5, y: -14.5, width: 10, height: 6), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
                ctx.fillPath()
                // Flashing amber beacon
                let blink = Int(cleanerBot.wheelPhase * 2) % 2 == 0
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.45, blue: 0.08, alpha: blink ? 1.0 : 0.45).cgColor)
                ctx.fillEllipse(in: CGRect(x: -1.5, y: -16.8, width: 3.0, height: 2.5))
                // Curved front plow blade
                ctx.setFillColor(NSColor(calibratedRed: 0.76, green: 0.82, blue: 0.89, alpha: 1).cgColor)
                ctx.fill(CGRect(x: 8, y: -8, width: 5, height: 8))
                // 4 wheels
                ctx.setFillColor(NSColor(calibratedWhite: 0.18, alpha: 1).cgColor)
                for wx in [-9.0 as CGFloat, -4.0 as CGFloat, 1.0 as CGFloat, 5.5 as CGFloat] {
                    ctx.fillEllipse(in: CGRect(x: wx, y: -3.2, width: 3.4, height: 3.4))
                }

            case .rain:
                // Yellow rubber duck gliding on puddles
                ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.82, blue: 0.14, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: -8, y: -7.5, width: 14, height: 8.5))
                ctx.fillEllipse(in: CGRect(x: 1, y: -12.5, width: 8, height: 7.5))
                ctx.setFillColor(NSColor.orange.cgColor)
                ctx.fill(CGRect(x: 8, y: -9.5, width: 4, height: 2.2))
                ctx.setFillColor(NSColor.black.cgColor)
                ctx.fillEllipse(in: CGRect(x: 5.5, y: -10.5, width: 1.4, height: 1.4))

            case .autumn:
                // Orange leaf-blower garden tractor
                ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.42, blue: 0.10, alpha: 1).cgColor)
                ctx.addPath(CGPath(roundedRect: CGRect(x: -10, y: -9, width: 16, height: 7), cornerWidth: 2, cornerHeight: 2, transform: nil))
                ctx.fillPath()
                ctx.setFillColor(NSColor(calibratedWhite: 0.18, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: -9, y: -4.5, width: 5, height: 5))
                ctx.fillEllipse(in: CGRect(x: 2, y: -3.5, width: 3.6, height: 3.6))

            case .desert:
                // Desert sand buggy
                ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.56, blue: 0.20, alpha: 1).cgColor)
                ctx.addPath(CGPath(roundedRect: CGRect(x: -10, y: -8, width: 18, height: 5.5), cornerWidth: 2, cornerHeight: 2, transform: nil))
                ctx.fillPath()
                ctx.setFillColor(NSColor(calibratedWhite: 0.18, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: -9, y: -4, width: 4.8, height: 4.8))
                ctx.fillEllipse(in: CGRect(x: 3, y: -4, width: 4.8, height: 4.8))
            }
            ctx.restoreGState()
        }
    }

    // 3. Thrown Projectiles (3D glowing snowballs / seasonal drops)
    let sbGrad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            NSColor.white.cgColor,
            NSColor(calibratedRed: 0.85, green: 0.93, blue: 1.0, alpha: 1).cgColor
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    for b in thrownProjectiles {
        if isFlakeOverExcludedFrontWindow(CGPoint(x: b.x, y: b.y)) { continue }
        ctx.saveGState()
        ctx.translateBy(x: b.x - origin.x, y: b.y - origin.y)
        if b.theme == .snow {
            ctx.setShadow(offset: .zero, blur: 6, color: NSColor(calibratedRed: 0.72, green: 0.88, blue: 1.0, alpha: 0.75).cgColor)
            let rect = CGRect(x: -b.radius, y: -b.radius, width: b.radius * 2, height: b.radius * 2)
            ctx.addEllipse(in: rect)
            ctx.clip()
            ctx.drawRadialGradient(sbGrad, startCenter: CGPoint(x: -b.radius * 0.28, y: -b.radius * 0.28), startRadius: 0.5, endCenter: .zero, endRadius: b.radius * 1.1, options: [.drawsAfterEndLocation])
        } else {
            ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: NSColor(white: 0, alpha: 0.25).cgColor)
            switch b.theme {
            case .snow: break
            case .rain: ctx.setFillColor(NSColor(calibratedRed: 0.48, green: 0.86, blue: 1.0, alpha: 0.92).cgColor)
            case .autumn: ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.44, blue: 0.12, alpha: 0.95).cgColor)
            case .desert: ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.78, blue: 0.42, alpha: 0.95).cgColor)
            }
            ctx.fillEllipse(in: CGRect(x: -b.radius, y: -b.radius, width: b.radius * 2, height: b.radius * 2))
        }
        ctx.restoreGState()
    }

    // 4. Live Events
    guard let ev = activeLiveEvent else { return }
    switch ev {
    case .santaSleigh(let x, let y, let dir, let tick):
        if !isFlakeOverExcludedFrontWindow(CGPoint(x: x, y: y)) {
            ctx.saveGState()
            ctx.translateBy(x: x - origin.x, y: y - origin.y + sin(CGFloat(tick) * 0.12) * 3.0)
            ctx.scaleBy(x: dir, y: 1.0)
            // Sleigh
            ctx.setFillColor(NSColor(calibratedRed: 0.84, green: 0.16, blue: 0.20, alpha: 0.96).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -22, y: -6, width: 18, height: 8), cornerWidth: 3, cornerHeight: 3, transform: nil))
            ctx.fillPath()
            ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.24, alpha: 1).cgColor)
            ctx.setLineWidth(1.4)
            ctx.move(to: CGPoint(x: -24, y: 3)); ctx.addLine(to: CGPoint(x: -2, y: 3)); ctx.strokePath()
            // Santa hat dot
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: -16, y: -11, width: 5, height: 5))
            // 3 tiny reindeer ahead
            ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.84, blue: 0.36, alpha: 0.7).cgColor)
            ctx.setLineWidth(0.8)
            ctx.move(to: CGPoint(x: -4, y: -2)); ctx.addLine(to: CGPoint(x: 34, y: -3)); ctx.strokePath()
            ctx.setFillColor(NSColor(calibratedRed: 0.56, green: 0.35, blue: 0.18, alpha: 1).cgColor)
            for (idx, rx) in [6.0 as CGFloat, 19.0 as CGFloat, 32.0 as CGFloat].enumerated() {
                let hop = sin(CGFloat(tick) * 0.25 + CGFloat(idx)) * 1.8
                ctx.fillEllipse(in: CGRect(x: rx, y: -6 + hop, width: 7, height: 4.5))
                ctx.fillEllipse(in: CGRect(x: rx + 5, y: -9 + hop, width: 3.5, height: 3.5))
            }
            ctx.restoreGState()
        }
    case .yeti(let wid, let relX, let tick, _):
        if let w = wins.first(where: { $0.id == wid && !$0.excluded }) {
            let gx = w.rect.minX + relX
            if !covered(CGPoint(x: gx, y: w.rect.minY), above: w.zi) {
                let pop = tick < 25 ? CGFloat(tick) / 25.0 : (tick > 125 ? CGFloat(150 - tick) / 25.0 : 1.0)
                let hop = abs(sin(CGFloat(tick) * 0.22)) * 5.0
                ctx.saveGState()
                ctx.translateBy(x: gx - origin.x, y: w.rect.minY - origin.y - hop)
                ctx.scaleBy(x: pop, y: pop)
                ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.97, blue: 1.0, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: -10, y: -18, width: 20, height: 19))
                ctx.setFillColor(NSColor(calibratedRed: 0.62, green: 0.80, blue: 0.96, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: -5.5, y: -13, width: 11, height: 7.5))
                ctx.setFillColor(NSColor.black.cgColor)
                ctx.fillEllipse(in: CGRect(x: -3.0, y: -11, width: 1.6, height: 1.6))
                ctx.fillEllipse(in: CGRect(x: 1.4, y: -11, width: 1.6, height: 1.6))
                ctx.restoreGState()
            }
        }
    case .elves(let wid, let relX, _, let tick):
        if let w = wins.first(where: { $0.id == wid && !$0.excluded }) {
            for offset in [0.0 as CGFloat, 14.0 as CGFloat] {
                let gx = w.rect.minX + relX + offset
                if covered(CGPoint(x: gx, y: w.rect.minY), above: w.zi) { continue }
                let hop = abs(sin(CGFloat(tick) * 0.24 + offset)) * 2.5
                ctx.saveGState()
                ctx.translateBy(x: gx - origin.x, y: w.rect.minY - origin.y - hop)
                ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.66, blue: 0.34, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: -4, y: -9, width: 8, height: 8.5))
                ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.82, blue: 0.72, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: -3, y: -14, width: 6, height: 5.5))
                ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.18, blue: 0.20, alpha: 1).cgColor)
                let hat = CGMutablePath()
                hat.move(to: CGPoint(x: -3.5, y: -13)); hat.addLine(to: CGPoint(x: 0, y: -19)); hat.addLine(to: CGPoint(x: 3.5, y: -13)); hat.closeSubpath()
                ctx.addPath(hat); ctx.fillPath()
                ctx.restoreGState()
            }
            if tick < 95 {
                let ballX = w.rect.minX + relX + 24
                if !covered(CGPoint(x: ballX, y: w.rect.minY), above: w.zi) {
                    let br = min(6.0, 2.5 + CGFloat(tick) * 0.04)
                    ctx.saveGState()
                    ctx.setFillColor(NSColor.white.cgColor)
                    ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: NSColor(white: 0, alpha: 0.25).cgColor)
                    ctx.fillEllipse(in: CGRect(x: ballX - origin.x - br, y: w.rect.minY - origin.y - br * 2 + 1, width: br * 2, height: br * 2))
                    ctx.restoreGState()
                }
            }
        }
    case .paperBoat(let wid, let relX, _, let tick):
        if let w = wins.first(where: { $0.id == wid && !$0.excluded }) {
            let gx = w.rect.minX + relX
            if !covered(CGPoint(x: gx, y: w.rect.minY), above: w.zi) {
                ctx.saveGState()
                ctx.translateBy(x: gx - origin.x, y: w.rect.minY - origin.y - 1)
                ctx.rotate(by: sin(CGFloat(tick) * 0.12) * 0.08)
                ctx.setFillColor(NSColor(calibratedWhite: 0.98, alpha: 0.95).cgColor)
                let hull = CGMutablePath()
                hull.move(to: CGPoint(x: -9, y: -4)); hull.addLine(to: CGPoint(x: 9, y: -4))
                hull.addLine(to: CGPoint(x: 6, y: 0)); hull.addLine(to: CGPoint(x: -6, y: 0)); hull.closeSubpath()
                ctx.addPath(hull); ctx.fillPath()
                let sail = CGMutablePath()
                sail.move(to: CGPoint(x: -4, y: -4)); sail.addLine(to: CGPoint(x: 0, y: -11)); sail.addLine(to: CGPoint(x: 4, y: -4)); sail.closeSubpath()
                ctx.addPath(sail); ctx.fillPath()
                ctx.restoreGState()
            }
        }
    case .shootingStar(let x, let y, let vx, let vy, _):
        ctx.saveGState()
        ctx.setStrokeColor(NSColor(calibratedRed: 1.0, green: 0.92, blue: 0.62, alpha: 0.9).cgColor)
        ctx.setLineWidth(2.0)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: x - origin.x - vx * 6, y: y - origin.y - vy * 6))
        ctx.addLine(to: CGPoint(x: x - origin.x, y: y - origin.y))
        ctx.strokePath()
        ctx.restoreGState()
    }
}

// MARK: - Floating Mascot Customizer Popover ("Looking sharp.") & Share Card

enum CustomizerTab: String, CaseIterable, Identifiable {
    case hat = "Шапка"
    case face = "Лицо"
    case outfit = "Одежда"
    case accessory = "Декор"
    case body = "Тело"
    case umbrella = "Зонт"
    var id: String { rawValue }
}

final class CustomizerViewModel: ObservableObject {
    @Published var tab: CustomizerTab = .hat
    @Published var headline: String = MascotStyle.customizerHeadlines.randomElement() ?? "Стиль на все 100."
    @Published var shareFeedback: String = ""

    func refreshOnShow() {
        headline = MascotStyle.customizerHeadlines.randomElement() ?? "Стиль на все 100."
        shareFeedback = ""
    }
}

final class MascotCustomizerController {
    private var panel: NSPanel?
    private let vm = CustomizerViewModel()
    var onStyleChanged: (() -> Void)?

    func toggle(near screenPoint: CGPoint? = nil) {
        if let p = panel, p.isVisible {
            p.orderOut(nil)
            return
        }
        show(near: screenPoint)
    }

    func show(near screenPoint: CGPoint? = nil) {
        vm.refreshOnShow()
        if panel == nil {
            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 326, height: 428),
                styleMask: [.titled, .closable, .nonactivatingPanel, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            p.isFloatingPanel = true
            p.level = NSWindow.Level(rawValue: 29)
            p.titleVisibility = .hidden
            p.titlebarAppearsTransparent = true
            p.isMovableByWindowBackground = true
            p.backgroundColor = .clear
            p.isOpaque = false
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.contentViewController = NSHostingController(rootView: MascotCustomizerView(
                vm: vm,
                onClose: { [weak p] in p?.orderOut(nil) },
                onChanged: { [weak self] in self?.onStyleChanged?() }
            ))
            panel = p
        }

        guard let p = panel else { return }
        let screen = NSScreen.main ?? NSScreen.screens.first
        let sf = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        var originX = sf.midX - 163
        var originY = sf.midY - 214
        if let pt = screenPoint {
            originX = min(max(sf.minX + 12, pt.x - 163), sf.maxX - 338)
            originY = min(max(sf.minY + 12, pt.y + 38), sf.maxY - 440)
        }
        p.setFrameOrigin(NSPoint(x: originX, y: originY))
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
    }
}

struct MascotCustomizerView: View {
    @ObservedObject var prefs = SnowPreferences.shared
    @ObservedObject var vm: CustomizerViewModel

    var onClose: () -> Void
    var onChanged: () -> Void

    private let hatCols = Array(repeating: GridItem(.flexible(), spacing: 7), count: 4)
    private let threeCols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
    private let twoCols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)

    var body: some View {
        VStack(spacing: 11) {
            HStack {
                Text(vm.headline)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.primary)
                Spacer()
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 5) {
                ForEach(CustomizerTab.allCases) { item in
                    tabPill(item)
                }
            }

            ScrollView(.vertical, showsIndicators: false) {
                gridContent
            }
            .frame(maxHeight: .infinity)

            if !vm.shareFeedback.isEmpty {
                Text(vm.shareFeedback)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(.green)
            }

            HStack(spacing: 8) {
                Button {
                    prefs.mascotStyle = MascotStyle()
                    onChanged()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .controlSize(.regular)
                .help("Сбросить стиль")

                Button {
                    shareMascotCard()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "paperplane.fill")
                        Text("Отправить другу!")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9)
                            .fill(Color(red: 0.16, green: 0.74, blue: 0.42))
                    )
                    .foregroundColor(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 326, height: 428)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private func tabPill(_ item: CustomizerTab) -> some View {
        let active = (vm.tab == item)
        return Button {
            vm.tab = item
        } label: {
            Text(item.rawValue)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(active ? Color.accentColor.opacity(0.24) : Color.primary.opacity(0.06))
                )
                .overlay(
                    Capsule().stroke(active ? Color.accentColor.opacity(0.7) : Color.primary.opacity(0.08), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var gridContent: some View {
        switch vm.tab {
        case .hat:
            LazyVGrid(columns: hatCols, spacing: 7) {
                ForEach(MascotHat.allCases) { hat in
                    styleCard(
                        title: hat.title,
                        selected: prefs.mascotStyle.hat == hat,
                        preview: hatPreviewImage(hat)
                    ) {
                        prefs.mascotStyle.hat = hat
                        onChanged()
                    }
                }
            }
        case .face:
            LazyVGrid(columns: threeCols, spacing: 8) {
                ForEach(MascotFace.allCases) { face in
                    styleCard(
                        title: face.title,
                        selected: prefs.mascotStyle.face == face,
                        preview: facePreviewImage(face)
                    ) {
                        prefs.mascotStyle.face = face
                        onChanged()
                    }
                }
            }
        case .outfit:
            LazyVGrid(columns: threeCols, spacing: 8) {
                ForEach(MascotOutfit.allCases) { outfit in
                    styleCard(
                        title: outfit.title,
                        selected: prefs.mascotStyle.outfit == outfit,
                        preview: outfitPreviewImage(outfit)
                    ) {
                        prefs.mascotStyle.outfit = outfit
                        onChanged()
                    }
                }
            }
        case .accessory:
            LazyVGrid(columns: threeCols, spacing: 8) {
                ForEach(MascotAccessory.allCases) { acc in
                    styleCard(
                        title: acc.title,
                        selected: prefs.mascotStyle.accessory == acc,
                        preview: accessoryPreviewImage(acc)
                    ) {
                        prefs.mascotStyle.accessory = acc
                        onChanged()
                    }
                }
            }
        case .body:
            VStack(alignment: .leading, spacing: 10) {
                Text("Вид питомца")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                LazyVGrid(columns: twoCols, spacing: 8) {
                    ForEach(PetSpecies.allCases) { sp in
                        Button {
                            prefs.mascotStyle.petSpecies = sp
                            onChanged()
                        } label: {
                            HStack(spacing: 6) {
                                Text(sp.title)
                                    .font(.system(size: 11, weight: prefs.mascotStyle.petSpecies == sp ? .semibold : .medium))
                                Spacer()
                                if prefs.mascotStyle.petSpecies == sp {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 12))
                                        .foregroundColor(.accentColor)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 9).fill(prefs.mascotStyle.petSpecies == sp ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.06)))
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(prefs.mascotStyle.petSpecies == sp ? Color.accentColor : Color.primary.opacity(0.10), lineWidth: 1.2))
                        }
                        .buttonStyle(.plain)
                    }
                }
                if prefs.mascotStyle.petSpecies == .cat {
                    Text("Порода котёнка")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                    LazyVGrid(columns: threeCols, spacing: 8) {
                        ForEach(CatBreed.allCases) { breed in
                            styleCard(
                                title: breed.title,
                                selected: prefs.mascotStyle.catBreed == breed,
                                preview: catBreedPreviewImage(breed)
                            ) {
                                prefs.mascotStyle.catBreed = breed
                                onChanged()
                            }
                        }
                    }
                }
                Text("Стиль снеговика")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.top, 2)
                LazyVGrid(columns: twoCols, spacing: 8) {
                    ForEach(SnowmanBody.allCases) { body in
                        snowmanBodyCard(body)
                    }
                }
            }
        case .umbrella:
            LazyVGrid(columns: twoCols, spacing: 8) {
                ForEach(UmbrellaSkin.allCases) { skin in
                    umbrellaCard(skin)
                }
            }
        }
    }

    private func snowmanBodyCard(_ body: SnowmanBody) -> some View {
        let cols = MascotStyleRenderer.snowmanBodyColors(for: body)
        let selected = (prefs.mascotStyle.snowmanBody == body)
        return Button {
            prefs.mascotStyle.snowmanBody = body
            onChanged()
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(LinearGradient(colors: [Color(cols.light), Color(cols.shadow)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(Circle().stroke(Color(cols.stroke), lineWidth: 1))
                    .frame(width: 22, height: 22)
                Text(body.title)
                    .font(.system(size: 11, weight: selected ? .semibold : .medium))
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Color.accentColor : Color.primary.opacity(0.10), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
    }

    private func umbrellaCard(_ skin: UmbrellaSkin) -> some View {
        let cols = MascotStyleRenderer.umbrellaColors(for: skin)
        let selected = (prefs.mascotStyle.umbrellaSkin == skin)
        return Button {
            prefs.mascotStyle.umbrellaSkin = skin
            onChanged()
        } label: {
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    Circle().fill(Color(cols.primary)).frame(width: 16, height: 16)
                    Circle().fill(Color(cols.stripe)).frame(width: 16, height: 16)
                }
                Text(skin.title)
                    .font(.system(size: 11, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Color.accentColor : Color.primary.opacity(0.10), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
    }

    private func styleCard(title: String, selected: Bool, preview: NSImage, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(nsImage: preview)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 34, height: 34)
                Text(title)
                    .font(.system(size: 9.8, weight: selected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(selected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(selected ? Color.accentColor : Color.primary.opacity(0.10), lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func renderVectorThumbnail(size: CGSize = CGSize(width: 48, height: 48), _ drawBlock: (CGContext) -> Void) -> NSImage {
        let img = NSImage(size: size)
        img.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            drawBlock(ctx)
        }
        img.unlockFocus()
        return img
    }

    private func hatPreviewImage(_ hat: MascotHat) -> NSImage {
        renderVectorThumbnail { ctx in
            if hat == .none {
                ctx.setStrokeColor(NSColor.secondaryLabelColor.cgColor)
                ctx.setLineWidth(1.8)
                ctx.strokeEllipse(in: CGRect(x: 15, y: 15, width: 18, height: 18))
                ctx.move(to: CGPoint(x: 18, y: 18)); ctx.addLine(to: CGPoint(x: 30, y: 30)); ctx.strokePath()
            } else {
                MascotStyleRenderer.drawHat(ctx, hat: hat, crownCenter: CGPoint(x: 24, y: 16), scale: 2.3)
            }
        }
    }

    private func facePreviewImage(_ face: MascotFace) -> NSImage {
        renderVectorThumbnail { ctx in
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: 10, y: 10, width: 28, height: 28))
            ctx.saveGState()
            ctx.translateBy(x: 24, y: 24)
            ctx.scaleBy(x: 2.3, y: 2.3)
            MascotStyleRenderer.drawFace(ctx, face: face, headCenter: .zero, pupilOffset: .zero, blink: false)
            ctx.restoreGState()
        }
    }

    private func accessoryPreviewImage(_ acc: MascotAccessory) -> NSImage {
        renderVectorThumbnail { ctx in
            ctx.saveGState()
            ctx.translateBy(x: 24, y: 28)
            ctx.scaleBy(x: 2.2, y: 2.2)
            MascotStyleRenderer.drawAccessory(ctx, accessory: acc, neckCenter: .zero)
            ctx.restoreGState()
        }
    }

    private func outfitPreviewImage(_ outfit: MascotOutfit) -> NSImage {
        renderVectorThumbnail { ctx in
            if outfit == .none {
                ctx.setStrokeColor(NSColor.secondaryLabelColor.cgColor)
                ctx.setLineWidth(1.8)
                ctx.strokeEllipse(in: CGRect(x: 15, y: 15, width: 18, height: 18))
                ctx.move(to: CGPoint(x: 18, y: 18)); ctx.addLine(to: CGPoint(x: 30, y: 30)); ctx.strokePath()
            } else {
                ctx.saveGState()
                ctx.translateBy(x: 24, y: 24)
                ctx.scaleBy(x: 2.2, y: 2.2)
                MascotStyleRenderer.drawOutfit(ctx, outfit: outfit, torsoCenter: .zero, width: 14.0)
                ctx.restoreGState()
            }
        }
    }

    private func catBreedPreviewImage(_ breed: CatBreed) -> NSImage {
        renderVectorThumbnail { ctx in
            let pal = MascotStyleRenderer.catPalette(for: breed)
            ctx.setFillColor(pal.fur.cgColor)
            ctx.setStrokeColor(pal.stroke.cgColor)
            ctx.setLineWidth(1.2)
            let head = CGRect(x: 11, y: 10, width: 26, height: 22)
            ctx.fillEllipse(in: head)
            ctx.strokeEllipse(in: head)

            let earColor = pal.isSiamese ? (pal.pointOrPatch ?? pal.fur).cgColor : pal.fur.cgColor
            ctx.setFillColor(earColor)
            for sx in [15.0 as CGFloat, 33.0 as CGFloat] {
                let ear = CGMutablePath()
                ear.move(to: CGPoint(x: sx - 4, y: 28))
                ear.addLine(to: CGPoint(x: sx, y: 39))
                ear.addLine(to: CGPoint(x: sx + 4, y: 28))
                ear.closeSubpath()
                ctx.addPath(ear); ctx.fillPath()
            }
            if pal.isSiamese, let pt = pal.pointOrPatch {
                ctx.setFillColor(pt.cgColor)
                ctx.fillEllipse(in: CGRect(x: 16, y: 13, width: 16, height: 11))
            } else if pal.isCalico, let pt = pal.pointOrPatch {
                ctx.setFillColor(pt.cgColor)
                ctx.fillEllipse(in: CGRect(x: 24, y: 22, width: 10, height: 8))
            }
            ctx.setFillColor(pal.eye.cgColor)
            ctx.fillEllipse(in: CGRect(x: 17, y: 19, width: 5, height: 5))
            ctx.fillEllipse(in: CGRect(x: 26, y: 19, width: 5, height: 5))
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: 18.5, y: 20, width: 2.3, height: 2.8))
            ctx.fillEllipse(in: CGRect(x: 27.5, y: 20, width: 2.3, height: 2.8))
        }
    }

    private func shareMascotCard() {
        let style = prefs.mascotStyle
        let deepLink = style.makeShareURL(theme: prefs.theme, showPet: prefs.showPet)?.absoluteString ?? "https://snowtop-chi.vercel.app"
        let cardSize = CGSize(width: 500, height: 260)
        let cardImg = renderVectorThumbnail(size: cardSize) { ctx in
            let bgGrad = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [
                    NSColor(calibratedRed: 0.05, green: 0.08, blue: 0.14, alpha: 1).cgColor,
                    NSColor(calibratedRed: 0.10, green: 0.17, blue: 0.28, alpha: 1).cgColor
                ] as CFArray,
                locations: [0, 1]
            )!
            ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: cardSize.height), end: CGPoint(x: 0, y: 0), options: [])

            // Snow hill at bottom
            ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.97, blue: 1.0, alpha: 1).cgColor)
            let hill = CGMutablePath()
            hill.move(to: CGPoint(x: 0, y: 0))
            hill.addLine(to: CGPoint(x: 0, y: 42))
            hill.addQuadCurve(to: CGPoint(x: cardSize.width, y: 36), control: CGPoint(x: cardSize.width * 0.5, y: 66))
            hill.addLine(to: CGPoint(x: cardSize.width, y: 0))
            hill.closeSubpath()
            ctx.addPath(hill); ctx.fillPath()

            // Customized Snowman preview
            let bodyCols = MascotStyleRenderer.snowmanBodyColors(for: style.snowmanBody)
            ctx.saveGState()
            ctx.translateBy(x: 92, y: 50)
            ctx.scaleBy(x: 2.9, y: 2.9)
            ctx.setFillColor(bodyCols.mid.cgColor)
            ctx.setStrokeColor(bodyCols.stroke.cgColor)
            ctx.setLineWidth(0.7)
            for b in [CGRect(x: -9.5, y: -1, width: 19, height: 16.5), CGRect(x: -7.2, y: 12, width: 14.4, height: 13), CGRect(x: -5.5, y: 22.5, width: 11, height: 10.2)] {
                ctx.fillEllipse(in: b); ctx.strokeEllipse(in: b)
            }
            MascotStyleRenderer.drawAccessory(ctx, accessory: style.accessory, neckCenter: CGPoint(x: 0, y: 23))
            MascotStyleRenderer.drawFace(ctx, face: style.face, headCenter: CGPoint(x: 0, y: 27.6), pupilOffset: .zero, blink: false)
            MascotStyleRenderer.drawHat(ctx, hat: style.hat, crownCenter: CGPoint(x: 0, y: 32.2))
            ctx.restoreGState()

            // Customized Cat preview beside Snowman
            let catPal = MascotStyleRenderer.catPalette(for: style.catBreed)
            ctx.saveGState()
            ctx.translateBy(x: 165, y: 48)
            ctx.scaleBy(x: 2.5, y: 2.5)
            ctx.setFillColor(catPal.fur.cgColor)
            ctx.fillEllipse(in: CGRect(x: -8, y: 1, width: 16, height: 14.5))
            ctx.fillEllipse(in: CGRect(x: -7, y: 13, width: 14, height: 12.5))
            ctx.setFillColor(catPal.eye.cgColor)
            ctx.fillEllipse(in: CGRect(x: -4.5, y: 18, width: 3.6, height: 3.6))
            ctx.fillEllipse(in: CGRect(x: 0.9, y: 18, width: 3.6, height: 3.6))
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: -3.5, y: 18.8, width: 1.8, height: 2.1))
            ctx.fillEllipse(in: CGRect(x: 1.9, y: 18.8, width: 1.8, height: 2.1))
            MascotStyleRenderer.drawHat(ctx, hat: style.hat, crownCenter: CGPoint(x: 0, y: 25.0), scale: 0.9)
            ctx.restoreGState()

            // Branding text
            let titleAttr: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 21, weight: .bold),
                .foregroundColor: NSColor.white
            ]
            let subAttr: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
                .foregroundColor: NSColor(calibratedRed: 0.62, green: 0.84, blue: 1.0, alpha: 1)
            ]
            NSString(string: "Мои герои в Snowtop ❄️").draw(at: NSPoint(x: 220, y: 168), withAttributes: titleAttr)
            NSString(string: "Кот: \(style.catBreed.title) · Снеговик: \(style.snowmanBody.title)").draw(at: NSPoint(x: 220, y: 138), withAttributes: subAttr)
            NSString(string: "Шапка: \(style.hat.title) · Образ: \(style.face.title)").draw(at: NSPoint(x: 220, y: 116), withAttributes: subAttr)
            NSString(string: "Скачать: snowtop-chi.vercel.app").draw(at: NSPoint(x: 220, y: 84), withAttributes: subAttr)
        }

        let pb = NSPasteboard.general
        pb.clearContents()
        let text = "Смотри моего персонажа в Snowtop! Установи бесплатно: https://snowtop-chi.vercel.app\nИмпорт стиля: \(deepLink)"
        if let tiff = cardImg.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            let item = NSPasteboardItem()
            item.setData(png, forType: .png)
            item.setString(text, forType: .string)
            pb.writeObjects([item])
        } else {
            pb.setString(text, forType: .string)
        }
        vm.shareFeedback = "Открытка и ссылка скопированы! Вставь другу (Cmd+V)."
    }
}
