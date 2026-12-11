import CoreGraphics
import Foundation
import simd

/// Per-display state for the winter extras: the plough, the snowman you roll
/// yourself, snowball fights, the snow globe, fireplaces, window lights and weather.
final class WinterState {
    struct Plough {
        var x: Float
        var direction: Float
        var scale: Float
        var age: Float
    }
    struct Ball {
        var position: SIMD2<Float>
        var velocity: SIMD2<Float>
        var radius: Float
    }
    struct Splat {
        var position: SIMD2<Float>
        var age: Float
        var radius: Float
    }
    struct Rolling {
        var x: Float
        var radius: Float
        var spin: Float
    }
    struct ShakeTrack {
        var lastSign: Float = 0
        var lastAxis = 0
        var reversals: [Double] = []
    }

    var seenPlough = 0
    var seenGlobe = 0
    var seenFight = 0

    var plough: Plough?
    var fightLeft: Float = 0
    var fightTimer: Float = 0
    var balls: [Ball] = []
    var splats: [Splat] = []

    var rolling: Rolling?
    var stack: [Float] = []
    var stackX: Float = 0

    var drops: [SIMD4<Float>] = []
    var shakes: [UInt32: ShakeTrack] = [:]

    var isBusy: Bool {
        plough != nil || fightLeft > 0 || !balls.isEmpty || !splats.isEmpty || rolling != nil || !drops.isEmpty
    }

    /// Records a window movement and says whether the window is being shaken:
    /// three changes of direction inside a second.
    func noteMove(id: UInt32, dx: Float, dy: Float, now: Double) -> Bool {
        var track = shakes[id] ?? ShakeTrack()
        let axis = abs(dx) >= abs(dy) ? 0 : 1
        let delta = axis == 0 ? dx : dy
        guard abs(delta) > 1.5 else { return false }
        let sign: Float = delta > 0 ? 1 : -1
        if track.lastSign != 0, sign != track.lastSign, axis == track.lastAxis {
            track.reversals.append(now)
        }
        track.lastSign = sign
        track.lastAxis = axis
        track.reversals.removeAll { now - $0 > 0.7 }
        let shaken = track.reversals.count >= 2
        if shaken { track.reversals.removeAll() }
        shakes[id] = track
        if shakes.count > 200 { shakes = shakes.filter { !$0.value.reversals.isEmpty } }
        return shaken
    }
}

extension ScreenScene {
    // MARK: Simulation

    func stepWinter(dt: Float, world: World, config: Config) {
        let active = config.enabled && !isSuspended
        let size = self.size

        if world.ploughSerial != winter.seenPlough {
            winter.seenPlough = world.ploughSerial
            if active { startPlough() }
        }
        if world.globeSerial != winter.seenGlobe {
            winter.seenGlobe = world.globeSerial
            if active { shakeGlobe() }
        }
        if world.fightSerial != winter.seenFight {
            winter.seenFight = world.fightSerial
            if active { winter.fightLeft = 11 }
        }

        // Bury My Desktop: heavy snow, and the ground drift rises fast.
        if active, world.burying, world.bury > 0.001 {
            snow.target = max(snow.target, SnowSystem.targetCount(intensity: 1, size: size))
            let deposits = 36
            let amount = size.x * 11 * dt / Float(deposits)
            for _ in 0..<deposits {
                ground.deposit(x: rng.range(0, size.x), amount: amount)
            }
            ground.relax()
        }

        updatePlough(dt: dt)
        updateBuilder(dt: dt, world: world, active: active)
        updateFight(dt: dt, active: active)
        updateHeat(dt: dt, world: world, active: active)
        updateRain(dt: dt, world: world, active: active)
    }

    var winterBusy: Bool { winter.isBusy || !winter.stack.isEmpty }

    // MARK: Plough

    func startPlough() {
        guard winter.plough == nil else { return }
        let direction: Float = rng.chance(0.5) ? 1 : -1
        winter.plough = WinterState.Plough(
            x: direction > 0 ? -200 : size.x + 200, direction: direction,
            scale: size.y > 1300 ? 1.35 : 1.1, age: 0
        )
    }

