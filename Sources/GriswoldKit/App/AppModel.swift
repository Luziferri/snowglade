import AppKit
import Combine
import Foundation
import ServiceManagement

public struct UpdateInfo: Decodable, Equatable {
    public let version: String
    public let url: String
    public let notes: String?
}

public enum UpdateChecker {
    static let feed = URL(string: "https://snowglade.app/version.json")!
    public static let homepage = URL(string: "https://snowglade.app/")!

    public static var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.0.0"
    }

    /// Compares dotted version numbers numerically ("1.10.0" is newer than "1.9.2").
    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        let a = candidate.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        let b = current.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        for index in 0..<max(a.count, b.count) {
            let left = index < a.count ? a[index] : 0
            let right = index < b.count ? b[index] : 0
            if left != right { return left > right }
        }
        return false
    }

    /// Asks the website whether a newer build exists. Sends nothing about the user.
    static func check(completion: @escaping (UpdateInfo?) -> Void) {
        var request = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.setValue("Snowglade/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, response, _ in
            var result: UpdateInfo?
            if let data, (response as? HTTPURLResponse)?.statusCode == 200,
               let info = try? JSONDecoder().decode(UpdateInfo.self, from: data),
               isNewer(info.version, than: currentVersion) {
                result = info
            }
            DispatchQueue.main.async { completion(result) }
        }.resume()
    }
}

enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func set(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

/// What the menus and settings window talk to.
public final class AppModel: ObservableObject {
    public let settings: Settings
    public let manager: OverlayManager
    @Published public var launchAtLogin = false
    @Published public var loginError: String?
    @Published public var update: UpdateInfo?
    @Published public var updateStatus: String?
    @Published public var licensed = Licensing.isActive
    @Published public var giftWaiting = Wallpapers.pendingGift != nil
    @Published public var pausedUntil: Date?
    @Published public var wallpaperBusy = false
    @Published public var notice: String?
    private var resumeTimer: Timer?
    var openSettings: () -> Void = {}
    var closePopover: () -> Void = {}

    private static let lastCheckKey = "updates.lastCheck"

    public init(settings: Settings, manager: OverlayManager) {
        self.settings = settings
        self.manager = manager
        launchAtLogin = LoginItem.isEnabled
        manager.director.onSantaGift = { [weak self] in
            if Wallpapers.santaLeftGift() { self?.giftWaiting = true }
        }
        manager.fireplace.onClose = { [weak self] in self?.settings.config.fireplaceShown = false }
        if let until = UserDefaults.standard.object(forKey: AppModel.pauseKey) as? Date, until > Date() {
            schedulePause(until: until)
        }
    }

    // MARK: Winter extras

    private static let pauseKey = "pause.until"

    public enum PauseLength { case quarterHour, hour, untilTomorrow }

    public func pause(_ length: PauseLength) {
        let now = Date()
        let until: Date
        switch length {
        case .quarterHour: until = now.addingTimeInterval(15 * 60)
        case .hour: until = now.addingTimeInterval(60 * 60)
        case .untilTomorrow:
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
            until = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: tomorrow)!
        }
        UserDefaults.standard.set(until, forKey: AppModel.pauseKey)
        schedulePause(until: until)
    }

    private func schedulePause(until: Date) {
        pausedUntil = until
        settings.config.enabled = false
        resumeTimer?.invalidate()
        let timer = Timer(fire: until, interval: 0, repeats: false) { [weak self] _ in self?.resume() }
        RunLoop.main.add(timer, forMode: .common)
        resumeTimer = timer
    }

    public func resume() {
        resumeTimer?.invalidate()
        resumeTimer = nil
        pausedUntil = nil
        UserDefaults.standard.removeObject(forKey: AppModel.pauseKey)
        settings.config.enabled = true
    }

    /// Surprises and toys that come with a license.
    public static let premiumSurprises: Set<SurpriseKind> = [.plough, .bury, .snowballFight, .globe, .frost, .santa]

    public func setWallpaper(_ recipe: WallpaperRecipe) {
        guard !wallpaperBusy else { return }
        wallpaperBusy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let url = Wallpapers.render(recipe)
            DispatchQueue.main.async {
                self.wallpaperBusy = false
                guard url != nil, Wallpapers.apply(recipe) else {
                    self.notice = "Couldn't set the wallpaper."
                    return
                }
                self.settings.config.currentWallpaper = recipe.id
            }
        }
    }

    /// Opens Santa's present: a hidden painting, straight onto the desktop.
    public func openGift() {
        guard let recipe = Wallpapers.openGift() else { return }
        giftWaiting = false
        notice = "Santa brought you “\(recipe.title)”."
        setWallpaper(recipe)
    }

    public func decorateFolders(_ style: FolderStyle?) {
        let urls = FolderIcons.chooseFolders()
        guard !urls.isEmpty else { return }
        let count = FolderIcons.apply(style, to: urls)
        notice = style == nil ? "Restored \(count) folder icon\(count == 1 ? "" : "s")."
                              : "Decorated \(count) folder\(count == 1 ? "" : "s")."
    }

    @discardableResult
    public func activate(_ key: String) -> Bool {
        let ok = Licensing.activate(key) != nil
        licensed = Licensing.isActive
        notice = ok ? "Thank you! Every winter extra is unlocked." : "That license key isn't valid."
        if ok { settings.config.enabled = true }
        return ok
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LoginItem.set(enabled)
            loginError = nil
        } catch {
            loginError = "Couldn't change the login item. Move Snowglade to Applications and try again."
        }
        launchAtLogin = LoginItem.isEnabled
    }

    public func surprise(_ kind: SurpriseKind? = nil) {
        if let kind, !licensed, AppModel.premiumSurprises.contains(kind) {
            notice = "“\(kind.title)” comes with a license."
            openSettings()
            return
        }
        if !settings.config.enabled { settings.config.enabled = true }
        manager.surprise(kind)
    }

    /// Checks at most once a day unless the user asked.
    public func checkForUpdates(userInitiated: Bool) {
        let defaults = UserDefaults.standard
        if !userInitiated {
            guard settings.config.checkForUpdates else { return }
            let last = defaults.double(forKey: AppModel.lastCheckKey)
            guard Date().timeIntervalSince1970 - last > 86_400 else { return }
        }
        defaults.set(Date().timeIntervalSince1970, forKey: AppModel.lastCheckKey)
        if userInitiated { updateStatus = "Checking…" }
        UpdateChecker.check { [weak self] info in
            guard let self else { return }
            self.update = info
            if userInitiated {
                self.updateStatus = info == nil ? "You're up to date." : "Version \(info!.version) is available."
            }
        }
    }

    public func openDownloadPage() {
        let target = update.flatMap { URL(string: $0.url) } ?? UpdateChecker.homepage
        NSWorkspace.shared.open(target)
    }

    /// "29 days until Christmas", and friends.
    public static func countdown(from date: Date = Date(), calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return "" }
        if month == 12, day == 25 { return "Merry Christmas!" }
        if month == 12, day == 24 { return "It's Christmas Eve" }
        if month == 12, day > 25 { return "Happy holidays" }
        guard
            let today = calendar.date(from: DateComponents(year: year, month: month, day: day)),
            let christmas = calendar.date(from: DateComponents(year: year, month: 12, day: 25)),
            let days = calendar.dateComponents([.day], from: today, to: christmas).day
        else { return "" }
        return days == 1 ? "1 day until Christmas" : "\(days) days until Christmas"
    }
}
