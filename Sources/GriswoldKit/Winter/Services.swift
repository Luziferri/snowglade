import AppKit
import Combine
import QuartzCore
import SwiftUI

// MARK: - Live weather (Open-Meteo: free, no key, no account)

public struct Place: Identifiable, Equatable {
    public var id: String { "\(latitude),\(longitude)" }
    public let name: String
    public let detail: String
    public let latitude: Double
    public let longitude: Double
}

public final class WeatherService: ObservableObject {
    @Published public private(set) var condition: WeatherCondition?
    @Published public private(set) var status = ""
    var onChange: (() -> Void)?

    private var timer: Timer?
    private var mode: WeatherMode = .manual
    private var latitude: Double = 0
    private var longitude: Double = 0

    public init() {}

    func configure(mode: WeatherMode, latitude: Double, longitude: Double) {
        guard mode != self.mode || latitude != self.latitude || longitude != self.longitude else { return }
        self.mode = mode
        self.latitude = latitude
        self.longitude = longitude
        timer?.invalidate()
        timer = nil
        guard mode == .live else {
            condition = nil
            status = ""
            return
        }
        guard latitude != 0 || longitude != 0 else {
            condition = nil
            status = "Choose your city"
            return
        }
        refresh()
        let timer = Timer(timeInterval: 15 * 60, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 60
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func refresh() {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.3f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.3f", longitude)),
            URLQueryItem(name: "current", value: "weather_code,is_day,precipitation,wind_speed_10m"),
        ]
        guard let url = components.url else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            struct Current: Decodable {
                let weather_code: Int
                let is_day: Int
                let precipitation: Double?
            }
            struct Response: Decodable { let current: Current }
            let decoded = data.flatMap { try? JSONDecoder().decode(Response.self, from: $0) }
            DispatchQueue.main.async {
                guard let self else { return }
                if let current = decoded?.current {
                    let condition = WeatherCondition.from(
                        wmo: current.weather_code, isDay: current.is_day == 1, precipitation: current.precipitation ?? 0
                    )
                    self.condition = condition
                    self.status = condition.title
                } else {
                    self.status = "Weather unavailable"
                }
                self.onChange?()
            }
        }.resume()
    }

    /// Looks a city up by name.
    public static func search(_ query: String, completion: @escaping ([Place]) -> Void) {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "6"),
            URLQueryItem(name: "format", value: "json"),
        ]
        guard let url = components.url else { return completion([]) }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            struct Result: Decodable {
                let name: String
                let latitude: Double
                let longitude: Double
                let country: String?
                let admin1: String?
            }
            struct Response: Decodable { let results: [Result]? }
            let results = data.flatMap { try? JSONDecoder().decode(Response.self, from: $0) }?.results ?? []
            let places = results.map {
                Place(name: $0.name, detail: [$0.admin1, $0.country].compactMap { $0 }.joined(separator: ", "),
                      latitude: $0.latitude, longitude: $0.longitude)
            }
            DispatchQueue.main.async { completion(places) }
        }.resume()
    }
}

// MARK: - Fireplace

final class FireplacePanel: NSPanel {
    init() {
        super.init(contentRect: CGRect(x: 0, y: 0, width: 170, height: 150),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = true
        level = .floating
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
    }
    override var canBecomeKey: Bool { false }
}

public final class FireplaceController {
    private var panel: FireplacePanel?
    public var onClose: (() -> Void)?

    public init() {}

    func setShown(_ shown: Bool) {
        if shown, panel == nil {
            let panel = FireplacePanel()
            let host = NSHostingView(rootView: FireplaceView(onClose: { [weak self] in self?.onClose?() }))
            host.frame = panel.contentRect(forFrameRect: panel.frame)
            panel.contentView = host
            if !panel.setFrameUsingName("Fireplace"), let screen = NSScreen.main {
                let visible = screen.visibleFrame
                panel.setFrameOrigin(CGPoint(x: visible.maxX - 260, y: visible.minY + 40))
            }
            panel.setFrameAutosaveName("Fireplace")
            panel.orderFrontRegardless()
            self.panel = panel
        } else if !shown, let panel {
            panel.orderOut(nil)
            self.panel = nil
        }
    }