    private func updatePlough(dt: Float) {
        guard var p = winter.plough else { return }
        let size = self.size
        p.age += dt
        let previous = p.x
        p.x += p.direction * 460 * dt
        let blade = p.x + p.direction * 82 * p.scale
        let lo = min(blade - 50, blade + 50)
        let hi = max(blade - 50, blade + 50)
        let removed = ground.plow(from: lo, to: hi, leaving: 0)
        if removed > 2 {
            let count = min(Int(removed / 30) + 1, 8)
            snow.addPowder(x: blade, y: size.y - 20, velocity: SIMD2(p.direction * 260, -320), count: count, life: 1.1)
        }
        // Snow on windows is knocked loose as the plough rumbles past underneath.
        for entry in surfaces.entries {
            let mid = (entry.lo + entry.hi) * 0.5
            if (previous - mid) * (p.x - mid) <= 0, !entry.pile.isEmpty {
                shed(entry.pile, velocity: SIMD2(p.direction * 60, 0))
            }
        }
        // The snowman goes too.
        if !winter.stack.isEmpty, (previous - winter.stackX) * (p.x - winter.stackX) <= 0 {
            let base = groundY(at: winter.stackX)
            for r in winter.stack {
                snow.addClump(x: winter.stackX, y: base - r, velocity: SIMD2(p.direction * 200, -200), amount: r * r * 0.6)
            }
            winter.stack.removeAll()
        }
        let done = p.direction > 0 ? p.x > size.x + 260 : p.x < -260
        winter.plough = done ? nil : p
    }

    // MARK: Snowman (hold Option and sweep through the snow)

    private func updateBuilder(dt: Float, world: World, active: Bool) {
        guard active, let global = world.pointer else {
            placeRollingBall()
            return
        }
        let p = global - SIMD2(Float(frame.minX), Float(frame.minY))
        let size = self.size
        guard p.x >= 0, p.x <= size.x, p.y >= 0, p.y <= size.y + 4 else {
            placeRollingBall()
            return
        }
        guard world.optionHeld else {
            placeRollingBall()
            return
        }
        let depth = ground.height(atX: p.x)
        let surface = size.y - depth
        if var ball = winter.rolling {
            let dx = p.x - ball.x
            ball.x = p.x
            ball.spin += dx / max(ball.radius, 4)
            if depth > 1.5, abs(dx) > 0.2 {
                let gain = min(abs(dx) * 0.045, 6)
                ball.radius = min(ball.radius + gain, 84)
                let dent = max(depth - abs(dx) * 0.08, 0)
                ground.plow(from: p.x - ball.radius * 0.5, to: p.x + ball.radius * 0.5, leaving: dent)
            }
            winter.rolling = ball
        } else if depth > 4, abs(p.y - surface) < 140 {
            winter.rolling = WinterState.Rolling(x: p.x, radius: 9, spin: 0)
        }
    }

    private func placeRollingBall() {
        guard let ball = winter.rolling else { return }
        winter.rolling = nil
        guard ball.radius > 12 else { return }
        if let last = winter.stack.last, winter.stack.count < 3, abs(ball.x - winter.stackX) < last * 1.4 {
            winter.stack.append(min(ball.radius, last * 0.8))
        } else {
            winter.stack = [ball.radius]
            winter.stackX = ball.x
        }
    }

    // MARK: Snowball fight

