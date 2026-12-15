import Cocoa

func renderIcon(size px: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    let s = CGFloat(px)

    // Scale everything from a 1024x1024 design grid
    ctx.scaleBy(x: s / 1024.0, y: s / 1024.0)

    // macOS Big Sur+ squircle inset (824x824 centered at 100..924, corner radius ~185)
    let card = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = CGPath(roundedRect: card, cornerWidth: 186, cornerHeight: 186, transform: nil)

    // Soft outer drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: CGColor(gray: 0, alpha: 0.35))
    ctx.setFillColor(CGColor(red: 0.05, green: 0.09, blue: 0.15, alpha: 1))
    ctx.addPath(squircle)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip inside squircle
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // Night spruce sky gradient (bottom darker, top deep twilight)
    let cs = CGColorSpaceCreateDeviceRGB()
    let skyColors = [
        CGColor(red: 0.05, green: 0.09, blue: 0.15, alpha: 1),
        CGColor(red: 0.10, green: 0.18, blue: 0.29, alpha: 1)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: skyColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
    }

    // Falling crisp snowflakes in sky
    let flakes: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (240, 760, 16, 0.85), (380, 820, 11, 0.65), (530, 770, 18, 0.9),
        (740, 810, 13, 0.7), (820, 690, 15, 0.8), (200, 630, 10, 0.55),
        (455, 685, 12, 0.75), (615, 855, 9, 0.55)
    ]
    for (fx, fy, fr, fa) in flakes {
        ctx.setFillColor(CGColor(red: 0.96, green: 0.98, blue: 1.0, alpha: fa))
        ctx.fillEllipse(in: CGRect(x: fx - fr, y: fy - fr, width: fr * 2, height: fr * 2))
    }

    // Warm macOS app window rising from bottom-left/center (160..950, y: 80..520)
    let winRect = CGRect(x: 168, y: 60, width: 790, height: 455)
    let winPath = CGPath(roundedRect: winRect, cornerWidth: 58, cornerHeight: 58, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: CGColor(gray: 0, alpha: 0.35))
    ctx.setFillColor(CGColor(red: 0.96, green: 0.95, blue: 0.92, alpha: 1))
    ctx.addPath(winPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Window header divider & traffic lights
    ctx.saveGState()
    ctx.addPath(winPath)
    ctx.clip()
    ctx.setFillColor(CGColor(red: 0.92, green: 0.91, blue: 0.88, alpha: 1))
    ctx.fill(CGRect(x: 168, y: 395, width: 790, height: 120))
    ctx.setFillColor(CGColor(red: 0.82, green: 0.81, blue: 0.78, alpha: 1))
    ctx.fill(CGRect(x: 168, y: 393, width: 790, height: 3))

    // Traffic lights
    let lights: [(CGFloat, CGColor)] = [
        (238, CGColor(red: 0.96, green: 0.37, blue: 0.34, alpha: 1)),
        (296, CGColor(red: 0.97, green: 0.74, blue: 0.24, alpha: 1)),
        (354, CGColor(red: 0.35, green: 0.79, blue: 0.34, alpha: 1))
    ]
    for (lx, col) in lights {
        ctx.setFillColor(col)
        ctx.fillEllipse(in: CGRect(x: lx - 18, y: 444 - 18, width: 36, height: 36))
    }

    // Subtle content lines inside window
    ctx.setFillColor(CGColor(red: 0.83, green: 0.84, blue: 0.86, alpha: 1))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 224, y: 312, width: 340, height: 26), cornerWidth: 13, cornerHeight: 13, transform: nil))
    ctx.fillPath()
    ctx.setFillColor(CGColor(red: 0.88, green: 0.88, blue: 0.89, alpha: 1))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 224, y: 256, width: 490, height: 22), cornerWidth: 11, cornerHeight: 11, transform: nil))
    ctx.fillPath()
    ctx.addPath(CGPath(roundedRect: CGRect(x: 224, y: 204, width: 410, height: 22), cornerWidth: 11, cornerHeight: 11, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    // Planted miniature snow shovel (tilted, planted into the snow drift at x=675, y=525)
    ctx.saveGState()
    ctx.translateBy(x: 675, y: 515)
    ctx.rotate(by: -0.28)
    ctx.setShadow(offset: CGSize(width: 6, height: -10), blur: 16, color: CGColor(gray: 0, alpha: 0.32))

    // Wooden shaft
    ctx.setStrokeColor(CGColor(red: 0.64, green: 0.43, blue: 0.23, alpha: 1))
    ctx.setLineWidth(24)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: 0, y: 40))
    ctx.addLine(to: CGPoint(x: 0, y: 235))
    ctx.strokePath()

    // Frosted metallic D-grip handle (high contrast against night sky)
    ctx.setStrokeColor(CGColor(red: 0.72, green: 0.79, blue: 0.88, alpha: 1))
    ctx.setLineWidth(20)
    let grip = CGPath(roundedRect: CGRect(x: -36, y: 228, width: 72, height: 52), cornerWidth: 20, cornerHeight: 20, transform: nil)
    ctx.addPath(grip)
    ctx.strokePath()

    // Cobalt shovel blade
    let blade = CGMutablePath()
    blade.move(to: CGPoint(x: -58, y: -14))
    blade.addLine(to: CGPoint(x: 58, y: -14))
    blade.addLine(to: CGPoint(x: 58, y: 54))
    blade.addQuadCurve(to: CGPoint(x: 18, y: 92), control: CGPoint(x: 58, y: 88))
    blade.addLine(to: CGPoint(x: -18, y: 92))
    blade.addQuadCurve(to: CGPoint(x: -58, y: 54), control: CGPoint(x: -58, y: 88))
    blade.closeSubpath()
    ctx.setFillColor(CGColor(red: 0.23, green: 0.54, blue: 0.90, alpha: 1))
    ctx.addPath(blade)
    ctx.fillPath()
    ctx.setStrokeColor(CGColor(red: 0.11, green: 0.33, blue: 0.65, alpha: 1))
    ctx.setLineWidth(8)
    ctx.addPath(blade)
    ctx.strokePath()
    ctx.restoreGState()

    // Lush snow drift resting on top of the window roof (hugging corners at x=168..924, y~515)
    let drift = CGMutablePath()
    drift.move(to: CGPoint(x: 172, y: 486))
    drift.addCurve(to: CGPoint(x: 340, y: 558), control1: CGPoint(x: 195, y: 546), control2: CGPoint(x: 270, y: 572))
    drift.addCurve(to: CGPoint(x: 560, y: 548), control1: CGPoint(x: 410, y: 544), control2: CGPoint(x: 485, y: 530))
    drift.addCurve(to: CGPoint(x: 745, y: 575), control1: CGPoint(x: 635, y: 568), control2: CGPoint(x: 690, y: 585))
    drift.addCurve(to: CGPoint(x: 924, y: 500), control1: CGPoint(x: 815, y: 562), control2: CGPoint(x: 895, y: 538))
    drift.addLine(to: CGPoint(x: 924, y: 492))
    drift.addCurve(to: CGPoint(x: 172, y: 486), control1: CGPoint(x: 680, y: 508), control2: CGPoint(x: 360, y: 504))
    drift.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 12, color: CGColor(red: 0.08, green: 0.16, blue: 0.28, alpha: 0.22))
    ctx.setFillColor(CGColor(red: 0.98, green: 0.99, blue: 1.0, alpha: 1))
    ctx.addPath(drift)
    ctx.fillPath()
    ctx.restoreGState()

    // Subtle inner rim highlight on squircle
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
    ctx.setLineWidth(6)
    ctx.addPath(squircle)
    ctx.strokePath()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])
}

let fm = FileManager.default
let iconsetDir = URL(fileURLWithPath: "build/AppIcon.iconset")
try? fm.removeItem(at: iconsetDir)
try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    if let data = renderIcon(size: px) {
        try data.write(to: iconsetDir.appendingPathComponent(name))
    }
}

try fm.createDirectory(at: URL(fileURLWithPath: "assets"), withIntermediateDirectories: true)
if let png256 = renderIcon(size: 256) {
    try png256.write(to: URL(fileURLWithPath: "assets/icon-256.png"))
}
print("Generated iconset")
