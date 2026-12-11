import AppKit
import Foundation
import GriswoldKit

// Developer tools: `Snowglade --snapshot out.png` renders the simulation to a
// file instead of launching the app; `--render-art <dir>` writes every wallpaper
// thumbnail and folder icon there. Everything else starts the menu bar app.
let arguments = CommandLine.arguments
if SnapshotCommand.handles(arguments) {
    exit(SnapshotCommand.run(arguments))
}
if let index = arguments.firstIndex(of: "--render-art"), index + 1 < arguments.count {
    let dir = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    func save(_ image: NSImage, _ name: String) {
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: dir.appendingPathComponent(name))
    }
    for recipe in Wallpapers.all { if let t = Wallpapers.thumbnail(recipe) { save(t, "wall-\(recipe.id).png") } }
    for style in FolderStyle.allCases { save(FolderIcons.image(style, side: 256), "folder-\(style.rawValue).png") }
    exit(0)
}
GriswoldApp.run()
