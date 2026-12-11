import Metal
import AppKit
import Combine
import IOKit.ps
import simd

/// Runs the show: one overlay per display, the shared window tracker and
/// director, and the rules for when to draw fast, slow, or not at all.
public final class OverlayManager {
    public let settings: Settings
    public let director = Director()
    let tracker = WindowTracker()
    private let renderer: Renderer?
    private let audio = Jingle()
    private var controllers: [CGDirectDisplayID: OverlayController] = [:]
    private var cancellables: Set<AnyCancellable> = []
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var housekeeping: Timer?
    private let epoch = CACurrentMediaTime()

    private var displaysAsleep = false
    private var sessionInactive = false
    private var screenLocked = false
    private var onBattery = false
    private var lastPowerCheck: Double = -100
    private var seenGeneration = -1
    private var frameStamp: Double = -1
    private var appliedMainOnly = false

    public let weather = WeatherService()
    public let fireplace = FireplaceController()
    public let wallpaper = AnimatedWallpaper()
    private var thermalHot = false

    /// The settings the simulation runs on: the user's, adjusted for the weather.
    var effectiveConfig: Config {
        var c = settings.config.applying(director.weather)
        if !Licensing.isActive { c.windowLights = false }
        return c
    }

    private(set) var cursor: CGPoint?
    private(set) var cursorVelocity: SIMD2<Float> = .zero
    private var cursorStamp: Double = 0

    public init(settings: Settings) {
        self.settings = settings
        renderer = Renderer()
        director.scenes = { [weak self] in self?.controllers.values.map(\.scene) ?? [] }
        director.desktopBounds = { [weak self] in
            self?.controllers.values.reduce(CGRect.null) { $0.union($1.scene.frame) } ?? .zero
        }
        director.onSound = { [weak self] cue in
            guard let self, self.settings.config.soundEnabled else { return }
            self.audio.play(cue, volume: Float(self.settings.config.volume))
        }
    }

    public var isAvailable: Bool { renderer != nil }

    /// Seconds since launch. Kept relative so single-precision time stays smooth.
    func now() -> Double { CACurrentMediaTime() - epoch }

