import AppKit

/// Test hooks, only when launched with `--debug`:
///   snowglade://debug/surprise?kind=plough
///   snowglade://debug/set?weather=storm | fireplace=1 | lights=1
///   snowglade://debug/capture?path=/tmp/x.png   (this app's own windows only)
///   snowglade://debug/wallpaper?id=blue-hour
enum DebugCommands {
    static func run(_ url: URL, model: AppModel) {
        let q = Dictionary(uniqueKeysWithValues: (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [])
            .map { ($0.name, $0.value ?? "") })
        switch url.path {
        case "/surprise":
            if let kind = q["kind"].flatMap(SurpriseKind.init(rawValue:)) { model.surprise(kind) }
        case "/set":
            if let w = q["weather"].flatMap(WeatherMode.init(rawValue:)) { model.settings.config.weatherMode = w }
            if let f = q["fireplace"] { model.settings.config.fireplaceShown = f == "1" }
            if let l = q["lights"] { model.settings.config.windowLights = l == "1" }
        case "/wallpaper":
            if let r = Wallpapers.all.first(where: { $0.id == q["id"] }) { model.setWallpaper(r) }
        case "/gift":
            if Wallpapers.santaLeftGift() { model.giftWaiting = true }
            model.openGift()
        case "/state":
            let w = model.manager.director.world
            let text = "weather=\(model.manager.director.weather) rain=\(w.rain) fog=\(w.fog) mode=\(model.settings.config.weatherMode) licensed=\(Licensing.isActive) live=\(String(describing: model.manager.weather.condition))\n"
            try? text.write(toFile: q["path"] ?? "/dev/null", atomically: true, encoding: .utf8)
        case "/capture":
            guard let path = q["path"] else { return }
            capture(to: URL(fileURLWithPath: path), model: model)
        default: break
        }
    }

    private static func capture(to url: URL, model: AppModel) {
        if let image = model.manager.debugImage() { Snapshot.write(image, to: url) }
    }
}
