import AppKit
import SwiftUI

// MARK: - Popover card

struct WinterCard: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var settings: Settings
    @ObservedObject var weather: WeatherService

    var body: some View {
        Card {
            HStack {
                Label("Winter", systemImage: "snowflake.circle").font(.headline)
                Spacer()
                if !model.licensed {
                    Button("Unlock") { model.openSettings() }
                        .controlSize(.small)
                }
            }
            if model.licensed {
                HStack(spacing: 8) {
                    Image(systemName: settings.config.weatherMode.symbol).foregroundStyle(.secondary)
                    Picker("Sky", selection: $settings.config.weatherMode) {
                        ForEach(WeatherMode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    if settings.config.weatherMode == .live {
                        Text(weather.status).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                HStack(spacing: 6) {
                    toy("Plough", "truck.box", .plough)
                    toy("Bury", "arrow.down.to.line.compact", .bury)
                    toy("Fight", "circle.circle", .snowballFight)
                    toy("Globe", "globe.europe.africa", .globe)
                }
                HStack(spacing: 6) {
                    Toggle(isOn: $settings.config.fireplaceShown) { Label("Fireplace", systemImage: "fireplace") }
                        .toggleStyle(.button)
                    Toggle(isOn: $settings.config.windowLights) { Label("Window lights", systemImage: "lightbulb.2") }
                        .toggleStyle(.button)
                }
                .controlSize(.small)
                Text("Hold ⌥ and sweep through the snow to roll a snowman.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Plough, snowman, snowball fights, fireplace, live weather, wallpapers and folder icons.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func toy(_ title: String, _ symbol: String, _ kind: SurpriseKind) -> some View {
        Button {
            model.surprise(kind)
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 15))
                Text(title).font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
        }
        .buttonStyle(.plain)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.07)))
    }
}

/// Pause, the present from Santa, and any message for the user.
struct StatusStrip: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 6) {
            if model.giftWaiting {
                Button {
                    model.openGift()
                } label: {
                    Label("Santa left you a present. Open it!", systemImage: "gift.fill")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .tint(.red)
                .buttonStyle(.borderedProminent)
            }
            if let until = model.pausedUntil {
                HStack {
                    Image(systemName: "pause.circle.fill").foregroundStyle(.secondary)
                    Text("Paused until \(until.formatted(date: .omitted, time: .shortened))")
                        .font(.callout)
                    Spacer()
                    Button("Resume") { model.resume() }.controlSize(.small)
                }
            }
            if let notice = model.notice {
                HStack {
                    Text(notice).font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        model.notice = nil
                    } label: { Image(systemName: "xmark") }
                        .buttonStyle(.borderless)
                }
            }
        }
    }
}

struct PauseMenu: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Menu {
            Button("For 15 Minutes") { model.pause(.quarterHour) }
            Button("For 1 Hour") { model.pause(.hour) }
            Button("Until Tomorrow") { model.pause(.untilTomorrow) }
        } label: {
            Label("Pause", systemImage: "pause.circle")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }
}

// MARK: - Settings tabs