    /// The hearth in global coordinates with a top-left origin, as the scenes use.
    var heatFrames: [CGRect] {
        guard let panel, panel.isVisible, let primary = NSScreen.screens.first else { return [] }
        let f = panel.frame
        return [CGRect(x: f.minX, y: primary.frame.maxY - f.maxY, width: f.width, height: f.height)]
    }
}

struct FireplaceView: View {
    var onClose: () -> Void

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
            Canvas { g, size in
                let t = context.date.timeIntervalSinceReferenceDate
                draw(&g, size: size, t: t)
            }
        }
        .frame(width: 170, height: 150)
        .contextMenu {
            Button("Put Out the Fire", action: onClose)
        }
        .help("Drag me next to a window to melt its snow")
    }

    private func draw(_ g: inout GraphicsContext, size: CGSize, t: Double) {
        let w = size.width, h = size.height
        // Glow on the floor.
        let glow = 0.55 + 0.12 * sin(t * 7) + 0.08 * sin(t * 13.3)
        g.fill(Path(ellipseIn: CGRect(x: -10, y: h - 40, width: w + 20, height: 46)),
               with: .radialGradient(Gradient(colors: [Color.orange.opacity(glow * 0.55), .clear]),
                                     center: CGPoint(x: w / 2, y: h - 18), startRadius: 0, endRadius: w * 0.6))
        // Stone surround.
        let surround = Path(roundedRect: CGRect(x: 10, y: 18, width: w - 20, height: h - 30), cornerRadius: 6)
        g.fill(surround, with: .color(Color(red: 0.55, green: 0.32, blue: 0.24)))
        for row in 0..<6 {
            for col in 0..<6 {
                let bw = (w - 20) / 5
                let x = 10 + CGFloat(col) * bw - (row % 2 == 0 ? 0 : bw / 2)
                let y = 18 + CGFloat(row) * 20
                let brick = CGRect(x: x + 1, y: y + 1, width: bw - 2, height: 18).intersection(CGRect(x: 10, y: 18, width: w - 20, height: h - 30))
                if !brick.isNull {
                    let shade = 0.5 + 0.1 * Double((row * 7 + col * 3) % 4) / 3
                    g.fill(Path(brick), with: .color(Color(red: shade + 0.12, green: shade * 0.55, blue: shade * 0.42)))
                }
            }
        }
        // Mantel.
        g.fill(Path(roundedRect: CGRect(x: 0, y: 8, width: w, height: 14), cornerRadius: 3),
               with: .color(Color(red: 0.32, green: 0.18, blue: 0.1)))
        // Firebox.
        let box = CGRect(x: 36, y: 50, width: w - 72, height: h - 62)
        var arch = Path()
        arch.move(to: CGPoint(x: box.minX, y: box.maxY))
        arch.addLine(to: CGPoint(x: box.minX, y: box.minY + 20))
        arch.addQuadCurve(to: CGPoint(x: box.maxX, y: box.minY + 20), control: CGPoint(x: box.midX, y: box.minY - 14))
        arch.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
        arch.closeSubpath()
        g.fill(arch, with: .color(Color(red: 0.08, green: 0.05, blue: 0.05)))
        // Flames.
        for i in 0..<7 {
            let fi = Double(i)
            let x = box.minX + 12 + CGFloat(fi) * (box.width - 24) / 6
            let flick = sin(t * (8 + fi) + fi * 1.7) * 0.5 + 0.5
            let height = 24 + 30 * flick * (1 - abs(fi - 3) / 5)
            var flame = Path()
            flame.move(to: CGPoint(x: x - 9, y: box.maxY - 10))
            flame.addQuadCurve(to: CGPoint(x: x + CGFloat(sin(t * 5 + fi) * 5), y: box.maxY - 10 - height),
                               control: CGPoint(x: x - 12, y: box.maxY - 10 - height * 0.5))
            flame.addQuadCurve(to: CGPoint(x: x + 9, y: box.maxY - 10),
                               control: CGPoint(x: x + 12, y: box.maxY - 10 - height * 0.5))
            g.fill(flame, with: .linearGradient(
                Gradient(colors: [Color(red: 1, green: 0.85, blue: 0.3), Color(red: 1, green: 0.35, blue: 0.05).opacity(0.9)]),
                startPoint: CGPoint(x: x, y: box.maxY), endPoint: CGPoint(x: x, y: box.maxY - height)))
        }
        // Logs.
        let log = Color(red: 0.36, green: 0.2, blue: 0.1)
        g.fill(Path(roundedRect: CGRect(x: box.minX + 6, y: box.maxY - 14, width: box.width - 12, height: 10), cornerRadius: 5), with: .color(log))
        g.fill(Path(roundedRect: CGRect(x: box.minX + 16, y: box.maxY - 22, width: box.width - 34, height: 9), cornerRadius: 4.5),
               with: .color(log.opacity(0.9)))
        // Stockings.
        for (i, colour) in [Color.red, Color.green].enumerated() {
            let x = CGFloat(22 + i * Int(w - 58))
            g.fill(Path(roundedRect: CGRect(x: x, y: 20, width: 14, height: 26), cornerRadius: 4), with: .color(colour))
            g.fill(Path(roundedRect: CGRect(x: x - 1, y: 20, width: 16, height: 7), cornerRadius: 2), with: .color(.white))
            g.fill(Path(ellipseIn: CGRect(x: x + 4, y: 38, width: 16, height: 9)), with: .color(colour))
        }
    }
}