    private func updateFight(dt: Float, active: Bool) {
        let size = self.size
        if winter.fightLeft > 0 {
            winter.fightLeft -= dt
            winter.fightTimer -= dt
            if active, winter.fightTimer <= 0 {
                winter.fightTimer = rng.range(0.1, 0.34)
                let fromLeft = rng.chance(0.5)
                winter.balls.append(WinterState.Ball(
                    position: SIMD2(fromLeft ? -20 : size.x + 20, rng.range(size.y * 0.25, size.y * 0.85)),
                    velocity: SIMD2((fromLeft ? 1 : -1) * rng.range(650, 1100), -rng.range(180, 460)),
                    radius: rng.range(7, 11)
                ))
            }
        }
        var i = 0
        while i < winter.balls.count {
            var b = winter.balls[i]
            let before = b.position
            b.velocity.y += 700 * dt
            b.position += b.velocity * dt
            var hit = false
            for rect in windowFrames.values where rect.contains(CGPoint(x: CGFloat(b.position.x), y: CGFloat(b.position.y)))
                && !rect.contains(CGPoint(x: CGFloat(before.x), y: CGFloat(before.y))) {
                hit = true
                break
            }
            let floor = groundY(at: b.position.x)
            if b.position.y >= floor {
                hit = true
                ground.deposit(x: b.position.x, amount: b.radius * b.radius * 1.2, force: true)
            }
            if hit {
                snow.addPowder(x: b.position.x, y: b.position.y, velocity: -b.velocity * 0.12, count: 12, life: 1.1)
                winter.splats.append(WinterState.Splat(position: b.position, age: 0, radius: b.radius * 2.6))
                winter.balls.remove(at: i)
                continue
            }
            if b.position.x < -60 || b.position.x > size.x + 60 || b.position.y > size.y + 60 {
                winter.balls.remove(at: i)
                continue
            }
            winter.balls[i] = b
            i += 1
        }
        winter.splats = winter.splats.compactMap { s in
            var s = s
            s.age += dt
            s.position.y += dt * (4 + s.age * 6)
            return s.age < 3.2 ? s : nil
        }
    }

    // MARK: Snow globe

    private func shakeGlobe() {
        for pile in piles.values where !pile.isEmpty {
            for chunk in pile.shed(maxChunks: 60) {
                snow.addClump(x: chunk.x, y: chunk.y, velocity: SIMD2(rng.signed() * 160, -rng.range(260, 620)),
                              amount: chunk.amount)
            }
        }
        for chunk in ground.shed(maxChunks: 90) {
            snow.addClump(x: chunk.x, y: chunk.y, velocity: SIMD2(rng.signed() * 220, -rng.range(400, 900)),
                          amount: chunk.amount * 0.6)
        }
        let size = self.size
        for _ in 0..<260 {
            snow.addPowder(x: rng.range(0, size.x), y: rng.range(size.y * 0.5, size.y),
                           velocity: SIMD2(rng.signed() * 200, -rng.range(300, 800)), count: 1, life: 3)
        }
    }

    // MARK: Fireplace heat

    private func updateHeat(dt: Float, world: World, active: Bool) {
        guard active, !world.heat.isEmpty else { return }
        let reach: Float = 420
        for rect in world.heat {
            let local = rect.offsetBy(dx: -frame.minX, dy: -frame.minY)
            guard local.insetBy(dx: CGFloat(-reach), dy: CGFloat(-reach)).intersects(CGRect(origin: .zero, size: frame.size))
            else { continue }
            let centre = SIMD2<Float>(Float(local.midX), Float(local.midY))
            for entry in surfaces.entries {
                let nearest = SIMD2<Float>(min(max(centre.x, entry.lo), entry.hi), entry.y)
                let d = simd_distance(nearest, centre)
                if d < reach { entry.pile.melt(dt * 7 * (1 - d / reach)) }
            }
            // Ground snow near the hearth softens too.
            let groundDistance = abs(size.y - centre.y)
            if groundDistance < reach {
                let strength = 1 - groundDistance / reach
                let span = Float(local.width) * 0.5 + 160 * strength
                let level = max(ground.height(atX: centre.x) - dt * 10 * strength, 0)
                ground.plow(from: centre.x - span, to: centre.x + span, leaving: level)
            }
            // Embers.
            if rng.chance(min(dt * 6, 1)) {
                sparks.emit(at: SIMD2(centre.x + rng.signed() * Float(local.width) * 0.2, Float(local.minY) + 10),
                            velocity: SIMD2(rng.signed() * 20, -rng.range(40, 90)),
                            colour: SIMD3(1, rng.range(0.45, 0.7), 0.15), size: rng.range(2, 3.5),
                            life: rng.range(1.2, 2.2), gravity: -20, drag: 0.6)
            }
        }
    }