struct WinterSettings: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var settings: Settings
    @State private var query = ""
    @State private var results: [Place] = []
    @State private var searching = false

    var body: some View {
        Form {
            if !model.licensed { LockedBanner() }
            Section("Windows") {
                Toggle("Shake a window to knock its snow off (dragging carries it along)", isOn: $settings.config.shakeToClear)
                Toggle("Christmas lights along the top of windows", isOn: $settings.config.windowLights)
                Toggle("Fireplace (drag it next to a window to melt its snow)", isOn: $settings.config.fireplaceShown)
            }
            Section("Sky") {
                Picker("Weather", selection: $settings.config.weatherMode) {
                    ForEach(WeatherMode.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                if settings.config.weatherMode == .live {
                    LabeledContent("City") {
                        Text(settings.config.weatherCity.isEmpty ? "Not set" : settings.config.weatherCity)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        TextField("Search for your city", text: $query)
                            .onSubmit(search)
                        Button(searching ? "Searching…" : "Search", action: search)
                            .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty || searching)
                    }
                    ForEach(results) { place in
                        Button {
                            settings.config.weatherCity = place.detail.isEmpty ? place.name : "\(place.name), \(place.detail)"
                            settings.config.weatherLatitude = place.latitude
                            settings.config.weatherLongitude = place.longitude
                            results = []
                            query = ""
                        } label: {
                            VStack(alignment: .leading) {
                                Text(place.name)
                                Text(place.detail).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    Text("Forecasts come from Open-Meteo. Only the city's coordinates are sent.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Play") {
                Text("Hold ⌥ Option and sweep the pointer through the snow at the bottom of the screen to roll a snowball. Let go to set it down; stack three for a snowman.")
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    Button("Bury My Desktop") { model.surprise(.bury) }
                    Button("Snowplough") { model.surprise(.plough) }
                    Button("Snowball Fight") { model.surprise(.snowballFight) }
                    Button("Snow Globe") { model.surprise(.globe) }
                }
            }
        }
        .formStyle(.grouped)
        .disabled(!model.licensed)
    }

    private func search() {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        searching = true
        WeatherService.search(text) { places in
            searching = false
            results = places
        }
    }
}

struct WallpaperSettings: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var settings: Settings
    @State private var thumbs: [String: NSImage] = [:]

    var body: some View {
        let recipes = Wallpapers.available
        let hidden = Wallpapers.all.filter(\.secret).count - recipes.filter(\.secret).count
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !model.licensed { LockedBanner() }
                HStack {
                    Toggle("Animated (snow and a slowly breathing light)", isOn: $settings.config.wallpaperAnimated)
                    Spacer()
                    if model.wallpaperBusy { ProgressView().controlSize(.small) }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(recipes) { recipe in
                        Button {
                            model.setWallpaper(recipe)
                        } label: {
                            VStack(spacing: 4) {
                                Group {
                                    if let image = thumbs[recipe.id] {
                                        Image(nsImage: image).resizable().aspectRatio(16 / 10, contentMode: .fill)
                                    } else {
                                        Rectangle().fill(.quaternary).aspectRatio(16 / 10, contentMode: .fit)
                                    }
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(settings.config.currentWallpaper == recipe.id ? Color.accentColor : .clear, lineWidth: 3)
                                )
                                Text(recipe.title).font(.caption)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(0..<max(hidden, 0), id: \.self) { _ in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(.quaternary)
                                .aspectRatio(16 / 10, contentMode: .fit)
                                .overlay(Image(systemName: "gift").font(.title2).foregroundStyle(.secondary))
                            Text("Hidden in a present").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Text("Every painting is set on all displays, at each display's full resolution (up to 5K).")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .disabled(!model.licensed)
        .task {
            for recipe in Wallpapers.available where thumbs[recipe.id] == nil {
                let image = await Task.detached(priority: .utility) { Wallpapers.thumbnail(recipe) }.value
                thumbs[recipe.id] = image
            }
        }
    }
}

struct FolderSettings: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !model.licensed { LockedBanner() }
                Text("Pick a style, then choose the folders to decorate.")
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 14) {
                    ForEach(FolderStyle.allCases) { style in
                        Button {
                            model.decorateFolders(style)
                        } label: {
                            VStack(spacing: 4) {
                                Image(nsImage: FolderIcons.image(style, side: 128))
                                    .resizable().frame(width: 76, height: 76)
                                Text(style.title).font(.caption)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                Button("Restore Original Icons…") { model.decorateFolders(nil) }
            }
            .padding(20)
        }
        .disabled(!model.licensed)
    }
}

struct LicenseSettings: View {
    @EnvironmentObject var model: AppModel
    @State private var key = ""

    var body: some View {
        Form {
            if let license = Licensing.current, model.licensed {
                Section("License") {
                    LabeledContent("Licensed to", value: license.email)
                    LabeledContent("Since", value: license.issued.formatted(date: .abbreviated, time: .omitted))
                    Button("Deactivate on This Mac") {
                        Licensing.deactivate()
                        model.licensed = false
                    }
                }
            } else {
                Section("Unlock every winter extra") {
                    Text("A one-time purchase for one Mac. Every winter update included. No subscription, no account.")
                        .foregroundStyle(.secondary)
                    Link("Buy Snowglade", destination: UpdateChecker.homepage)
                    TextField("Paste your license key or activation link", text: $key)
                    Button("Activate") { model.activate(key) }
                        .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                    if let notice = model.notice { Text(notice).font(.caption).foregroundStyle(.secondary) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct LockedBanner: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        HStack {
            Image(systemName: "lock.fill")
            Text("These come with a license.")
            Spacer()
        }
        .font(.callout)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.12)))
    }
}
