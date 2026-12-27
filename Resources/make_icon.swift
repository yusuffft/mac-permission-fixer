// Draws a padlock icon and writes PNG files for each required iconset size.
// Usage: compiled by build.sh, then called with the output directory as argument.
// Explicitly sets 72 DPI on output PNGs so that iconutil --convert icns works.
import Cocoa
import CoreGraphics

// Draw a correct padlock: shackle at top, body at bottom, in a gradient rounded rect.
// All coordinates are in y-down "screen" space (origin = top-left).
// We apply a CTM flip so we can think in y-down while CoreGraphics is y-up internally.
func drawPadlock(pixels: Int) -> Data {
    let bmp = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    // Setting size == pixels gives 72 DPI, which iconutil requires.
    bmp.size = NSSize(width: Double(pixels), height: Double(pixels))

    let gctx = NSGraphicsContext(bitmapImageRep: bmp)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = gctx
    let ctx = gctx.cgContext

    let w = CGFloat(pixels)
    let h = CGFloat(pixels)

    // Flip to y-down coordinates so the layout is intuitive.
    ctx.translateBy(x: 0, y: h)
    ctx.scaleBy(x: 1, y: -1)

    // ── Background ────────────────────────────────────────────────────
    let bgColors = [
        CGColor(red: 0.18, green: 0.46, blue: 0.95, alpha: 1.0),
        CGColor(red: 0.38, green: 0.26, blue: 0.84, alpha: 1.0)
    ] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: bgColors, locations: [0, 1])!
    let cornerR = w * 0.22
    let bgPath = CGPath(roundedRect: CGRect(x: 0, y: 0, width: w, height: h),
                        cornerWidth: cornerR, cornerHeight: cornerR, transform: nil)
    ctx.addPath(bgPath)
    ctx.clip()
    // In y-down: top of image = y=0, bottom = y=h
    ctx.drawLinearGradient(gradient,
                           start: CGPoint(x: w / 2, y: 0),
                           end: CGPoint(x: w / 2, y: h),
                           options: [])

    // ── Layout constants (y-down) ─────────────────────────────────────
    let bodyW   = w * 0.60
    let bodyH   = h * 0.36
    let bodyX   = (w - bodyW) / 2
    let bodyY   = h * 0.50          // top of body, 50% from top
    let bodyR   = bodyH * 0.18

    let shackleOuter = bodyW * 0.44  // outer radius of shackle arc
    let shackleInner = shackleOuter - w * 0.08
    let shackleCX    = w / 2
    let shackleCY    = bodyY          // arc center is at top edge of body
    let legLen       = h * 0.08       // vertical legs connecting arc to body

    // ── Shackle (U-shape, top of icon, y-down: arc is in upper half) ──
    // Build the U-shaped path: outer arc (top semicircle), right leg down,
    // inner arc (top semicircle in reverse), left leg up.
    let shacklePath = CGMutablePath()

    // Start at bottom-right of outer arc
    shacklePath.move(to: CGPoint(x: shackleCX + shackleOuter, y: shackleCY))
    // Right leg up to arc start (in y-down: smaller y = higher on screen)
    shacklePath.addLine(to: CGPoint(x: shackleCX + shackleOuter, y: shackleCY - legLen))
    // Outer arc: in y-down, the top semicircle goes from angle 0 (right)
    // counterclockwise to π (left).  But CoreGraphics (after flip) has y-up,
    // so we map: y-down startAngle 0° → CG startAngle 0, clockwise = true in
    // the flipped space (since the flip negates the winding).
    // Easier: just use the actual CG angles in the flipped context.
    // After ctx.scaleBy(x:1,y:-1), CG angles 0→π clockwise draws the TOP
    // semicircle in y-down space.
    shacklePath.addArc(
        center: CGPoint(x: shackleCX, y: shackleCY - legLen),
        radius: shackleOuter,
        startAngle: 0, endAngle: .pi, clockwise: true
    )
    // Left leg back down
    shacklePath.addLine(to: CGPoint(x: shackleCX - shackleOuter, y: shackleCY))
    // Inner arc (reverse path for inner edge)
    shacklePath.addLine(to: CGPoint(x: shackleCX - shackleInner, y: shackleCY))
    shacklePath.addLine(to: CGPoint(x: shackleCX - shackleInner, y: shackleCY - legLen))
    shacklePath.addArc(
        center: CGPoint(x: shackleCX, y: shackleCY - legLen),
        radius: shackleInner,
        startAngle: .pi, endAngle: 0, clockwise: false
    )
    shacklePath.addLine(to: CGPoint(x: shackleCX + shackleInner, y: shackleCY))
    shacklePath.closeSubpath()

    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.92))
    ctx.addPath(shacklePath)
    ctx.fillPath()

    // ── Body (rectangle, y-down: occupies lower portion of icon) ──────
    let bodyPath = CGPath(
        roundedRect: CGRect(x: bodyX, y: bodyY, width: bodyW, height: bodyH),
        cornerWidth: bodyR, cornerHeight: bodyR, transform: nil
    )
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.96))
    ctx.addPath(bodyPath)
    ctx.fillPath()

    // ── Keyhole (centered in body) ─────────────────────────────────────
    let khR    = bodyH * 0.18
    let khCX   = w / 2
    let khCY   = bodyY + bodyH * 0.40   // 40% down inside the body
    let stemW  = khR * 0.65
    let stemH  = khR * 1.1

    ctx.setFillColor(CGColor(red: 0.25, green: 0.42, blue: 0.85, alpha: 1.0))
    ctx.fillEllipse(in: CGRect(x: khCX - khR, y: khCY - khR, width: khR*2, height: khR*2))
    // Stem below the circle (y-down: larger y = lower on screen)
    ctx.fill(CGRect(x: khCX - stemW/2, y: khCY + khR * 0.4, width: stemW, height: stemH))

    NSGraphicsContext.restoreGraphicsState()

    return bmp.representation(using: .png, properties: [:])!
}