// MARK: - Animated wallpaper

/// A layer at desktop level, below the icons, that keeps the chosen painting
/// gently alive: falling snow and a slow, warm breathing of the light.
public final class AnimatedWallpaper {
    private var windows: [NSWindow] = []
    private var shownName = ""
    private var observer: NSObjectProtocol?

    public init() {
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, !self.shownName.isEmpty else { return }
            let name = self.shownName
            self.shownName = ""
            self.update(enabled: true, imageName: name)
        }
    }

    func update(enabled: Bool, imageName: String) {
        let wanted = enabled ? imageName : ""
        guard wanted != shownName else { return }
        shownName = wanted
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        guard !wanted.isEmpty, let url = Wallpapers.cachedURL(for: wanted), let image = NSImage(contentsOf: url) else { return }
        for screen in NSScreen.screens {
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isOpaque = true
            window.ignoresMouseEvents = true
            window.isReleasedWhenClosed = false
            window.hasShadow = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            let view = NSView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.wantsLayer = true
            let root = view.layer!
            let picture = CALayer()
            picture.frame = root.bounds
            picture.contents = image
            picture.contentsGravity = .resizeAspectFill
            root.addSublayer(picture)

            let warmth = CALayer()
            warmth.frame = root.bounds
            warmth.backgroundColor = NSColor(calibratedRed: 1, green: 0.72, blue: 0.4, alpha: 1).cgColor
            warmth.compositingFilter = "softLightBlendMode"
            warmth.opacity = 0
            let breathe = CABasicAnimation(keyPath: "opacity")
            breathe.fromValue = 0.0
            breathe.toValue = 0.16
            breathe.duration = 7
            breathe.autoreverses = true
            breathe.repeatCount = .infinity
            breathe.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            warmth.add(breathe, forKey: "breathe")
            root.addSublayer(warmth)

            root.addSublayer(AnimatedWallpaper.snowEmitter(size: root.bounds.size))
            window.contentView = view
            window.orderBack(nil)
            windows.append(window)
        }
    }

    private static func snowEmitter(size: CGSize) -> CAEmitterLayer {
        let emitter = CAEmitterLayer()
        emitter.frame = CGRect(origin: .zero, size: size)
        emitter.emitterShape = .line
        emitter.emitterPosition = CGPoint(x: size.width / 2, y: size.height + 20)
        emitter.emitterSize = CGSize(width: size.width * 1.2, height: 1)
        let cell = CAEmitterCell()
        cell.contents = flakeImage()
        cell.birthRate = Float(size.width / 70)
        cell.lifetime = Float(size.height / 30)
        cell.velocity = 34
        cell.velocityRange = 16
        cell.emissionLongitude = -.pi / 2
        cell.emissionRange = 0.25
        cell.xAcceleration = 3
        cell.scale = 0.35
        cell.scaleRange = 0.25
        cell.alphaRange = 0.4
        cell.spinRange = 1
        emitter.emitterCells = [cell]
        return emitter
    }

    private static func flakeImage() -> CGImage? {
        let side = 24
        guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let colors = [CGColor(gray: 1, alpha: 1), CGColor(gray: 1, alpha: 0)] as CFArray
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.35, 1])!
        ctx.drawRadialGradient(gradient, startCenter: CGPoint(x: 12, y: 12), startRadius: 0,
                               endCenter: CGPoint(x: 12, y: 12), endRadius: 12, options: [])
        return ctx.makeImage()
    }
}
