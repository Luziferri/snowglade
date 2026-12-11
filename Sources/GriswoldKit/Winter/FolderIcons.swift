import AppKit

/// Twelve festive folder icons, drawn in code and applied with one click.
public enum FolderStyle: String, CaseIterable, Identifiable {
    case snowCapped, giftBox, pineGreen, gingerbread, frostedGlass, hotCocoa
    case gingerbreadMan, fireplace, yuleLog, knitSweater, candyCane, starryNight

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .snowCapped: return "Snow-capped"
        case .giftBox: return "Gift box"
        case .pineGreen: return "Pine green"
        case .gingerbread: return "Gingerbread"
        case .frostedGlass: return "Frosted glass"
        case .hotCocoa: return "Hot cocoa"
        case .gingerbreadMan: return "Gingerbread man"
        case .fireplace: return "Fireplace"
        case .yuleLog: return "Yule log"
        case .knitSweater: return "Knit sweater"
        case .candyCane: return "Candy cane"
        case .starryNight: return "Starry night"
        }
    }

    var colors: (NSColor, NSColor) {
        func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor { NSColor(calibratedRed: r, green: g, blue: b, alpha: 1) }
        switch self {
        case .snowCapped: return (c(0.45, 0.70, 0.95), c(0.25, 0.52, 0.86))
        case .giftBox: return (c(0.90, 0.20, 0.22), c(0.68, 0.08, 0.12))
        case .pineGreen: return (c(0.20, 0.58, 0.36), c(0.08, 0.40, 0.22))
        case .gingerbread: return (c(0.78, 0.50, 0.28), c(0.58, 0.33, 0.16))
        case .frostedGlass: return (c(0.86, 0.94, 1.0), c(0.66, 0.80, 0.94))
        case .hotCocoa: return (c(0.52, 0.32, 0.22), c(0.36, 0.20, 0.13))
        case .gingerbreadMan: return (c(0.96, 0.84, 0.66), c(0.86, 0.68, 0.48))
        case .fireplace: return (c(0.72, 0.30, 0.22), c(0.50, 0.18, 0.12))
        case .yuleLog: return (c(0.46, 0.30, 0.18), c(0.30, 0.18, 0.10))
        case .knitSweater: return (c(0.80, 0.16, 0.20), c(0.60, 0.08, 0.12))
        case .candyCane: return (c(0.99, 0.98, 0.98), c(0.90, 0.90, 0.92))
        case .starryNight: return (c(0.16, 0.20, 0.46), c(0.07, 0.09, 0.26))
        }
    }
}