    // MARK: Rain

    private func updateRain(dt: Float, world: World, active: Bool) {
        let size = self.size
        let target = active ? Int(world.rain * size.x * size.y / 3800) : 0
        while winter.drops.count < target {
            winter.drops.append(SIMD4(rng.range(-40, size.x + 40), rng.range(-size.y, size.y), 0, rng.range(1000, 1350)))
        }
        if winter.drops.count > target {
            winter.drops.removeLast(min(winter.drops.count - target, max(winter.drops.count / 30, 4)))
        }
        guard !winter.drops.isEmpty else { return }
        let wind = world.wind * 0.8
        for i in winter.drops.indices {
            var d = winter.drops[i]
            d.z = wind
            let before = d.y
            d.x += d.z * dt
            d.y += d.w * dt
            var landed = d.y >= groundY(at: d.x)
            if !landed, let hit = surfaces.hit(x: d.x, from: before, to: d.y) {
                landed = true
                d.y = hit.y - hit.pile.height(atX: d.x)
            }
            if landed {
                if rng.chance(0.25) {
                    sparks.emit(at: SIMD2(d.x, d.y), velocity: SIMD2(rng.signed() * 50, -rng.range(40, 110)),
                                colour: SIMD3(0.75, 0.85, 1), size: 1.6, life: 0.25, gravity: 600, drag: 1)
                }
                d.x = rng.range(-40, size.x + 40)
                d.y = rng.range(-80, -10)
            }
            if d.x < -80 { d.x += size.x + 120 } else if d.x > size.x + 80 { d.x -= size.x + 120 }
            winter.drops[i] = d
        }
        // Rain eats the snow.
        if world.rain > 0.05 {
            for pile in piles.values { pile.melt(dt * world.rain * 1.6) }
            ground.melt(dt * world.rain * 1.2)
        }
    }

    // MARK: Drawing

    /// Drawn behind the window piles: lights hanging under the snow, fog.
    func buildWinterBack(_ batch: RenderBatch, world: World, config: Config) {
        if world.fog > 0.01 { drawFog(batch, amount: world.fog) }
        if config.enabled, config.windowLights { drawWindowLights(batch, config: config) }
    }

    /// Drawn in front of everything except frost and the screen-edge lights.
    func buildWinterFront(_ batch: RenderBatch, world: World) {
        let size = self.size
        // Rain.
        if !winter.drops.isEmpty {
            let alpha = 0.62 * min(world.rain * 1.4, 1)
            for d in winter.drops {
                let angle = atan2f(d.w, d.z)
                batch.add(SpriteInstance(pos: SIMD2(d.x, d.y), size: SIMD2(32, 2.6), color: SIMD4(0.78, 0.86, 1.0, alpha),
                                         rot: angle, shape: Shape.streak, p0: 0.5))
            }
        }

        // The snowman being built, and the one rolling under the pointer.
        if !winter.stack.isEmpty { drawSnowman(batch) }
        if let ball = winter.rolling {
            let y = groundY(at: ball.x) - ball.radius * 0.88
            drawBall(batch, centre: SIMD2(ball.x, y), radius: ball.radius, spin: ball.spin)
        }

        // Snowballs and their splats.
        for s in winter.splats {
            let alpha = 1 - smoothstep(1.8, 3.2, s.age)
            batch.add(SpriteInstance(pos: s.position, size: SIMD2(s.radius * 2.2, s.radius * 1.8),
                                     color: SIMD4(1, 1, 1, 0.9 * alpha), shape: Shape.clump, p0: s.radius))
        }
        for b in winter.balls {
            batch.add(SpriteInstance(pos: b.position + SIMD2(1.5, 2), size: SIMD2(repeating: b.radius * 2.2),
                                     color: SIMD4(0.55, 0.62, 0.75, 0.5), shape: Shape.dot, p0: 0.6))
            batch.add(SpriteInstance(pos: b.position, size: SIMD2(repeating: b.radius * 2),
                                     color: SIMD4(1, 1, 1, 1), shape: Shape.dot, p0: 0.8))
        }

        if let p = winter.plough { drawPlough(batch, p) }

        // Lightning.
        if world.flash > 0.01 {
            let shade = SIMD4<Float>(0.82, 0.88, 1, world.flash * 0.26)
            batch.quad(MeshVertex(SIMD2(0, 0), shade), MeshVertex(SIMD2(size.x, 0), shade),
                       MeshVertex(SIMD2(0, size.y), shade), MeshVertex(SIMD2(size.x, size.y), shade))
            let seed = Int(world.boltSeed)
            var x = Float(Noise.hash(seed, 1)) * size.x * 0.8 + size.x * 0.1
            var y: Float = topInset
            var points: [SIMD2<Float>] = [SIMD2(x, y)]
            var step = 0
            while y < size.y * 0.55 {
                step += 1
                y += 26 + Float(Noise.hash(seed, step * 3)) * 30
                x += (Float(Noise.hash(seed, step * 3 + 1)) - 0.5) * 70
                points.append(SIMD2(x, y))
            }
            batch.polyline(points, width: 6, color: SIMD4(0.6, 0.7, 1, world.flash * 0.35), feather: 6)
            batch.polyline(points, width: 2, color: SIMD4(1, 1, 1, world.flash), feather: 1)
        }
    }