    public func start() {
        guard renderer != nil else { return }
        rebuildScreens()

        let centre = NotificationCenter.default
        observe(centre, NSApplication.didChangeScreenParametersNotification) { [weak self] in
            self?.rebuildScreens()
        }
        observe(centre, .NSProcessInfoPowerStateDidChange) { [weak self] in self?.refresh() }
        observe(centre, ProcessInfo.thermalStateDidChangeNotification) { [weak self] in self?.refresh() }
        weather.onChange = { [weak self] in self?.refresh() }

        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.screensDidSleepNotification) { [weak self] in
            self?.displaysAsleep = true
            self?.refresh()
        }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { [weak self] in
            self?.displaysAsleep = false
            self?.refresh()
        }
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { [weak self] in
            self?.sessionInactive = true
            self?.refresh()
        }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { [weak self] in
            self?.sessionInactive = false
            self?.refresh()
        }
        observe(workspace, NSWorkspace.activeSpaceDidChangeNotification) { [weak self] in
            self?.syncWindows(force: true)
            self?.refresh()
        }
        let distributed = DistributedNotificationCenter.default()
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { [weak self] in
            self?.screenLocked = true
            self?.refresh()
        }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in
            self?.screenLocked = false
            self?.refresh()
        }

        settings.$config
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.configChanged() }
            .store(in: &cancellables)

        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        housekeeping = timer
        configChanged()
    }

    private func observe(_ centre: NotificationCenter, _ name: Notification.Name, _ handler: @escaping () -> Void) {
        let token = centre.addObserver(forName: name, object: nil, queue: .main) { _ in handler() }
        observers.append((centre, token))
    }

    public func stop() {
        housekeeping?.invalidate()
        housekeeping = nil
        tracker.stop()
        observers.forEach { $0.0.removeObserver($0.1) }
        observers.removeAll()
        cancellables.removeAll()
        controllers.values.forEach { $0.close() }
        controllers.removeAll()
    }

    // MARK: Displays

    private func rebuildScreens() {
        guard let renderer else { return }
        var wanted: [CGDirectDisplayID: NSScreen] = [:]
        let mainOnly = settings.config.mainDisplayOnly
        for (index, screen) in NSScreen.screens.enumerated() {
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            else { continue }
            // screens[0] is the display with the menu bar.
            if mainOnly, index != 0 { continue }
            wanted[CGDirectDisplayID(number.uint32Value)] = screen
        }
        for (id, controller) in controllers where wanted[id] == nil {
            controller.close()
            controllers[id] = nil
        }
        for (id, screen) in wanted {
            if let existing = controllers[id] {
                existing.update(screen: screen)
            } else {
                controllers[id] = OverlayController(screen: screen, displayID: id, renderer: renderer, manager: self)
            }
        }
        syncWindows(force: true)
        refresh()
    }

    // MARK: Per-frame hooks (called by each display)

    /// Advances the things every display shares, once per instant.
    func beginFrame(now: Double) {
        // Displays draw a few milliseconds apart; treat those as the same instant.
        guard now - frameStamp > 0.004 else { return }
        frameStamp = now
        let config = settings.config
        let licensed = Licensing.isActive
        director.weather = licensed ? (config.fixedWeather ?? weather.condition ?? .snow(1)) : .snow(1)
        let pointer = CGEvent(source: nil)?.location
        director.setInput(
            pointer: pointer.map { SIMD2(Float($0.x), Float($0.y)) },
            optionHeld: licensed && NSEvent.modifierFlags.contains(.option),
            heat: licensed ? fireplace.heatFrames : []
        )
        director.advance(now: now, config: config)
        updateCursor(now: now, enabled: config.cursorPlay && config.snowEnabled)
        if tracker.generation != seenGeneration { syncWindows(force: false) }
    }

    private func updateCursor(now: Double, enabled: Bool) {
        guard enabled, let location = CGEvent(source: nil)?.location else {
            cursor = nil
            cursorVelocity = .zero
            return
        }
        let dt = now - cursorStamp
        if let previous = cursor, dt > 0.0005, dt < 0.25 {
            let instant = SIMD2<Float>(Float(location.x - previous.x), Float(location.y - previous.y)) / Float(dt)
            let limited = simd_clamp(instant, SIMD2(repeating: -2600), SIMD2(repeating: 2600))
            cursorVelocity += (limited - cursorVelocity) * min(Float(dt) * 14, 1)
        } else {
            cursorVelocity = .zero
        }
        cursor = location
        cursorStamp = now
    }

    private func syncWindows(force: Bool) {
        if force { tracker.poll() }
        seenGeneration = tracker.generation
        let config = settings.config
        let fullscreen = NSApp.currentSystemPresentationOptions.contains(.fullScreen)
        let now = self.now()
        let spaceChange = tracker.spaceChangedAt > 0 ? tracker.spaceChangedAt - epoch : -100
        for controller in controllers.values {
            controller.scene.setWindows(tracker.windows, now: now, spaceChangedAt: spaceChange,
                                        fullscreenHint: fullscreen, config: config)
        }
    }

    // MARK: Pacing

    private func configChanged() {
        let config = settings.config
        if config.mainDisplayOnly != appliedMainOnly || controllers.isEmpty {
            appliedMainOnly = config.mainDisplayOnly
            rebuildScreens()
        }
        // Window tops are where snow lands, where the squirrel and sled run, and
        // how a full-screen app is noticed, so they are tracked whenever the app is on.
        let needsWindows = config.enabled
        if needsWindows, !tracker.isRunning {
            tracker.start()
        } else if !needsWindows, tracker.isRunning {
            tracker.stop()
        }
        if !config.enabled { director.reset() }
        weather.configure(mode: config.weatherMode, latitude: config.weatherLatitude,
                          longitude: config.weatherLongitude)
        fireplace.setShown(Licensing.isActive && config.enabled && config.fireplaceShown)
        wallpaper.update(enabled: Licensing.isActive && config.wallpaperAnimated && !config.currentWallpaper.isEmpty,
                         imageName: config.currentWallpaper)
        syncWindows(force: tracker.isRunning)
        refresh()
    }

    private func tick() {
        let now = self.now()
        if now - lastPowerCheck > 15 {
            lastPowerCheck = now
            onBattery = OverlayManager.isOnBattery()
        }
        // Keeps the surprise schedule moving even while every display is idle.
        if !controllers.values.contains(where: { $0.isRunning }) {
            beginFrame(now: now)
        } else if tracker.generation != seenGeneration {
            syncWindows(force: false)
        }
        refresh()
    }

    /// Decides, per display, whether to draw and how often.
    private func refresh() {
        let config = settings.config
        let world = director.world
        let blocked = displaysAsleep || sessionInactive || screenLocked
        // Calm down on battery, in Low Power Mode, and when the Mac runs warm.
        let thermal = ProcessInfo.processInfo.thermalState
        thermalHot = thermal == .serious || thermal == .critical
        let saving = onBattery || ProcessInfo.processInfo.isLowPowerModeEnabled || thermalHot
        for controller in controllers.values {
            let scene = controller.scene
            // With snow or lights on there is always something to draw. Otherwise draw
            // only while something is on screen: a surprise, or the last flakes
            // settling after everything was switched off.
            let always = config.enabled && (config.snowEnabled || config.lightsEnabled)
            let running = !blocked && !scene.isSuspended && (always || scene.hasContent(world: world))
            let rate: Int
            if scene.isCalm(world: world, config: config) {
                rate = 20
            } else {
                switch config.frameRate {
                case .smooth: rate = 60
                case .efficient: rate = 30
                case .auto: rate = saving ? 30 : 60
                }
            }
            controller.setRunning(running, framesPerSecond: rate)
        }
    }

    static func isOnBattery() -> Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeRetainedValue() as String?
        else { return false }
        return type == kIOPMBatteryPowerKey
    }

    // MARK: Debug

    /// Renders the main display's live scene to an image, on a dark backdrop (debug builds).
    func debugImage() -> CGImage? {
        guard let renderer, let controller = controllers.values.min(by: { $0.scene.frame.minX + $0.scene.frame.minY < $1.scene.frame.minX + $1.scene.frame.minY })
        else { return nil }
        let scene = controller.scene
        let size = scene.size
        let w = Int(size.x), h = Int(size.y)
        let batch = RenderBatch()
        let shade = SIMD4<Float>(0.14, 0.16, 0.22, 1)
        batch.quad(MeshVertex(SIMD2(0, 0), shade), MeshVertex(SIMD2(size.x, 0), shade),
                   MeshVertex(SIMD2(0, size.y), shade), MeshVertex(SIMD2(size.x, size.y), shade))
        // Window outlines, so piles have context.
        for frame in scene.windowFrames.values {
            let c = SIMD4<Float>(0.26, 0.28, 0.34, 1)
            let r = frame
            batch.quad(MeshVertex(SIMD2(Float(r.minX), Float(r.minY)), c), MeshVertex(SIMD2(Float(r.maxX), Float(r.minY)), c),
                       MeshVertex(SIMD2(Float(r.minX), Float(r.maxY)), c), MeshVertex(SIMD2(Float(r.maxX), Float(r.maxY)), c))
        }
        scene.build(batch, atlas: renderer.atlas, world: director.world, config: effectiveConfig)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.pixelFormat, width: w, height: h, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let target = renderer.device.makeTexture(descriptor: descriptor),
              let commands = renderer.queue.makeCommandBuffer() else { return nil }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        renderer.encode(batch, buffers: FrameBuffers(), encoder: encoder, viewport: size, scale: 1, time: director.world.time,
                        mask: FrostMaskTexture().texture(for: scene, device: renderer.device))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        pixels.withUnsafeMutableBytes { raw in
            target.getBytes(raw.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: info),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    // MARK: Actions

    public func surprise(_ kind: SurpriseKind?) {
        let config = settings.config
        guard config.enabled else { return }
        let licensed = Licensing.isActive
        let pool = SurpriseKind.allCases.filter { kind in
            if !licensed, AppModel.premiumSurprises.contains(kind) { return false }
            switch kind {
            case .griswold: return config.lightsEnabled
            case .gust, .plough, .globe: return config.snowEnabled
            case .bury: return false
            default: return true
            }
        }
        guard let chosen = kind ?? pool.randomElement() else { return }
        director.trigger(chosen, now: now(), config: config)
        refresh()
    }
}
