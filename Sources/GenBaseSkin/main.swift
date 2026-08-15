import Foundation
import WinampSkin

// Draws the default skin. Every pixel is authored here, in code, from a single
// palette so the colors stay editable and the geometry stays provably correct.
//
// Phase 2 fills this in. Output goes to Resources/BaseSkin and is committed so
// the app builds without running this tool.

let arguments = Array(CommandLine.arguments.dropFirst())
var outputPath = "Resources/BaseSkin"

var index = 0
while index < arguments.count {
    if arguments[index] == "--out", index + 1 < arguments.count {
        outputPath = arguments[index + 1]
        index += 2
    } else {
        print("usage: GenBaseSkin [--out <directory>]")
        exit(1)
    }
}

print("GenBaseSkin -> \(outputPath)")
print("Sheets to paint: \(SkinFile.required.map(\.rawValue).joined(separator: ", "))")
print("Not implemented yet — see PLAN.md, Phase 2.")
exit(1)
