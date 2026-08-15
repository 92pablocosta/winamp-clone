import Foundation
import WinampSkin

// Decodes a skin and writes every sprite out as a PNG, plus a report of what
// was found, missing, or malformed. When a skin renders wrong, dump it and look
// at the sprites before touching rendering code.
//
// Phase 1 fills this in. For now it reports the sheets the format defines.

let arguments = CommandLine.arguments.dropFirst()

guard let skinPath = arguments.first else {
    print("usage: SkinDump <skin.wsz|directory> [--out <directory>]")
    print("")
    print("Sheets defined by the classic skin format:")
    for file in SkinFile.allCases {
        let size = file.nominalSize.map { "\($0.width)x\($0.height)" } ?? "variable"
        let required = SkinFile.required.contains(file) ? "required" : "optional"
        print("  \(file.rawValue.padding(toLength: 14, withPad: " ", startingAt: 0)) \(size.padding(toLength: 10, withPad: " ", startingAt: 0)) \(required)")
    }
    exit(1)
}

print("SkinDump: \(skinPath)")
print("Not implemented yet — see PLAN.md, Phase 1.")
exit(1)
