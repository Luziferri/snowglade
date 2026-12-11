import AppKit
import CoreGraphics
import Foundation

/// Winter landscapes painted in code, so they ship with the app and are ours to use.
/// Eight are there from the start; three more are hidden in Santa's presents.
public struct WallpaperRecipe: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let secret: Bool
    let skyTop: (CGFloat, CGFloat, CGFloat)
    let skyBottom: (CGFloat, CGFloat, CGFloat)
    let light: (x: CGFloat, y: CGFloat, r: CGFloat, color: (CGFloat, CGFloat, CGFloat), glow: CGFloat)?
    let stars: Int
    let aurora: Bool
    let mountains: [(CGFloat, CGFloat, CGFloat)]
    let lake: Bool
    let pines: Int
    let birches: Int
    let village: Int
    let snowfall: Int
    let ground: (CGFloat, CGFloat, CGFloat)
    let seed: UInt64

    public static func == (a: WallpaperRecipe, b: WallpaperRecipe) -> Bool { a.id == b.id }
}

public enum Wallpapers {
    public static let all: [WallpaperRecipe] = [
        WallpaperRecipe(id: "blue-hour", title: "Blue Hour", secret: false,
                        skyTop: (0.10, 0.16, 0.34), skyBottom: (0.52, 0.62, 0.80),
                        light: (0.72, 0.30, 0.035, (1, 0.97, 0.88), 0.25), stars: 120, aurora: false,
                        mountains: [(0.33, 0.42, 0.62), (0.22, 0.30, 0.48)], lake: false, pines: 26, birches: 0,
                        village: 5, snowfall: 260, ground: (0.80, 0.86, 0.96), seed: 11),
        WallpaperRecipe(id: "pine-ridge", title: "Pine Ridge", secret: false,
                        skyTop: (0.55, 0.70, 0.86), skyBottom: (0.94, 0.95, 0.97),
                        light: (0.25, 0.22, 0.05, (1, 1, 0.95), 0.4), stars: 0, aurora: false,
                        mountains: [(0.70, 0.78, 0.88), (0.52, 0.62, 0.74), (0.36, 0.46, 0.56)], lake: false,
                        pines: 60, birches: 0, village: 0, snowfall: 120, ground: (0.96, 0.97, 1.0), seed: 22),
        WallpaperRecipe(id: "frozen-lake", title: "Frozen Lake", secret: false,
                        skyTop: (0.30, 0.42, 0.66), skyBottom: (0.96, 0.78, 0.66),
                        light: (0.5, 0.52, 0.06, (1, 0.8, 0.55), 0.55), stars: 0, aurora: false,
                        mountains: [(0.55, 0.52, 0.66), (0.38, 0.38, 0.52)], lake: true, pines: 30, birches: 0,
                        village: 0, snowfall: 60, ground: (0.92, 0.88, 0.92), seed: 33),
        WallpaperRecipe(id: "hunters-hill", title: "Hunters' Hill", secret: false,
                        skyTop: (0.50, 0.60, 0.58), skyBottom: (0.78, 0.82, 0.76),
                        light: nil, stars: 0, aurora: false,
                        mountains: [(0.56, 0.62, 0.60), (0.42, 0.48, 0.46)], lake: true, pines: 18, birches: 0,
                        village: 9, snowfall: 0, ground: (0.90, 0.92, 0.88), seed: 44),
        WallpaperRecipe(id: "birch-sunset", title: "Birch at Sunset", secret: false,
                        skyTop: (0.38, 0.30, 0.52), skyBottom: (1.0, 0.66, 0.42),
                        light: (0.62, 0.62, 0.07, (1, 0.72, 0.4), 0.7), stars: 0, aurora: false,
                        mountains: [(0.48, 0.36, 0.48)], lake: false, pines: 0, birches: 14, village: 0,
                        snowfall: 40, ground: (0.98, 0.84, 0.78), seed: 55),
        WallpaperRecipe(id: "sunny-day", title: "Sunny Winter Day", secret: false,
                        skyTop: (0.26, 0.52, 0.86), skyBottom: (0.78, 0.89, 0.98),
                        light: (0.82, 0.18, 0.05, (1, 1, 0.92), 0.5), stars: 0, aurora: false,
                        mountains: [(0.76, 0.84, 0.94)], lake: false, pines: 12, birches: 6, village: 3,
                        snowfall: 0, ground: (1.0, 1.0, 1.0), seed: 66),
        WallpaperRecipe(id: "evening-snow", title: "Evening Snow", secret: false,
                        skyTop: (0.20, 0.22, 0.30), skyBottom: (0.48, 0.48, 0.54),
                        light: nil, stars: 0, aurora: false,
                        mountains: [(0.36, 0.36, 0.42)], lake: false, pines: 20, birches: 0, village: 7,
                        snowfall: 700, ground: (0.78, 0.78, 0.82), seed: 77),
        WallpaperRecipe(id: "into-the-pines", title: "Into the Pines", secret: false,
                        skyTop: (0.42, 0.50, 0.62), skyBottom: (0.86, 0.80, 0.76),
                        light: (0.5, 0.45, 0.05, (1, 0.88, 0.7), 0.6), stars: 0, aurora: false,
                        mountains: [], lake: false, pines: 90, birches: 0, village: 0, snowfall: 90,
                        ground: (0.94, 0.92, 0.94), seed: 88),
        // Secret: hidden in Santa's presents.
        WallpaperRecipe(id: "aurora-valley", title: "Aurora Valley", secret: true,
                        skyTop: (0.02, 0.04, 0.12), skyBottom: (0.06, 0.16, 0.24),
                        light: nil, stars: 400, aurora: true,
                        mountains: [(0.10, 0.16, 0.24), (0.06, 0.10, 0.16)], lake: true, pines: 34, birches: 0,
                        village: 0, snowfall: 0, ground: (0.62, 0.72, 0.82), seed: 99),
        WallpaperRecipe(id: "candle-town", title: "Candle Town", secret: true,
                        skyTop: (0.06, 0.07, 0.18), skyBottom: (0.24, 0.20, 0.36),
                        light: (0.2, 0.2, 0.03, (1, 0.98, 0.9), 0.3), stars: 180, aurora: false,
                        mountains: [(0.16, 0.16, 0.28)], lake: false, pines: 16, birches: 0, village: 22,
                        snowfall: 200, ground: (0.66, 0.68, 0.82), seed: 111),
        WallpaperRecipe(id: "midnight-star", title: "Midnight Star", secret: true,
                        skyTop: (0.03, 0.03, 0.10), skyBottom: (0.14, 0.12, 0.30),
                        light: (0.5, 0.16, 0.012, (1, 0.95, 0.75), 1.0), stars: 600, aurora: false,
                        mountains: [(0.12, 0.10, 0.24), (0.08, 0.07, 0.16)], lake: false, pines: 22, birches: 0,
                        village: 4, snowfall: 0, ground: (0.56, 0.58, 0.76), seed: 122),
    ]