let args = CommandLine.arguments

// Two modes:
//   make_icon <iconset_dir>         — write PNG files for each size (legacy, used for preview)
//   make_icon --icns <output.icns>  — write ICNS directly via CGImageDestination (bypasses iconutil)
if args.count >= 3 && args[1] == "--icns" {
    let icnsPath = args[2]
    let icnsSizes = [16, 32, 64, 128, 256, 512, 1024]
    let url = URL(fileURLWithPath: icnsPath) as CFURL
    guard let dest = CGImageDestinationCreateWithURL(url, "com.apple.icns" as CFString,
                                                      icnsSizes.count, nil) else {
        fputs("ERROR: could not create ICNS destination at \(icnsPath)\n", stderr)
        exit(1)
    }
    for size in icnsSizes {
        let png = drawPadlock(pixels: size)
        guard let src = CGImageSourceCreateWithData(png as CFData, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            fputs("ERROR: could not create CGImage for size \(size)\n", stderr)
            exit(1)
        }
        CGImageDestinationAddImage(dest, img, nil)
    }
    if CGImageDestinationFinalize(dest) {
        print("ICNS written to \(icnsPath)")
    } else {
        fputs("ERROR: CGImageDestinationFinalize failed for \(icnsPath)\n", stderr)
        exit(1)
    }
} else if args.count >= 2 {
    let iconsetDir = args[1]
    let entries: [(String, Int)] = [
        ("icon_16x16.png",      16),
        ("icon_16x16@2x.png",   32),
        ("icon_32x32.png",      32),
        ("icon_32x32@2x.png",   64),
        ("icon_128x128.png",    128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png",    256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png",    512),
        ("icon_512x512@2x.png", 1024),
    ]
    for (name, size) in entries {
        let png = drawPadlock(pixels: size)
        let path = "\(iconsetDir)/\(name)"
        do {
            try png.write(to: URL(fileURLWithPath: path))
        } catch {
            fputs("ERROR: could not write \(path): \(error)\n", stderr)
            exit(1)
        }
    }
    print("Icon PNGs written to \(iconsetDir)")
} else {
    fputs("Usage: make_icon <output.iconset>\n", stderr)
    fputs("       make_icon --icns <output.icns>\n", stderr)
    exit(1)
}