public enum FolderIcons {
    /// Draws the icon at 1024 × 1024 points (the size Finder asks for at most).
    public static func image(_ style: FolderStyle, side: CGFloat = 1024) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: true) { rect in
            draw(style, in: rect)
            return true
        }
    }

    /// Applies a style to folders the user picks. Returns how many changed.
    @discardableResult
    public static func apply(_ style: FolderStyle?, to urls: [URL]) -> Int {
        let icon = style.map { image($0) }
        var changed = 0
        for url in urls where NSWorkspace.shared.setIcon(icon, forFile: url.path, options: []) {
            changed += 1
        }
        return changed
    }

    /// Asks which folders to decorate.
    public static func chooseFolders() -> [URL] {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Decorate"
        panel.message = "Choose the folders to decorate"
        NSApp.activate(ignoringOtherApps: true)
        return panel.runModal() == .OK ? panel.urls : []
    }

    private static func draw(_ style: FolderStyle, in rect: CGRect) {
        let s = rect.width / 1024
        let (light, dark) = style.colors
        // Folder silhouette: a back panel with a tab, and a front panel.
        let back = NSBezierPath()
        back.move(to: CGPoint(x: 90 * s, y: 250 * s))
        back.line(to: CGPoint(x: 90 * s, y: 190 * s))
        back.curve(to: CGPoint(x: 130 * s, y: 150 * s), controlPoint1: CGPoint(x: 90 * s, y: 165 * s), controlPoint2: CGPoint(x: 105 * s, y: 150 * s))
        back.line(to: CGPoint(x: 380 * s, y: 150 * s))
        back.line(to: CGPoint(x: 450 * s, y: 215 * s))
        back.line(to: CGPoint(x: 894 * s, y: 215 * s))
        back.curve(to: CGPoint(x: 934 * s, y: 255 * s), controlPoint1: CGPoint(x: 919 * s, y: 215 * s), controlPoint2: CGPoint(x: 934 * s, y: 230 * s))
        back.line(to: CGPoint(x: 934 * s, y: 820 * s))
        back.line(to: CGPoint(x: 90 * s, y: 820 * s))
        back.close()
        dark.setFill()
        back.fill()

        let frontRect = CGRect(x: 90 * s, y: 285 * s, width: 844 * s, height: 595 * s)
        let front = NSBezierPath(roundedRect: frontRect, xRadius: 44 * s, yRadius: 44 * s)
        NSGradient(starting: light, ending: light.blended(withFraction: 0.18, of: dark) ?? light)?.draw(in: front, angle: 90)

        NSGraphicsContext.saveGraphicsState()
        front.addClip()
        decorate(style, frontRect, s)
        NSGraphicsContext.restoreGraphicsState()

        // Front edge highlight.
        NSColor.white.withAlphaComponent(0.35).setStroke()
        let edge = NSBezierPath()
        edge.move(to: CGPoint(x: 130 * s, y: 290 * s))
        edge.line(to: CGPoint(x: 894 * s, y: 290 * s))
        edge.lineWidth = 6 * s
        edge.stroke()

        if style == .snowCapped { snowCap(frontRect, s) }
    }

    private static func dot(_ c: CGPoint, _ r: CGFloat, _ color: NSColor) {
        color.setFill()
        NSBezierPath(ovalIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)).fill()
    }

    private static func snowCap(_ f: CGRect, _ s: CGFloat) {
        let cap = NSBezierPath()
        cap.move(to: CGPoint(x: f.minX - 6 * s, y: f.minY + 40 * s))
        var x = f.minX - 6 * s
        var k = 0
        while x < f.maxX + 6 * s {
            let next = x + 70 * s
            cap.curve(to: CGPoint(x: next, y: f.minY + (k % 2 == 0 ? 52 : 36) * s),
                      controlPoint1: CGPoint(x: x + 20 * s, y: f.minY + 80 * s), controlPoint2: CGPoint(x: next - 20 * s, y: f.minY + 80 * s))
            x = next
            k += 1
        }
        cap.line(to: CGPoint(x: f.maxX + 6 * s, y: f.minY - 40 * s))
        cap.curve(to: CGPoint(x: f.minX - 6 * s, y: f.minY - 30 * s),
                  controlPoint1: CGPoint(x: f.maxX - 200 * s, y: f.minY - 90 * s), controlPoint2: CGPoint(x: f.minX + 200 * s, y: f.minY - 80 * s))
        cap.close()
        NSColor.white.setFill()
        cap.fill()
        // Icicles.
        NSColor(calibratedRed: 0.85, green: 0.95, blue: 1, alpha: 0.95).setFill()
        for i in 0..<9 {
            let ix = f.minX + 70 * s + CGFloat(i) * 85 * s
            let len = CGFloat(60 + (i * 37) % 70) * s
            let ice = NSBezierPath()
            ice.move(to: CGPoint(x: ix - 14 * s, y: f.minY + 46 * s))
            ice.line(to: CGPoint(x: ix + 14 * s, y: f.minY + 46 * s))
            ice.line(to: CGPoint(x: ix, y: f.minY + 46 * s + len))
            ice.close()
            ice.fill()
        }
    }

    private static func decorate(_ style: FolderStyle, _ f: CGRect, _ s: CGFloat) {
        let mid = CGPoint(x: f.midX, y: f.midY + 20 * s)
        switch style {
        case .snowCapped:
            for i in 0..<14 {
                dot(CGPoint(x: f.minX + CGFloat((i * 211) % 800) * s + 30 * s, y: f.minY + CGFloat(140 + (i * 97) % 400) * s),
                    CGFloat(6 + i % 3 * 4) * s, NSColor.white.withAlphaComponent(0.8))
            }
        case .giftBox:
            let gold = NSColor(calibratedRed: 1, green: 0.82, blue: 0.3, alpha: 1)
            gold.setFill()
            NSBezierPath(rect: CGRect(x: f.midX - 45 * s, y: f.minY, width: 90 * s, height: f.height)).fill()
            NSBezierPath(rect: CGRect(x: f.minX, y: mid.y - 45 * s, width: f.width, height: 90 * s)).fill()
            for side: CGFloat in [-1, 1] {
                let bow = NSBezierPath(ovalIn: CGRect(x: f.midX + side * 110 * s - 90 * s, y: mid.y - 120 * s, width: 180 * s, height: 110 * s))
                bow.lineWidth = 34 * s
                gold.setStroke()
                bow.stroke()
            }
            dot(CGPoint(x: f.midX, y: mid.y - 50 * s), 42 * s, gold)
        case .pineGreen, .starryNight:
            if style == .starryNight {
                for i in 0..<26 {
                    dot(CGPoint(x: f.minX + CGFloat((i * 173) % 820) * s + 10 * s, y: f.minY + CGFloat(40 + (i * 131) % 520) * s),
                        CGFloat(3 + i % 4 * 2) * s, NSColor.white.withAlphaComponent(0.9))
                }
                star(CGPoint(x: f.maxX - 200 * s, y: f.minY + 170 * s), 90 * s, NSColor(calibratedRed: 1, green: 0.9, blue: 0.5, alpha: 1))
                dot(CGPoint(x: f.minX + 200 * s, y: f.minY + 170 * s), 70 * s, NSColor(calibratedRed: 1, green: 0.97, blue: 0.85, alpha: 1))
                dot(CGPoint(x: f.minX + 230 * s, y: f.minY + 150 * s), 64 * s, style.colors.0)
            } else {
                let tree = NSColor(calibratedRed: 0.04, green: 0.28, blue: 0.14, alpha: 1)
                tree.setFill()
                for tier in 0..<3 {
                    let t = CGFloat(tier)
                    let p = NSBezierPath()
                    p.move(to: CGPoint(x: mid.x, y: f.minY + (90 + t * 110) * s))
                    p.line(to: CGPoint(x: mid.x - (120 + t * 60) * s, y: f.minY + (260 + t * 110) * s))
                    p.line(to: CGPoint(x: mid.x + (120 + t * 60) * s, y: f.minY + (260 + t * 110) * s))
                    p.close()
                    p.fill()
                }
                star(CGPoint(x: mid.x, y: f.minY + 85 * s), 45 * s, NSColor(calibratedRed: 1, green: 0.85, blue: 0.3, alpha: 1))
                for (i, c) in [NSColor.systemRed, .systemYellow, .systemBlue, .white, .systemRed].enumerated() {
                    dot(CGPoint(x: mid.x + CGFloat(i - 2) * 60 * s, y: f.minY + CGFloat(230 + (i % 3) * 110) * s), 16 * s, c)
                }
            }
        case .gingerbread:
            icing(f.insetBy(dx: 40 * s, dy: 40 * s), s)
            for i in 0..<3 {
                dot(CGPoint(x: f.minX + CGFloat(250 + i * 170) * s, y: mid.y), 26 * s,
                    [NSColor.systemRed, .systemGreen, .systemRed][i])
            }
        case .frostedGlass:
            NSColor.white.withAlphaComponent(0.85).setStroke()
            for i in 0..<5 {
                let c = CGPoint(x: f.minX + CGFloat(120 + (i * 167) % 640) * s, y: f.minY + CGFloat(130 + (i * 113) % 380) * s)
                crystal(c, CGFloat(50 + i * 13) * s, s)
            }
        case .hotCocoa:
            let mug = NSBezierPath(roundedRect: CGRect(x: mid.x - 130 * s, y: mid.y - 90 * s, width: 230 * s, height: 220 * s), xRadius: 30 * s, yRadius: 30 * s)
            NSColor.white.setFill()
            mug.fill()
            let handle = NSBezierPath(ovalIn: CGRect(x: mid.x + 60 * s, y: mid.y - 30 * s, width: 110 * s, height: 110 * s))
            handle.lineWidth = 26 * s
            NSColor.white.setStroke()
            handle.stroke()
            NSColor(calibratedRed: 0.85, green: 0.15, blue: 0.2, alpha: 1).setFill()
            NSBezierPath(rect: CGRect(x: mid.x - 130 * s, y: mid.y + 10 * s, width: 230 * s, height: 30 * s)).fill()
            NSColor.white.withAlphaComponent(0.7).setStroke()
            for k in 0..<3 {
                let steam = NSBezierPath()
                let x = mid.x - 70 * s + CGFloat(k) * 60 * s
                steam.move(to: CGPoint(x: x, y: mid.y - 110 * s))
                steam.curve(to: CGPoint(x: x, y: mid.y - 250 * s), controlPoint1: CGPoint(x: x - 40 * s, y: mid.y - 160 * s),
                            controlPoint2: CGPoint(x: x + 40 * s, y: mid.y - 200 * s))
                steam.lineWidth = 14 * s
                steam.lineCapStyle = .round
                steam.stroke()
            }
        case .gingerbreadMan:
            let brown = NSColor(calibratedRed: 0.66, green: 0.38, blue: 0.18, alpha: 1)
            dot(CGPoint(x: mid.x, y: mid.y - 140 * s), 80 * s, brown)
            let body = NSBezierPath(roundedRect: CGRect(x: mid.x - 95 * s, y: mid.y - 80 * s, width: 190 * s, height: 220 * s), xRadius: 70 * s, yRadius: 70 * s)
            brown.setFill()
            body.fill()
            for side: CGFloat in [-1, 1] {
                let arm = NSBezierPath(roundedRect: CGRect(x: mid.x + side * 130 * s - 70 * s, y: mid.y - 60 * s, width: 140 * s, height: 70 * s), xRadius: 35 * s, yRadius: 35 * s)
                arm.fill()
                let leg = NSBezierPath(roundedRect: CGRect(x: mid.x + side * 60 * s - 40 * s, y: mid.y + 80 * s, width: 80 * s, height: 160 * s), xRadius: 40 * s, yRadius: 40 * s)
                leg.fill()
            }
            for k in 0..<3 { dot(CGPoint(x: mid.x, y: mid.y - 30 * s + CGFloat(k) * 55 * s), 14 * s, .white) }
            dot(CGPoint(x: mid.x - 28 * s, y: mid.y - 155 * s), 11 * s, .white)
            dot(CGPoint(x: mid.x + 28 * s, y: mid.y - 155 * s), 11 * s, .white)
        case .fireplace:
            NSColor(calibratedRed: 0.4, green: 0.12, blue: 0.08, alpha: 0.6).setStroke()
            var y = f.minY + 40 * s
            var row = 0
            while y < f.maxY {
                let line = NSBezierPath()
                line.move(to: CGPoint(x: f.minX, y: y))
                line.line(to: CGPoint(x: f.maxX, y: y))
                line.lineWidth = 6 * s
                line.stroke()
                var x = f.minX + (row % 2 == 0 ? 0 : 60 * s)
                while x < f.maxX {
                    let v = NSBezierPath()
                    v.move(to: CGPoint(x: x, y: y))
                    v.line(to: CGPoint(x: x, y: y + 80 * s))
                    v.lineWidth = 6 * s
                    v.stroke()
                    x += 120 * s
                }
                y += 80 * s
                row += 1
            }
            flame(mid, 150 * s)
        case .yuleLog:
            let bark = NSColor(calibratedRed: 0.30, green: 0.18, blue: 0.10, alpha: 1)
            bark.setFill()
            NSBezierPath(roundedRect: CGRect(x: f.minX + 120 * s, y: mid.y - 80 * s, width: 560 * s, height: 160 * s), xRadius: 80 * s, yRadius: 80 * s).fill()
            dot(CGPoint(x: f.minX + 680 * s, y: mid.y), 80 * s, NSColor(calibratedRed: 0.86, green: 0.68, blue: 0.44, alpha: 1))
            NSColor(calibratedRed: 0.6, green: 0.42, blue: 0.24, alpha: 1).setStroke()
            for r in [55, 35, 15] {
                let ring = NSBezierPath(ovalIn: CGRect(x: f.minX + 680 * s - CGFloat(r) * s, y: mid.y - CGFloat(r) * s, width: CGFloat(r * 2) * s, height: CGFloat(r * 2) * s))
                ring.lineWidth = 5 * s
                ring.stroke()
            }
            for k in 0..<3 {
                dot(CGPoint(x: f.minX + CGFloat(250 + k * 50) * s, y: mid.y - 95 * s), 22 * s, k == 1 ? .systemRed : NSColor(calibratedRed: 0.1, green: 0.5, blue: 0.2, alpha: 1))
            }
        case .knitSweater:
            NSColor.white.setFill()
            for row in 0..<3 {
                let y = f.minY + CGFloat(110 + row * 180) * s
                var x = f.minX
                while x < f.maxX {
                    let v = NSBezierPath()
                    v.move(to: CGPoint(x: x, y: y))
                    v.line(to: CGPoint(x: x + 30 * s, y: y + 30 * s))
                    v.line(to: CGPoint(x: x + 60 * s, y: y))
                    v.line(to: CGPoint(x: x + 60 * s, y: y + 18 * s))
                    v.line(to: CGPoint(x: x + 30 * s, y: y + 48 * s))
                    v.line(to: CGPoint(x: x, y: y + 18 * s))
                    v.close()
                    v.fill()
                    x += 60 * s
                }
            }
            for k in 0..<4 { crystalFill(CGPoint(x: f.minX + CGFloat(130 + k * 200) * s, y: f.minY + 290 * s), 46 * s, s) }
        case .candyCane:
            NSColor(calibratedRed: 0.86, green: 0.1, blue: 0.16, alpha: 1).setFill()
            var x = f.minX - f.height
            while x < f.maxX {
                let stripe = NSBezierPath()
                stripe.move(to: CGPoint(x: x, y: f.maxY))
                stripe.line(to: CGPoint(x: x + 70 * s, y: f.maxY))
                stripe.line(to: CGPoint(x: x + 70 * s + f.height, y: f.minY))
                stripe.line(to: CGPoint(x: x + f.height, y: f.minY))
                stripe.close()
                stripe.fill()
                x += 150 * s
            }
        }
    }

    private static func star(_ c: CGPoint, _ r: CGFloat, _ color: NSColor) {
        let p = NSBezierPath()
        for i in 0..<10 {
            let a = CGFloat(i) * .pi / 5 - .pi / 2
            let rr = i % 2 == 0 ? r : r * 0.45
            let pt = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
            if i == 0 { p.move(to: pt) } else { p.line(to: pt) }
        }
        p.close()
        color.setFill()
        p.fill()
    }

    private static func crystal(_ c: CGPoint, _ r: CGFloat, _ s: CGFloat) {
        for i in 0..<6 {
            let a = CGFloat(i) * .pi / 3
            let p = NSBezierPath()
            p.move(to: c)
            let end = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
            p.line(to: end)
            for t: CGFloat in [0.45, 0.72] {
                let b = CGPoint(x: c.x + cos(a) * r * t, y: c.y + sin(a) * r * t)
                for side: CGFloat in [-1, 1] {
                    p.move(to: b)
                    p.line(to: CGPoint(x: b.x + cos(a + side * 0.8) * r * 0.25, y: b.y + sin(a + side * 0.8) * r * 0.25))
                }
            }
            p.lineWidth = 7 * s
            p.lineCapStyle = .round
            p.stroke()
        }
    }

    private static func crystalFill(_ c: CGPoint, _ r: CGFloat, _ s: CGFloat) {
        NSColor.white.setStroke()
        crystal(c, r, s)
    }

    private static func icing(_ r: CGRect, _ s: CGFloat) {
        let p = NSBezierPath()
        var x = r.minX
        p.move(to: CGPoint(x: x, y: r.minY))
        var up = true
        while x < r.maxX {
            x += 40 * s
            p.line(to: CGPoint(x: x, y: r.minY + (up ? 30 : 0) * s))
            up.toggle()
        }
        p.lineWidth = 14 * s
        p.lineJoinStyle = .round
        NSColor.white.setStroke()
        p.stroke()
        let b = NSBezierPath(roundedRect: r.insetBy(dx: 30 * s, dy: 70 * s), xRadius: 40 * s, yRadius: 40 * s)
        b.lineWidth = 12 * s
        let dash: [CGFloat] = [30 * s, 22 * s]
        b.setLineDash(dash, count: 2, phase: 0)
        b.stroke()
    }

    private static func flame(_ c: CGPoint, _ h: CGFloat) {
        for (scale, color) in [(1.0, NSColor(calibratedRed: 1, green: 0.45, blue: 0.08, alpha: 1)),
                               (0.62, NSColor(calibratedRed: 1, green: 0.85, blue: 0.3, alpha: 1))] {
            let k = h * CGFloat(scale)
            let p = NSBezierPath()
            p.move(to: CGPoint(x: c.x, y: c.y + k * 0.8))
            p.curve(to: CGPoint(x: c.x, y: c.y - k * 1.2), controlPoint1: CGPoint(x: c.x - k, y: c.y + k * 0.6),
                    controlPoint2: CGPoint(x: c.x - k * 0.2, y: c.y - k * 0.4))
            p.curve(to: CGPoint(x: c.x, y: c.y + k * 0.8), controlPoint1: CGPoint(x: c.x + k * 0.5, y: c.y - k * 0.3),
                    controlPoint2: CGPoint(x: c.x + k, y: c.y + k * 0.6))
            color.setFill()
            p.fill()
        }
    }
}