    public static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Snowglade/Wallpapers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: Secrets

    private static let unlockedKey = "wallpapers.unlocked"
    private static let pendingKey = "wallpapers.pendingGift"

    public static var unlocked: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: unlockedKey) ?? [])
    }

    public static var available: [WallpaperRecipe] {
        let open = unlocked
        return all.filter { !$0.secret || open.contains($0.id) }
    }

    /// A present waiting to be opened, if Santa has left one.
    public static var pendingGift: String? {
        UserDefaults.standard.string(forKey: pendingKey)
    }

    /// Called when Santa flies over: the next hidden painting goes into a present.
    @discardableResult
    public static func santaLeftGift() -> Bool {
        guard pendingGift == nil,
              let next = all.first(where: { $0.secret && !unlocked.contains($0.id) }) else { return false }
        UserDefaults.standard.set(next.id, forKey: pendingKey)
        return true
    }

    /// Opens the present: the painting joins the collection.
    public static func openGift() -> WallpaperRecipe? {
        guard let id = pendingGift, let recipe = all.first(where: { $0.id == id }) else { return nil }
        var open = unlocked
        open.insert(id)
        UserDefaults.standard.set(Array(open), forKey: unlockedKey)
        UserDefaults.standard.removeObject(forKey: pendingKey)
        return recipe
    }

    // MARK: Files

    public static func cachedURL(for id: String) -> URL? {
        let url = directory.appendingPathComponent("\(id).png")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Renders (once, at the largest display's native size, up to 5K) and returns the file.
    public static func render(_ recipe: WallpaperRecipe) -> URL? {
        let url = directory.appendingPathComponent("\(recipe.id).png")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        var width = 2560, height = 1600
        for screen in NSScreen.screens {
            let w = Int(screen.frame.width * screen.backingScaleFactor)
            let h = Int(screen.frame.height * screen.backingScaleFactor)
            if w * h > width * height { width = w; height = h }
        }
        width = min(width, 5120)
        height = min(height, 3200)
        guard let image = paint(recipe, width: width, height: height) else { return nil }
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .png, properties: [:]) else { return nil }
        do { try data.write(to: url) } catch { return nil }
        return url
    }

    public static func thumbnail(_ recipe: WallpaperRecipe) -> NSImage? {
        guard let image = paint(recipe, width: 320, height: 200) else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: 160, height: 100))
    }

    /// Sets the painting on every display.
    @discardableResult
    public static func apply(_ recipe: WallpaperRecipe) -> Bool {
        guard let url = render(recipe) else { return false }
        var ok = true
        for screen in NSScreen.screens {
            do { try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:]) } catch { ok = false }
        }
        return ok
    }

    // MARK: Painting

    static func paint(_ r: WallpaperRecipe, width: Int, height: Int) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Draw with a top-left origin, y down.
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        let W = CGFloat(width), H = CGFloat(height)
        let u = H / 1000
        var rng = PaintRNG(seed: r.seed)
        let horizon = H * (r.lake ? 0.58 : 0.66)

        func color(_ c: (CGFloat, CGFloat, CGFloat), _ a: CGFloat = 1) -> CGColor {
            CGColor(red: c.0, green: c.1, blue: c.2, alpha: a)
        }
        func mix(_ a: (CGFloat, CGFloat, CGFloat), _ b: (CGFloat, CGFloat, CGFloat), _ t: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
            (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
        }
        let space = CGColorSpaceCreateDeviceRGB()

        // Sky.
        let sky = CGGradient(colorsSpace: space, colors: [color(r.skyTop), color(r.skyBottom)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: horizon), options: [.drawsAfterEndLocation])

        // Stars.
        for _ in 0..<r.stars {
            let p = CGPoint(x: rng.next() * W, y: rng.next() * horizon * 0.85)
            let s = (0.6 + rng.next() * 1.8) * u
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.4 + rng.next() * 0.6))
            ctx.fillEllipse(in: CGRect(x: p.x - s / 2, y: p.y - s / 2, width: s, height: s))
        }

        // Aurora.
        if r.aurora {
            ctx.saveGState()
            ctx.setBlendMode(.screen)
            for band in 0..<5 {
                let path = CGMutablePath()
                let base = horizon * (0.18 + CGFloat(band) * 0.05)
                path.move(to: CGPoint(x: -50, y: base))
                var x: CGFloat = -50
                while x < W + 50 {
                    x += 20 * u
                    path.addLine(to: CGPoint(x: x, y: base + sin(x / (180 * u) + CGFloat(band)) * 60 * u
                                             + sin(x / (61 * u)) * 14 * u))
                }
                ctx.addPath(path)
                ctx.setLineWidth((70 - CGFloat(band) * 8) * u)
                ctx.setStrokeColor(CGColor(red: 0.15 + CGFloat(band) * 0.1, green: 1, blue: 0.55, alpha: 0.16))
                ctx.setShadow(offset: .zero, blur: 40 * u, color: CGColor(red: 0.2, green: 1, blue: 0.6, alpha: 0.6))
                ctx.strokePath()
            }
            ctx.restoreGState()
        }

        // Sun or moon, with a glow.
        if let l = r.light {
            let c = CGPoint(x: l.x * W, y: l.y * H)
            let radius = l.r * H
            let glow = CGGradient(colorsSpace: space, colors: [color(l.color, l.glow), color(l.color, 0)] as CFArray,
                                  locations: [0, 1])!
            ctx.drawRadialGradient(glow, startCenter: c, startRadius: radius, endCenter: c, endRadius: radius * 9, options: [])
            ctx.setFillColor(color(l.color))
            ctx.fillEllipse(in: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2))
        }

        // Mountain ranges, far to near.
        for (i, m) in r.mountains.enumerated() {
            let fi = CGFloat(i)
            let path = CGMutablePath()
            let base = horizon - (CGFloat(r.mountains.count) - fi) * 40 * u
            let amp = (220 - fi * 50) * u
            path.move(to: CGPoint(x: 0, y: H))
            var x: CGFloat = 0
            var ridge: [CGPoint] = []
            let phase = rng.next() * 10
            while x <= W + 10 {
                let y = base - amp * (0.55 + 0.30 * sin(x / (W * 0.18) + phase) + 0.15 * sin(x / (W * 0.047) + phase * 2))
                    - abs(sin(x / (W * 0.09) + phase)) * amp * 0.25
                ridge.append(CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x, y: y))
                x += 8 * u
            }
            path.addLine(to: CGPoint(x: W, y: H))
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setFillColor(color(m))
            ctx.fillPath()
            // Snow on the peaks: a lighter band hugging the ridge.
            let cap = CGMutablePath()
            cap.addLines(between: ridge)
            ctx.addPath(cap)
            ctx.setLineWidth(3.5 * u)
            ctx.setStrokeColor(color(mix(m, (1, 1, 1), 0.35), 0.45))
            ctx.strokePath()
            // Atmospheric haze toward the horizon.
            let haze = CGGradient(colorsSpace: space, colors: [color(r.skyBottom, 0), color(r.skyBottom, 0.35)] as CFArray,
                                  locations: [0, 1])!
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            ctx.drawLinearGradient(haze, start: CGPoint(x: 0, y: base - amp), end: CGPoint(x: 0, y: horizon), options: [])
            ctx.restoreGState()
        }

        // Lake with reflections.
        if r.lake {
            let lakeTop = horizon
            let lakeBottom = H * 0.74
            let water = CGGradient(colorsSpace: space,
                                   colors: [color(mix(r.skyBottom, (0.6, 0.7, 0.8), 0.4)), color(mix(r.skyTop, (0.7, 0.8, 0.9), 0.3))] as CFArray,
                                   locations: [0, 1])!
            ctx.saveGState()
            ctx.clip(to: CGRect(x: 0, y: lakeTop, width: W, height: lakeBottom - lakeTop))
            ctx.drawLinearGradient(water, start: CGPoint(x: 0, y: lakeTop), end: CGPoint(x: 0, y: lakeBottom), options: [])
            for _ in 0..<120 {
                let y = lakeTop + rng.next() * (lakeBottom - lakeTop)
                let x = rng.next() * W
                ctx.setFillColor(CGColor(gray: 1, alpha: 0.08 + rng.next() * 0.1))
                ctx.fill(CGRect(x: x, y: y, width: (40 + rng.next() * 160) * u, height: 1.5 * u))
            }
            if let l = r.light {
                let c = CGPoint(x: l.x * W, y: lakeTop + (lakeTop - l.y * H) * 0.4)
                ctx.setFillColor(color(l.color, 0.25))
                for k in 0..<12 {
                    let w = (120 - CGFloat(k) * 8) * u
                    ctx.fill(CGRect(x: c.x - w / 2, y: c.y + CGFloat(k) * 9 * u, width: w, height: 2.5 * u))
                }
            }
            ctx.restoreGState()
        }

        // Snowy ground: two rolling hills.
        let groundTop = r.lake ? H * 0.72 : horizon
        for layer in 0..<2 {
            let path = CGMutablePath()
            let fl = CGFloat(layer)
            let base = groundTop + fl * 90 * u
            path.move(to: CGPoint(x: 0, y: H))
            var x: CGFloat = 0
            let phase = rng.next() * 8
            while x <= W + 10 {
                path.addLine(to: CGPoint(x: x, y: base + sin(x / (W * 0.2) + phase) * 30 * u))
                x += 10 * u
            }
            path.addLine(to: CGPoint(x: W, y: H))
            path.closeSubpath()
            let shade = mix(r.ground, r.skyTop, layer == 0 ? 0.18 : 0.04)
            let g = CGGradient(colorsSpace: space, colors: [color(shade), color(mix(shade, r.skyTop, 0.12))] as CFArray,
                               locations: [0, 1])!
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: base - 30 * u), end: CGPoint(x: 0, y: H), options: [])
            ctx.restoreGState()
        }

        // Village: little houses with warm windows.
        let treeDark = mix(r.skyTop, (0.05, 0.12, 0.10), 0.7)
        for i in 0..<r.village {
            let x = W * (0.08 + rng.next() * 0.84)
            let s = (26 + rng.next() * 22) * u * (1 + CGFloat(i % 3) * 0.15)
            let y = groundTop + 8 * u + rng.next() * 40 * u
            let wall = mix((0.45, 0.28, 0.22), r.skyTop, 0.35)
            ctx.setFillColor(color(wall))
            ctx.fill(CGRect(x: x - s, y: y - s * 1.2, width: s * 2, height: s * 1.2))
            let roof = CGMutablePath()
            roof.move(to: CGPoint(x: x - s * 1.25, y: y - s * 1.15))
            roof.addLine(to: CGPoint(x: x, y: y - s * 2.1))
            roof.addLine(to: CGPoint(x: x + s * 1.25, y: y - s * 1.15))
            roof.closeSubpath()
            ctx.addPath(roof)
            ctx.setFillColor(color(mix(r.ground, (1, 1, 1), 0.5)))
            ctx.fillPath()
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 14 * u, color: CGColor(red: 1, green: 0.7, blue: 0.3, alpha: 0.9))
            ctx.setFillColor(CGColor(red: 1, green: 0.78, blue: 0.38, alpha: 1))
            ctx.fill(CGRect(x: x - s * 0.55, y: y - s * 0.85, width: s * 0.4, height: s * 0.4))
            ctx.fill(CGRect(x: x + s * 0.15, y: y - s * 0.85, width: s * 0.4, height: s * 0.4))
            ctx.restoreGState()
        }

        // Pines, back to front so nearer ones overlap.
        var pines: [(CGFloat, CGFloat, CGFloat)] = []
        for _ in 0..<r.pines {
            let depth = rng.next()
            pines.append((rng.next() * W, groundTop + depth * (H - groundTop) * 0.7, (60 + depth * 200) * u))
        }
        for (x, y, h) in pines.sorted(by: { $0.1 < $1.1 }) {
            let depth = min(max((y - groundTop) / max(H - groundTop, 1), 0), 1)
            let tone = mix(mix(r.skyBottom, treeDark, 0.55), treeDark, depth)
            ctx.setFillColor(color(mix(tone, (0.2, 0.1, 0.05), 0.4)))
            ctx.fill(CGRect(x: x - h * 0.03, y: y - h * 0.15, width: h * 0.06, height: h * 0.15))
            for tier in 0..<4 {
                let t = CGFloat(tier)
                let top = y - h * (1 - t * 0.2)
                let bottom = y - h * (0.42 - t * 0.12)
                let half = h * (0.16 + t * 0.06)
                let tri = CGMutablePath()
                tri.move(to: CGPoint(x: x, y: top))
                tri.addLine(to: CGPoint(x: x - half, y: bottom))
                tri.addLine(to: CGPoint(x: x + half, y: bottom))
                tri.closeSubpath()
                ctx.addPath(tri)
                ctx.setFillColor(color(tone))
                ctx.fillPath()
                // Snow on each tier.
                let snow = CGMutablePath()
                snow.move(to: CGPoint(x: x - half * 0.9, y: bottom - 1))
                snow.addQuadCurve(to: CGPoint(x: x + half * 0.9, y: bottom - 1), control: CGPoint(x: x, y: bottom - h * 0.07))
                snow.addLine(to: CGPoint(x: x + half, y: bottom + 2 * u))
                snow.addLine(to: CGPoint(x: x - half, y: bottom + 2 * u))
                snow.closeSubpath()
                ctx.addPath(snow)
                ctx.setFillColor(color(mix(r.ground, (1, 1, 1), 0.3), 0.95))
                ctx.fillPath()
            }
        }

        // Birches.
        for i in 0..<r.birches {
            let x = W * (0.05 + CGFloat(i) / CGFloat(max(r.birches, 1)) * 0.9 + (rng.next() - 0.5) * 0.04)
            let w = (10 + rng.next() * 12) * u
            let bottom = H * (0.82 + rng.next() * 0.15)
            ctx.setFillColor(CGColor(red: 0.95, green: 0.93, blue: 0.9, alpha: 1))
            ctx.fill(CGRect(x: x - w / 2, y: 0, width: w, height: bottom))
            ctx.setFillColor(CGColor(red: 0.12, green: 0.1, blue: 0.1, alpha: 0.85))
            var y: CGFloat = 20 * u
            while y < bottom {
                ctx.fill(CGRect(x: x - w / 2, y: y, width: w * (0.3 + rng.next() * 0.5), height: (2 + rng.next() * 4) * u))
                y += (18 + rng.next() * 40) * u
            }
            if let l = r.light {
                ctx.setFillColor(color(l.color, 0.35))
                ctx.fill(CGRect(x: x + w * 0.1, y: 0, width: w * 0.4, height: bottom))
            }
        }

        // Falling snow.
        for _ in 0..<r.snowfall {
            let p = CGPoint(x: rng.next() * W, y: rng.next() * H)
            let s = (1.5 + rng.next() * 4.5) * u
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.5 + rng.next() * 0.45))
            ctx.fillEllipse(in: CGRect(x: p.x - s / 2, y: p.y - s / 2, width: s, height: s))
        }

        // A painter's grain, so flat fills read as paint rather than vector art.
        let grain = Int(W * H / 900)
        for _ in 0..<grain {
            let p = CGPoint(x: rng.next() * W, y: rng.next() * H)
            ctx.setFillColor(CGColor(gray: rng.next() > 0.5 ? 1 : 0, alpha: 0.035))
            ctx.fill(CGRect(x: p.x, y: p.y, width: (2 + rng.next() * 8) * u, height: 1.2 * u))
        }
        return ctx.makeImage()
    }
}

struct PaintRNG {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> CGFloat {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return CGFloat(state % 1_000_000) / 1_000_000
    }
}
