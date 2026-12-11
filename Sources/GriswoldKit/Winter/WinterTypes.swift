import Foundation

/// Where the sky's mood comes from.
public enum WeatherMode: String, Codable, CaseIterable, Identifiable {
    case manual, live, snow, rain, fog, storm, clearNight
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .manual: return "Just snow"
        case .live: return "Live weather"
        case .snow: return "Snow"
        case .rain: return "Rain"
        case .fog: return "Fog"
        case .storm: return "Storm"
        case .clearNight: return "Clear night"
        }
    }
    public var symbol: String {
        switch self {
        case .manual: return "snowflake"
        case .live: return "location"
        case .snow: return "cloud.snow"
        case .rain: return "cloud.rain"
        case .fog: return "cloud.fog"
        case .storm: return "cloud.bolt.rain"
        case .clearNight: return "moon.stars"
        }
    }
}

/// What the sky is doing right now.
public enum WeatherCondition: Equatable {
    /// Snow, with a strength 0...1 (scaled against the user's own snowfall setting).
    case snow(Float)
    case rain(Float)
    case fog
    case storm
    case clearNight
    case clearDay

    public var title: String {
        switch self {
        case .snow: return "Snow"
        case .rain: return "Rain"
        case .fog: return "Fog"
        case .storm: return "Storm"
        case .clearNight: return "Clear night"
        case .clearDay: return "Clear"
        }
    }

    /// WMO weather interpretation codes, as Open-Meteo reports them.
    public static func from(wmo code: Int, isDay: Bool, precipitation: Double) -> WeatherCondition {
        switch code {
        case 71, 73, 75, 77, 85, 86:
            let strength: Float = code == 75 || code == 86 ? 1 : (code == 73 ? 0.7 : 0.45)
            return .snow(strength)
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82:
            return .rain(Float(min(max(precipitation / 4, 0.35), 1)))
        case 45, 48:
            return .fog
        case 95, 96, 99:
            return .storm
        default:
            return isDay ? .clearDay : .clearNight
        }
    }
}

extension Config {
    /// The settings the simulation should actually use, once the weather has had its say.
    public func applying(_ weather: WeatherCondition) -> Config {
        var c = self
        switch weather {
        case .snow(let strength):
            if weatherMode != .manual {
                c.snowEnabled = true
                c.snowIntensity = max(0.06, snowIntensity * Double(0.55 + strength * 0.9))
            }
        case .rain, .storm:
            c.snowEnabled = false
        case .fog:
            c.snowIntensity = min(snowIntensity, 0.1)
        case .clearNight:
            c.snowEnabled = false
        case .clearDay:
            c.snowIntensity = min(snowIntensity, 0.08)
        }
        return c
    }

    /// The weather the user picked, or nil when it should come from the forecast.
    public var fixedWeather: WeatherCondition? {
        switch weatherMode {
        case .manual, .snow: return .snow(1)
        case .rain: return .rain(0.8)
        case .fog: return .fog
        case .storm: return .storm
        case .clearNight: return .clearNight
        case .live: return nil
        }
    }
}