    private func drawFog(_ batch: RenderBatch, amount: Float) {
        let size = self.size
        let haze = SIMD4<Float>(0.82, 0.85, 0.9, 0.1 * amount)
        batch.quad(MeshVertex(SIMD2(0, 0), haze * SIMD4(1, 1, 1, 0.4)), MeshVertex(SIMD2(size.x, 0), haze * SIMD4(1, 1, 1, 0.4)),
                   MeshVertex(SIMD2(0, size.y), haze), MeshVertex(SIMD2(size.x, size.y), haze))
        for i in 0..<7 {
            let fi = Float(i)
            let speed: Float = (i % 2 == 0 ? 1 : -1) * (9 + fi * 2.5)
            let span = size.x * 1.6
            var x = (fi * 0.37 * span + time * speed).truncatingRemainder(dividingBy: span)
            if x < 0 { x += span }
            x -= size.x * 0.3
            let y = size.y * (0.35 + 0.09 * fi) + sinf(time * 0.07 + fi) * 30
            batch.add(SpriteInstance(pos: SIMD2(x, y), size: SIMD2(size.x * 0.9, size.y * 0.45),
                                     color: SIMD4(0.9, 0.92, 0.95, 0.15 * amount), shape: Shape.dot, p0: 0))
        }
    }

    private func drawWindowLights(_ batch: RenderBatch, config: Config) {
        let colours = Palettes.colors(for: config.palette, customHex: config.customColorHex)
        guard !colours.isEmpty else { return }
        let wire = SIMD4<Float>(0.05, 0.22, 0.12, 0.95)
        for ledge in ledges where ledge.span.length > 90 {
            let lo = ledge.span.lo + 10
            let hi = ledge.span.hi - 10
            let gap: Float = 30
            let count = Int((hi - lo) / gap)
            guard count >= 2 else { continue }
            let spacing = (hi - lo) / Float(count)
            var wirePoints: [SIMD2<Float>] = []
            var anchors: [SIMD2<Float>] = []
            for i in 0...count {
                let x0 = lo + Float(i) * spacing
                anchors.append(SIMD2(x0, ledge.y + 2))
                wirePoints.append(SIMD2(x0, ledge.y + 2))
                if i < count {
                    for k in 1...3 {
                        let t = Float(k) / 4
                        wirePoints.append(SIMD2(x0 + spacing * t, ledge.y + 2 + sinf(t * .pi) * 5))
                    }
                }
            }
            batch.polyline(wirePoints, width: 1.1, color: wire)
            for (i, a) in anchors.enumerated() {
                let colour = colours[(i + Int(ledge.windowID)) % colours.count]
                let phase = Float(Noise.hash(Int(ledge.windowID), i)) * 6.283
                let lit = 0.55 + 0.45 * sinf(time * 2.1 + phase)
                let centre = a + SIMD2(0, 8)
                batch.add(SpriteInstance(pos: centre, size: SIMD2(repeating: 34),
                                         color: SIMD4(colour.x, colour.y, colour.z, lit * 0.55),
                                         shape: Shape.halo, p0: 0.16))
                batch.add(SpriteInstance(pos: centre, size: SIMD2(8, 13),
                                         color: SIMD4(colour.x, colour.y, colour.z, 1),
                                         shape: Shape.bulb, p0: lit, p1: 0))
            }
        }
    }

