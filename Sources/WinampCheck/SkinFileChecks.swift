import WinampSkin

func runSkinFileChecks(_ check: CheckRunner) {
    check.suite("Skin file table") {
        // Archive lookup folds case, so the canonical names must be lowercase
        // for the fold to be a no-op on our side.
        for file in SkinFile.allCases {
            check.expect(
                file.rawValue == file.rawValue.lowercased(),
                "\(file.rawValue) is not lowercase"
            )
        }
        for file in SkinConfigFile.allCases {
            check.expect(
                file.rawValue == file.rawValue.lowercased(),
                "\(file.rawValue) is not lowercase"
            )
        }

        for file in SkinFile.required {
            check.expect(
                file.nominalSize != nil,
                "\(file.rawValue) is required but declares no nominal size"
            )
        }

        // Cross-checked against two independent descriptions of the format.
        check.equal(SkinFile.main.nominalSize?.width, 275, "main.bmp width")
        check.equal(SkinFile.main.nominalSize?.height, 116, "main.bmp height")
        check.equal(SkinFile.eqmain.nominalSize?.height, 315, "eqmain.bmp height")
        // 31 columns of 5px, 3 rows of 6px.
        check.equal(SkinFile.text.nominalSize?.width, 155, "text.bmp width")
        check.equal(SkinFile.text.nominalSize?.height, 18, "text.bmp height")
        // 12 cells of 9px.
        check.equal(SkinFile.numsEx.nominalSize?.width, 108, "nums_ex.bmp width")
    }
}
