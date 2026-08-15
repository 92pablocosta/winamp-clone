import AppKit
import Foundation
import WinampSkin

/// The user's collection of skins.
///
/// Skins live in Application Support, not in the app bundle and not in the
/// repository: they are other people's work, and they belong to the user.
@MainActor
enum SkinLibrary {
    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.homeDirectoryForCurrentUser
        return base.appendingPathComponent("Winamp/Skins", isDirectory: true)
    }

    static func ensureDirectory() {
        try? FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true
        )
    }

    /// Every skin archive or unpacked skin folder in the library, by name.
    static func available() -> [(name: String, url: URL)] {
        ensureDirectory()
        let contents =
            (try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )) ?? []

        return contents
            .filter { url in
                let ext = url.pathExtension.lowercased()
                if ext == "wsz" || ext == "zip" { return true }
                var isDirectory: ObjCBool = false
                FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
                return isDirectory.boolValue
            }
            .map { (name: $0.deletingPathExtension().lastPathComponent, url: $0) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func isSkin(_ url: URL) -> Bool {
        ["wsz", "zip"].contains(url.pathExtension.lowercased())
    }

    /// Copies a skin into the library so it survives being dragged from a
    /// download folder that later gets emptied. Returns where it landed.
    @discardableResult
    static func install(_ url: URL) -> URL {
        ensureDirectory()
        let destination = directory.appendingPathComponent(url.lastPathComponent)
        guard destination != url else { return url }
        if FileManager.default.fileExists(atPath: destination.path) {
            return destination
        }
        do {
            try FileManager.default.copyItem(at: url, to: destination)
            return destination
        } catch {
            // Copying is a convenience; the skin can still be applied in place.
            return url
        }
    }

    /// Installs and applies a dropped skin, reporting anything that went wrong
    /// without preventing the skin from loading.
    @discardableResult
    static func apply(_ url: URL) -> Bool {
        let installed = install(url)
        switch SkinStore.shared.apply(url: installed) {
        case .success(let skin):
            if !skin.warnings.isEmpty {
                FileHandle.standardError.write(
                    Data("skin \(skin.name): \(skin.warnings.count) warnings\n".utf8)
                )
            }
            UserDefaults.standard.set(installed.path, forKey: "currentSkin")
            return true
        case .failure(let error):
            NSSound.beep()
            FileHandle.standardError.write(Data("skin: \(error)\n".utf8))
            return false
        }
    }

    /// Re-applies whatever skin was in use last time.
    static func restoreLastUsed() {
        guard let path = UserDefaults.standard.string(forKey: "currentSkin") else { return }
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        _ = SkinStore.shared.apply(url: url)
    }

    static func useBaseSkin() {
        UserDefaults.standard.removeObject(forKey: "currentSkin")
        SkinStore.shared.revertToBase()
    }
}