    private func drawBall(_ batch: RenderBatch, centre: SIMD2<Float>, radius: Float, spin: Float) {
        batch.add(SpriteInstance(pos: centre + SIMD2(0, radius * 0.08), size: SIMD2(repeating: radius * 2.08),
                                 color: SIMD4(0.66, 0.74, 0.86, 1), shape: Shape.dot, p0: 0.9))
        batch.add(SpriteInstance(pos: centre - SIMD2(radius * 0.06, radius * 0.06), size: SIMD2(repeating: radius * 1.92),
                                 color: SIMD4(1, 1, 1, 1), shape: Shape.dot, p0: 0.85))
        // A few flecks that turn as it rolls.
        for k in 0..<3 {
            let a = spin + Float(k) * 2.1
            let p = centre + SIMD2(cosf(a), sinf(a)) * radius * 0.55
            batch.add(SpriteInstance(pos: p, size: SIMD2(repeating: max(radius * 0.12, 2)),
                                     color: SIMD4(0.78, 0.84, 0.94, 0.8), shape: Shape.dot, p0: 0.4))
        }
    }

    private func drawSnowman(_ batch: RenderBatch) {
        let x = winter.stackX
        var bottom = groundY(at: x) + 4
        var centres: [SIMD2<Float>] = []
        for r in winter.stack {
            let centre = SIMD2(x, bottom - r * 0.92)
            drawBall(batch, centre: centre, radius: r, spin: 0)
            centres.append(centre)
            bottom = centre.y - r * 0.78
        }
        guard winter.stack.count == 3 else { return }
        let head = centres[2]
        let hr = winter.stack[2]
        let body = centres[1]
        let br = winter.stack[1]
        let coal = SIMD4<Float>(0.08, 0.08, 0.1, 1)
        // Eyes and a carrot.
        for side: Float in [-1, 1] {
            batch.add(SpriteInstance(pos: head + SIMD2(side * hr * 0.32, -hr * 0.18), size: SIMD2(repeating: hr * 0.18),
                                     color: coal, shape: Shape.dot, p0: 0.8))
        }
        let nose = head + SIMD2(0, hr * 0.06)
        let orange = SIMD4<Float>(1, 0.5, 0.1, 1)
        batch.triangle(MeshVertex(nose + SIMD2(0, -hr * 0.09), orange), MeshVertex(nose + SIMD2(0, hr * 0.09), orange),
                       MeshVertex(nose + SIMD2(hr * 0.75, hr * 0.04), orange))
        // Buttons.
        for k in 0..<3 {
            batch.add(SpriteInstance(pos: body + SIMD2(0, -br * 0.45 + Float(k) * br * 0.42), size: SIMD2(repeating: br * 0.14),
                                     color: coal, shape: Shape.dot, p0: 0.8))
        }
        // Stick arms.
        let brown = SIMD4<Float>(0.36, 0.22, 0.12, 1)
        for side: Float in [-1, 1] {
            let shoulder = body + SIMD2(side * br * 0.85, -br * 0.25)
            let hand = shoulder + SIMD2(side * br * 0.95, -br * 0.6)
            batch.polyline([shoulder, hand], width: 3, color: brown)
            batch.polyline([shoulder + (hand - shoulder) * 0.7, hand + SIMD2(side * br * 0.1, -br * 0.32)], width: 2, color: brown)
        }
        // Hat.
        let hatBottom = head.y - hr * 0.72
        let black = SIMD4<Float>(0.1, 0.1, 0.12, 1)
        rect(batch, head.x - hr * 0.75, hatBottom - hr * 0.12, head.x + hr * 0.75, hatBottom, black)
        rect(batch, head.x - hr * 0.48, hatBottom - hr * 0.85, head.x + hr * 0.48, hatBottom - hr * 0.1, black)
        rect(batch, head.x - hr * 0.48, hatBottom - hr * 0.3, head.x + hr * 0.48, hatBottom - hr * 0.18,
             SIMD4(0.8, 0.1, 0.12, 1))
    }

