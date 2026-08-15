import Foundation
import WinampSkin

/// Finds and holds the skin the app is currently wearing.
///
/// The default skin ships inside the bundle. When running unbundled during
/// development the bundle has no resources, so the source tree is searched too.
@MainActor
final class SkinStore {
    static let shared = SkinStore()

    private(set) var current: Skin
    private(set) var base: Skin

    /// Posted whenever the skin changes. A notification rather than a single
    /// closure because every window needs to hear it, not just whichever one
    /// registered last.
    static let didChange = Notification.Name("WinampSkinDidChange")

    private init() {
        let loaded = Self.loadBase()
        self.base = loaded
        self.current = loaded
    }

    /// Applies a skin from a `.wsz`, `.zip`, or directory. Anything the skin
    /// omits falls back to the base skin, sheet by sheet.
    @discardableResult
    func apply(url: URL) -> Result<Skin, Error> {
        do {
            let skin = try SkinLoader.load(url: url, fallback: base)
            current = skin
            NotificationCenter.default.post(name: Self.didChange, object: nil)
            return .success(skin)
        } catch {
            return .failure(error)
        }
    }

    func revertToBase() {
        current = base
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }

    // MARK: - Locating the base skin

    private static func loadBase() -> Skin {
        for candidate in baseSkinCandidates() {
            if let skin = try? SkinLoader.load(url: candidate) {
                return skin
            }
        }
        // Nothing on disk: fall back to an empty skin so the app still runs and
        // the failure is visible rather than fatal.
        FileHandle.standardError.write(
            Data("Winamp: no base skin found; windows will render empty.\n".utf8)
        )
        return SkinLoader.build(members: [:], name: "empty")
    }

    private static func baseSkinCandidates() -> [URL] {
        var candidates: [URL] = []
        if let resources = Bundle.main.resourceURL {
            candidates.append(resources.appendingPathComponent("BaseSkin"))
        }
        // Development: running the binary straight out of .build.
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        candidates.append(cwd.appendingPathComponent("Resources/BaseSkin"))
        return candidates
    }
}
