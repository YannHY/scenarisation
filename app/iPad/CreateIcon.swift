import AppKit

// L’icône de l’app iPad est le document Icon Composer partagé avec le Mac (assets/AppIcon.icon), référencé
// par le projet Xcode : iPadOS lui applique lui-même Liquid Glass et ses apparences claire, sombre et teintée.
// Ce script produit seulement BrandMark, l’image de l’icône affichée dans l’accueil et les crédits : iPadOS
// ne donne pas accès à l’icône rendue, on enregistre donc le rendu Liquid Glass qu’en fait macOS.
// Usage : swift iPad/CreateIcon.swift iPad/Resources/Assets.xcassets (depuis le dossier app/).
let destination = URL(fileURLWithPath: CommandLine.arguments[1])
let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../assets/AppIcon.icon").standardizedFileURL
let fileManager = FileManager.default
let work = fileManager.temporaryDirectory.appendingPathComponent("BrandMark-\(UUID().uuidString)")
defer { try? fileManager.removeItem(at: work) }

@discardableResult
func run(_ tool: String, _ arguments: [String]) throws -> Int32 {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    process.standardOutput = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { fatalError("\(tool) a échoué (\(process.terminationStatus))") }
    return process.terminationStatus
}

// Paquet d’app minimal portant l’icône compilée : macOS ne rend l’icône Liquid Glass que pour une app.
let app = work.appendingPathComponent("BrandMark.app")
let resources = app.appendingPathComponent("Contents/Resources")
try fileManager.createDirectory(at: resources, withIntermediateDirectories: true)
try fileManager.createDirectory(at: app.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
try run("/usr/bin/xcrun", ["actool", source.path, "--compile", resources.path, "--app-icon", "AppIcon",
                           "--platform", "macosx", "--minimum-deployment-target", "15.0",
                           "--output-partial-info-plist", work.appendingPathComponent("partial.plist").path])
try fileManager.copyItem(atPath: "/usr/bin/true", toPath: app.appendingPathComponent("Contents/MacOS/BrandMark").path)
let info: [String: String] = [
    "CFBundleIdentifier": "eu.scenarisation.brandmark.\(UUID().uuidString)", "CFBundleExecutable": "BrandMark",
    "CFBundlePackageType": "APPL", "CFBundleIconFile": "AppIcon", "CFBundleIconName": "AppIcon",
]
try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
    .write(to: app.appendingPathComponent("Contents/Info.plist"))
try run("/usr/bin/codesign", ["--force", "--sign", "-", app.path])

let pixels = 512
let icon = NSWorkspace.shared.icon(forFile: app.path)
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                              samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                              bytesPerRow: 0, bitsPerPixel: 0)!
NSAppearance(named: .aqua)!.performAsCurrentDrawingAppearance {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    icon.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
}
try bitmap.representation(using: .png, properties: [:])!
    .write(to: destination.appendingPathComponent("BrandMark.imageset/BrandMark.png"))