    private func drawPlough(_ batch: RenderBatch, _ p: WinterState.Plough) {
        let s = p.scale
        let d = p.direction
        let base = size.y - 6
        let x = p.x
        func X(_ local: Float) -> Float { x + local * d * s }
        let orange = SIMD4<Float>(1, 0.48, 0.06, 1)
        let darkOrange = SIMD4<Float>(0.82, 0.32, 0.02, 1)
        let steel = SIMD4<Float>(0.32, 0.34, 0.38, 1)
        let glass = SIMD4<Float>(0.62, 0.82, 0.96, 1)
        let tyre = SIMD4<Float>(0.08, 0.08, 0.09, 1)
        let bounce = sinf(p.age * 18) * 1.2

        // Body and cab.
        rect(batch, min(X(-70), X(55)), base - 52 * s + bounce, max(X(-70), X(55)), base - 18 * s + bounce, orange)
        rect(batch, min(X(-62), X(-10)), base - 92 * s + bounce, max(X(-62), X(-10)), base - 50 * s + bounce, darkOrange)
        rect(batch, min(X(-54), X(-18)), base - 86 * s + bounce, max(X(-54), X(-18)), base - 62 * s + bounce, glass)
        // Stripe.
        rect(batch, min(X(-70), X(55)), base - 34 * s + bounce, max(X(-70), X(55)), base - 29 * s + bounce,
             SIMD4(1, 0.9, 0.7, 1))
        // Blade, angled forward.
        batch.quad(MeshVertex(SIMD2(X(62), base - 46 * s), steel), MeshVertex(SIMD2(X(96), base - 54 * s), steel),
                   MeshVertex(SIMD2(X(62), base), steel), MeshVertex(SIMD2(X(104), base), steel))
        rect(batch, min(X(54), X(64)), base - 34 * s, max(X(54), X(64)), base - 26 * s, steel)
        // Wheels.
        for wx: Float in [-46, 30] {
            batch.add(SpriteInstance(pos: SIMD2(X(wx), base - 14 * s), size: SIMD2(repeating: 30 * s),
                                     color: tyre, shape: Shape.dot, p0: 0.9))
            batch.add(SpriteInstance(pos: SIMD2(X(wx), base - 14 * s), size: SIMD2(repeating: 12 * s),
                                     color: SIMD4(0.6, 0.6, 0.62, 1), shape: Shape.dot, p0: 0.8))
        }
        // Beacon.
        let flash = 0.5 + 0.5 * sinf(p.age * 12)
        let beacon = SIMD2(X(-36), base - 97 * s + bounce)
        batch.add(SpriteInstance(pos: beacon, size: SIMD2(repeating: 60 * s), color: SIMD4(1, 0.65, 0.1, flash * 0.8),
                                 shape: Shape.halo, p0: 0.2))
        batch.add(SpriteInstance(pos: beacon, size: SIMD2(repeating: 9 * s), color: SIMD4(1, 0.75, 0.2, 1),
                                 shape: Shape.dot, p0: 0.8))
    }

    private func rect(_ batch: RenderBatch, _ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ c: SIMD4<Float>) {
        batch.quad(MeshVertex(SIMD2(x0, y0), c), MeshVertex(SIMD2(x1, y0), c),
                   MeshVertex(SIMD2(x0, y1), c), MeshVertex(SIMD2(x1, y1), c))
    }
}
