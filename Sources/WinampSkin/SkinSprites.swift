// Generated table. Do not edit by hand; regenerate if the atlas changes.
//
// Sprite rectangles for the classic skin format. These coordinates are
// interface facts about the file format — they are what makes a .wsz written in
// 1999 render correctly today. The artwork itself is never ours to ship; see
// CLAUDE.md.

import Foundation

/// Where a sprite lives inside its sheet, in skin pixels from the top left.
public struct SpriteRect: Sendable, Equatable {
    public let file: SkinFile
    public let x: Int
    public let y: Int
    public let width: Int
    public let height: Int

    public init(_ file: SkinFile, _ x: Int, _ y: Int, _ width: Int, _ height: Int) {
        self.file = file
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public enum Sprite: String, CaseIterable, Sendable {

    // MARK: - main.bmp
    case mainWindowBackground

    // MARK: - titlebar.bmp
    case mainTitleBar
    case mainTitleBarSelected
    case mainEasterEggTitleBar
    case mainEasterEggTitleBarSelected
    case mainOptionsButton
    case mainOptionsButtonDepressed
    case mainMinimizeButton
    case mainMinimizeButtonDepressed
    case mainShadeButton
    case mainShadeButtonDepressed
    case mainCloseButton
    case mainCloseButtonDepressed
    case mainClutterBarBackground
    case mainClutterBarBackgroundDisabled
    case mainClutterBarButtonOSelected
    case mainClutterBarButtonASelected
    case mainClutterBarButtonISelected
    case mainClutterBarButtonDSelected
    case mainClutterBarButtonVSelected
    case mainShadeBackground
    case mainShadeBackgroundSelected
    case mainShadeButtonSelected
    case mainShadeButtonSelectedDepressed
    case mainShadePositionBackground
    case mainShadePositionThumb
    case mainShadePositionThumbLeft
    case mainShadePositionThumbRight

    // MARK: - cbuttons.bmp
    case mainPreviousButton
    case mainPreviousButtonActive
    case mainPlayButton
    case mainPlayButtonActive
    case mainPauseButton
    case mainPauseButtonActive
    case mainStopButton
    case mainStopButtonActive
    case mainNextButton
    case mainNextButtonActive
    case mainEjectButton
    case mainEjectButtonActive

    // MARK: - shufrep.bmp
    case mainShuffleButton
    case mainShuffleButtonDepressed
    case mainShuffleButtonSelected
    case mainShuffleButtonSelectedDepressed
    case mainRepeatButton
    case mainRepeatButtonDepressed
    case mainRepeatButtonSelected
    case mainRepeatButtonSelectedDepressed
    case mainEqButton
    case mainEqButtonSelected
    case mainEqButtonDepressed
    case mainEqButtonDepressedSelected
    case mainPlaylistButton
    case mainPlaylistButtonSelected
    case mainPlaylistButtonDepressed
    case mainPlaylistButtonDepressedSelected

    // MARK: - posbar.bmp
    case mainPositionSliderBackground
    case mainPositionSliderThumb
    case mainPositionSliderThumbSelected

    // MARK: - volume.bmp
    case mainVolumeBackground
    case mainVolumeThumb
    case mainVolumeThumbSelected

    // MARK: - balance.bmp
    case mainBalanceBackground
    case mainBalanceThumb
    case mainBalanceThumbActive

    // MARK: - monoster.bmp
    case mainStereo
    case mainStereoSelected
    case mainMono
    case mainMonoSelected

    // MARK: - playpaus.bmp
    case mainPlayingIndicator
    case mainPausedIndicator
    case mainStoppedIndicator
    case mainNotWorkingIndicator
    case mainWorkingIndicator

    // MARK: - numbers.bmp
    case noMinusSign
    case minusSign
    case digit0
    case digit1
    case digit2
    case digit3
    case digit4
    case digit5
    case digit6
    case digit7
    case digit8
    case digit9

    // MARK: - numsEx.bmp
    case noMinusSignEx
    case minusSignEx
    case digit0Ex
    case digit1Ex
    case digit2Ex
    case digit3Ex
    case digit4Ex
    case digit5Ex
    case digit6Ex
    case digit7Ex
    case digit8Ex
    case digit9Ex

    // MARK: - eqmain.bmp
    case eqWindowBackground
    case eqTitleBar
    case eqTitleBarSelected
    case eqSliderBackground
    case eqSliderThumb
    case eqSliderThumbSelected
    case eqCloseButton
    case eqCloseButtonActive
    case eqMaximizeButtonActiveFallback
    case eqOnButton
    case eqOnButtonDepressed
    case eqOnButtonSelected
    case eqOnButtonSelectedDepressed
    case eqAutoButton
    case eqAutoButtonDepressed
    case eqAutoButtonSelected
    case eqAutoButtonSelectedDepressed
    case eqGraphBackground
    case eqGraphLineColors
    case eqPresetsButton
    case eqPresetsButtonSelected
    case eqPreampLine

    // MARK: - eqEx.bmp
    case eqShadeBackgroundSelected
    case eqShadeBackground
    case eqShadeVolumeSliderLeft
    case eqShadeVolumeSliderCenter
    case eqShadeVolumeSliderRight
    case eqShadeBalanceSliderLeft
    case eqShadeBalanceSliderCenter
    case eqShadeBalanceSliderRight
    case eqMaximizeButtonActive
    case eqMinimizeButtonActive
    case eqShadeCloseButton
    case eqShadeCloseButtonActive

    // MARK: - pledit.bmp
    case playlistTopTile
    case playlistTopLeftCorner
    case playlistTitleBar
    case playlistTopRightCorner
    case playlistTopTileSelected
    case playlistTopLeftSelected
    case playlistTitleBarSelected
    case playlistTopRightCornerSelected
    case playlistLeftTile
    case playlistRightTile
    case playlistBottomTile
    case playlistBottomLeftCorner
    case playlistBottomRightCorner
    case playlistVisualizerBackground
    case playlistShadeBackground
    case playlistShadeBackgroundLeft
    case playlistShadeBackgroundRight
    case playlistShadeBackgroundRightSelected
    case playlistScrollHandleSelected
    case playlistScrollHandle
    case playlistAddUrl
    case playlistAddUrlSelected
    case playlistAddDir
    case playlistAddDirSelected
    case playlistAddFile
    case playlistAddFileSelected
    case playlistRemoveAll
    case playlistRemoveAllSelected
    case playlistCrop
    case playlistCropSelected
    case playlistRemoveSelected
    case playlistRemoveSelectedSelected
    case playlistRemoveMisc
    case playlistRemoveMiscSelected
    case playlistInvertSelection
    case playlistInvertSelectionSelected
    case playlistSelectZero
    case playlistSelectZeroSelected
    case playlistSelectAll
    case playlistSelectAllSelected
    case playlistSortList
    case playlistSortListSelected
    case playlistFileInfo
    case playlistFileInfoSelected
    case playlistMiscOptions
    case playlistMiscOptionsSelected
    case playlistNewList
    case playlistNewListSelected
    case playlistSaveList
    case playlistSaveListSelected
    case playlistLoadList
    case playlistLoadListSelected
    case playlistAddMenuBar
    case playlistRemoveMenuBar
    case playlistSelectMenuBar
    case playlistMiscMenuBar
    case playlistListBar
    case playlistCloseSelected
    case playlistCollapseSelected
    case playlistExpandSelected
}

extension Sprite {
    /// The rectangle this sprite occupies in its sheet.
    public var rect: SpriteRect {
        switch self {
        case .mainWindowBackground: return SpriteRect(.main, 0, 0, 275, 116)
        case .mainTitleBar: return SpriteRect(.titlebar, 27, 15, 275, 14)
        case .mainTitleBarSelected: return SpriteRect(.titlebar, 27, 0, 275, 14)
        case .mainEasterEggTitleBar: return SpriteRect(.titlebar, 27, 72, 275, 14)
        case .mainEasterEggTitleBarSelected: return SpriteRect(.titlebar, 27, 57, 275, 14)
        case .mainOptionsButton: return SpriteRect(.titlebar, 0, 0, 9, 9)
        case .mainOptionsButtonDepressed: return SpriteRect(.titlebar, 0, 9, 9, 9)
        case .mainMinimizeButton: return SpriteRect(.titlebar, 9, 0, 9, 9)
        case .mainMinimizeButtonDepressed: return SpriteRect(.titlebar, 9, 9, 9, 9)
        case .mainShadeButton: return SpriteRect(.titlebar, 0, 18, 9, 9)
        case .mainShadeButtonDepressed: return SpriteRect(.titlebar, 9, 18, 9, 9)
        case .mainCloseButton: return SpriteRect(.titlebar, 18, 0, 9, 9)
        case .mainCloseButtonDepressed: return SpriteRect(.titlebar, 18, 9, 9, 9)
        case .mainClutterBarBackground: return SpriteRect(.titlebar, 304, 0, 8, 43)
        case .mainClutterBarBackgroundDisabled: return SpriteRect(.titlebar, 312, 0, 8, 43)
        case .mainClutterBarButtonOSelected: return SpriteRect(.titlebar, 304, 47, 8, 8)
        case .mainClutterBarButtonASelected: return SpriteRect(.titlebar, 312, 55, 8, 7)
        case .mainClutterBarButtonISelected: return SpriteRect(.titlebar, 320, 62, 8, 7)
        case .mainClutterBarButtonDSelected: return SpriteRect(.titlebar, 328, 69, 8, 8)
        case .mainClutterBarButtonVSelected: return SpriteRect(.titlebar, 336, 77, 8, 7)
        case .mainShadeBackground: return SpriteRect(.titlebar, 27, 42, 275, 14)
        case .mainShadeBackgroundSelected: return SpriteRect(.titlebar, 27, 29, 275, 14)
        case .mainShadeButtonSelected: return SpriteRect(.titlebar, 0, 27, 9, 9)
        case .mainShadeButtonSelectedDepressed: return SpriteRect(.titlebar, 9, 27, 9, 9)
        case .mainShadePositionBackground: return SpriteRect(.titlebar, 0, 36, 17, 7)
        case .mainShadePositionThumb: return SpriteRect(.titlebar, 20, 36, 3, 7)
        case .mainShadePositionThumbLeft: return SpriteRect(.titlebar, 17, 36, 3, 7)
        case .mainShadePositionThumbRight: return SpriteRect(.titlebar, 23, 36, 3, 7)
        case .mainPreviousButton: return SpriteRect(.cbuttons, 0, 0, 23, 18)
        case .mainPreviousButtonActive: return SpriteRect(.cbuttons, 0, 18, 23, 18)
        case .mainPlayButton: return SpriteRect(.cbuttons, 23, 0, 23, 18)
        case .mainPlayButtonActive: return SpriteRect(.cbuttons, 23, 18, 23, 18)
        case .mainPauseButton: return SpriteRect(.cbuttons, 46, 0, 23, 18)
        case .mainPauseButtonActive: return SpriteRect(.cbuttons, 46, 18, 23, 18)
        case .mainStopButton: return SpriteRect(.cbuttons, 69, 0, 23, 18)
        case .mainStopButtonActive: return SpriteRect(.cbuttons, 69, 18, 23, 18)
        case .mainNextButton: return SpriteRect(.cbuttons, 92, 0, 23, 18)
        case .mainNextButtonActive: return SpriteRect(.cbuttons, 92, 18, 22, 18)
        case .mainEjectButton: return SpriteRect(.cbuttons, 114, 0, 22, 16)
        case .mainEjectButtonActive: return SpriteRect(.cbuttons, 114, 16, 22, 16)
        case .mainShuffleButton: return SpriteRect(.shufrep, 28, 0, 47, 15)
        case .mainShuffleButtonDepressed: return SpriteRect(.shufrep, 28, 15, 47, 15)
        case .mainShuffleButtonSelected: return SpriteRect(.shufrep, 28, 30, 47, 15)
        case .mainShuffleButtonSelectedDepressed: return SpriteRect(.shufrep, 28, 45, 47, 15)
        case .mainRepeatButton: return SpriteRect(.shufrep, 0, 0, 28, 15)
        case .mainRepeatButtonDepressed: return SpriteRect(.shufrep, 0, 15, 28, 15)
        case .mainRepeatButtonSelected: return SpriteRect(.shufrep, 0, 30, 28, 15)
        case .mainRepeatButtonSelectedDepressed: return SpriteRect(.shufrep, 0, 45, 28, 15)
        case .mainEqButton: return SpriteRect(.shufrep, 0, 61, 23, 12)
        case .mainEqButtonSelected: return SpriteRect(.shufrep, 0, 73, 23, 12)
        case .mainEqButtonDepressed: return SpriteRect(.shufrep, 46, 61, 23, 12)
        case .mainEqButtonDepressedSelected: return SpriteRect(.shufrep, 46, 73, 23, 12)
        case .mainPlaylistButton: return SpriteRect(.shufrep, 23, 61, 23, 12)
        case .mainPlaylistButtonSelected: return SpriteRect(.shufrep, 23, 73, 23, 12)
        case .mainPlaylistButtonDepressed: return SpriteRect(.shufrep, 69, 61, 23, 12)
        case .mainPlaylistButtonDepressedSelected: return SpriteRect(.shufrep, 69, 73, 23, 12)
        case .mainPositionSliderBackground: return SpriteRect(.posbar, 0, 0, 248, 10)
        case .mainPositionSliderThumb: return SpriteRect(.posbar, 248, 0, 29, 10)
        case .mainPositionSliderThumbSelected: return SpriteRect(.posbar, 278, 0, 29, 10)
        case .mainVolumeBackground: return SpriteRect(.volume, 0, 0, 68, 420)
        case .mainVolumeThumb: return SpriteRect(.volume, 15, 422, 14, 11)
        case .mainVolumeThumbSelected: return SpriteRect(.volume, 0, 422, 14, 11)
        case .mainBalanceBackground: return SpriteRect(.balance, 9, 0, 38, 420)
        case .mainBalanceThumb: return SpriteRect(.balance, 15, 422, 14, 11)
        case .mainBalanceThumbActive: return SpriteRect(.balance, 0, 422, 14, 11)
        case .mainStereo: return SpriteRect(.monoster, 0, 12, 29, 12)
        case .mainStereoSelected: return SpriteRect(.monoster, 0, 0, 29, 12)
        case .mainMono: return SpriteRect(.monoster, 29, 12, 27, 12)
        case .mainMonoSelected: return SpriteRect(.monoster, 29, 0, 27, 12)
        case .mainPlayingIndicator: return SpriteRect(.playpaus, 0, 0, 9, 9)
        case .mainPausedIndicator: return SpriteRect(.playpaus, 9, 0, 9, 9)
        case .mainStoppedIndicator: return SpriteRect(.playpaus, 18, 0, 9, 9)
        // Corrected against real skins. The generated table had these 9 wide,
        // which overlaps them and runs past the end of the sheet: every skin
        // sampled ships playpaus.bmp at 42x9, and 3px each lands exactly on
        // that edge (36+3=39, 39+3=42).
        case .mainNotWorkingIndicator: return SpriteRect(.playpaus, 36, 0, 3, 9)
        case .mainWorkingIndicator: return SpriteRect(.playpaus, 39, 0, 3, 9)
        case .noMinusSign: return SpriteRect(.numbers, 9, 6, 5, 1)
        case .minusSign: return SpriteRect(.numbers, 20, 6, 5, 1)
        case .digit0: return SpriteRect(.numbers, 0, 0, 9, 13)
        case .digit1: return SpriteRect(.numbers, 9, 0, 9, 13)
        case .digit2: return SpriteRect(.numbers, 18, 0, 9, 13)
        case .digit3: return SpriteRect(.numbers, 27, 0, 9, 13)
        case .digit4: return SpriteRect(.numbers, 36, 0, 9, 13)
        case .digit5: return SpriteRect(.numbers, 45, 0, 9, 13)
        case .digit6: return SpriteRect(.numbers, 54, 0, 9, 13)
        case .digit7: return SpriteRect(.numbers, 63, 0, 9, 13)
        case .digit8: return SpriteRect(.numbers, 72, 0, 9, 13)
        case .digit9: return SpriteRect(.numbers, 81, 0, 9, 13)
        case .noMinusSignEx: return SpriteRect(.numsEx, 90, 0, 9, 13)
        case .minusSignEx: return SpriteRect(.numsEx, 99, 0, 9, 13)
        case .digit0Ex: return SpriteRect(.numsEx, 0, 0, 9, 13)
        case .digit1Ex: return SpriteRect(.numsEx, 9, 0, 9, 13)
        case .digit2Ex: return SpriteRect(.numsEx, 18, 0, 9, 13)
        case .digit3Ex: return SpriteRect(.numsEx, 27, 0, 9, 13)
        case .digit4Ex: return SpriteRect(.numsEx, 36, 0, 9, 13)
        case .digit5Ex: return SpriteRect(.numsEx, 45, 0, 9, 13)
        case .digit6Ex: return SpriteRect(.numsEx, 54, 0, 9, 13)
        case .digit7Ex: return SpriteRect(.numsEx, 63, 0, 9, 13)
        case .digit8Ex: return SpriteRect(.numsEx, 72, 0, 9, 13)
        case .digit9Ex: return SpriteRect(.numsEx, 81, 0, 9, 13)
        case .eqWindowBackground: return SpriteRect(.eqmain, 0, 0, 275, 116)
        case .eqTitleBar: return SpriteRect(.eqmain, 0, 149, 275, 14)
        case .eqTitleBarSelected: return SpriteRect(.eqmain, 0, 134, 275, 14)
        case .eqSliderBackground: return SpriteRect(.eqmain, 13, 164, 209, 129)
        case .eqSliderThumb: return SpriteRect(.eqmain, 0, 164, 11, 11)
        case .eqSliderThumbSelected: return SpriteRect(.eqmain, 0, 176, 11, 11)
        case .eqCloseButton: return SpriteRect(.eqmain, 0, 116, 9, 9)
        case .eqCloseButtonActive: return SpriteRect(.eqmain, 0, 125, 9, 9)
        case .eqMaximizeButtonActiveFallback: return SpriteRect(.eqmain, 254, 152, 9, 9)
        case .eqOnButton: return SpriteRect(.eqmain, 10, 119, 26, 12)
        case .eqOnButtonDepressed: return SpriteRect(.eqmain, 128, 119, 26, 12)
        case .eqOnButtonSelected: return SpriteRect(.eqmain, 69, 119, 26, 12)
        case .eqOnButtonSelectedDepressed: return SpriteRect(.eqmain, 187, 119, 26, 12)
        case .eqAutoButton: return SpriteRect(.eqmain, 36, 119, 32, 12)
        case .eqAutoButtonDepressed: return SpriteRect(.eqmain, 154, 119, 32, 12)
        case .eqAutoButtonSelected: return SpriteRect(.eqmain, 95, 119, 32, 12)
        case .eqAutoButtonSelectedDepressed: return SpriteRect(.eqmain, 213, 119, 32, 12)
        case .eqGraphBackground: return SpriteRect(.eqmain, 0, 294, 113, 19)
        case .eqGraphLineColors: return SpriteRect(.eqmain, 115, 294, 1, 19)
        case .eqPresetsButton: return SpriteRect(.eqmain, 224, 164, 44, 12)
        case .eqPresetsButtonSelected: return SpriteRect(.eqmain, 224, 176, 44, 12)
        case .eqPreampLine: return SpriteRect(.eqmain, 0, 314, 113, 1)
        case .eqShadeBackgroundSelected: return SpriteRect(.eqEx, 0, 0, 275, 14)
        case .eqShadeBackground: return SpriteRect(.eqEx, 0, 15, 275, 14)
        case .eqShadeVolumeSliderLeft: return SpriteRect(.eqEx, 1, 30, 3, 7)
        case .eqShadeVolumeSliderCenter: return SpriteRect(.eqEx, 4, 30, 3, 7)
        case .eqShadeVolumeSliderRight: return SpriteRect(.eqEx, 7, 30, 3, 7)
        case .eqShadeBalanceSliderLeft: return SpriteRect(.eqEx, 11, 30, 3, 7)
        case .eqShadeBalanceSliderCenter: return SpriteRect(.eqEx, 14, 30, 3, 7)
        case .eqShadeBalanceSliderRight: return SpriteRect(.eqEx, 17, 30, 3, 7)
        case .eqMaximizeButtonActive: return SpriteRect(.eqEx, 1, 38, 9, 9)
        case .eqMinimizeButtonActive: return SpriteRect(.eqEx, 1, 47, 9, 9)
        case .eqShadeCloseButton: return SpriteRect(.eqEx, 11, 38, 9, 9)
        case .eqShadeCloseButtonActive: return SpriteRect(.eqEx, 11, 47, 9, 9)
        case .playlistTopTile: return SpriteRect(.pledit, 127, 21, 25, 20)
        case .playlistTopLeftCorner: return SpriteRect(.pledit, 0, 21, 25, 20)
        case .playlistTitleBar: return SpriteRect(.pledit, 26, 21, 100, 20)
        case .playlistTopRightCorner: return SpriteRect(.pledit, 153, 21, 25, 20)
        case .playlistTopTileSelected: return SpriteRect(.pledit, 127, 0, 25, 20)
        case .playlistTopLeftSelected: return SpriteRect(.pledit, 0, 0, 25, 20)
        case .playlistTitleBarSelected: return SpriteRect(.pledit, 26, 0, 100, 20)
        case .playlistTopRightCornerSelected: return SpriteRect(.pledit, 153, 0, 25, 20)
        case .playlistLeftTile: return SpriteRect(.pledit, 0, 42, 12, 29)
        case .playlistRightTile: return SpriteRect(.pledit, 31, 42, 20, 29)
        case .playlistBottomTile: return SpriteRect(.pledit, 179, 0, 25, 38)
        case .playlistBottomLeftCorner: return SpriteRect(.pledit, 0, 72, 125, 38)
        case .playlistBottomRightCorner: return SpriteRect(.pledit, 126, 72, 150, 38)
        case .playlistVisualizerBackground: return SpriteRect(.pledit, 205, 0, 75, 38)
        case .playlistShadeBackground: return SpriteRect(.pledit, 72, 57, 25, 14)
        case .playlistShadeBackgroundLeft: return SpriteRect(.pledit, 72, 42, 25, 14)
        case .playlistShadeBackgroundRight: return SpriteRect(.pledit, 99, 57, 50, 14)
        case .playlistShadeBackgroundRightSelected: return SpriteRect(.pledit, 99, 42, 50, 14)
        case .playlistScrollHandleSelected: return SpriteRect(.pledit, 61, 53, 8, 18)
        case .playlistScrollHandle: return SpriteRect(.pledit, 52, 53, 8, 18)
        case .playlistAddUrl: return SpriteRect(.pledit, 0, 111, 22, 18)
        case .playlistAddUrlSelected: return SpriteRect(.pledit, 23, 111, 22, 18)
        case .playlistAddDir: return SpriteRect(.pledit, 0, 130, 22, 18)
        case .playlistAddDirSelected: return SpriteRect(.pledit, 23, 130, 22, 18)
        case .playlistAddFile: return SpriteRect(.pledit, 0, 149, 22, 18)
        case .playlistAddFileSelected: return SpriteRect(.pledit, 23, 149, 22, 18)
        case .playlistRemoveAll: return SpriteRect(.pledit, 54, 111, 22, 18)
        case .playlistRemoveAllSelected: return SpriteRect(.pledit, 77, 111, 22, 18)
        case .playlistCrop: return SpriteRect(.pledit, 54, 130, 22, 18)
        case .playlistCropSelected: return SpriteRect(.pledit, 77, 130, 22, 18)
        case .playlistRemoveSelected: return SpriteRect(.pledit, 54, 149, 22, 18)
        case .playlistRemoveSelectedSelected: return SpriteRect(.pledit, 77, 149, 22, 18)
        case .playlistRemoveMisc: return SpriteRect(.pledit, 54, 168, 22, 18)
        case .playlistRemoveMiscSelected: return SpriteRect(.pledit, 77, 168, 22, 18)
        case .playlistInvertSelection: return SpriteRect(.pledit, 104, 111, 22, 18)
        case .playlistInvertSelectionSelected: return SpriteRect(.pledit, 127, 111, 22, 18)
        case .playlistSelectZero: return SpriteRect(.pledit, 104, 130, 22, 18)
        case .playlistSelectZeroSelected: return SpriteRect(.pledit, 127, 130, 22, 18)
        case .playlistSelectAll: return SpriteRect(.pledit, 104, 149, 22, 18)
        case .playlistSelectAllSelected: return SpriteRect(.pledit, 127, 149, 22, 18)
        case .playlistSortList: return SpriteRect(.pledit, 154, 111, 22, 18)
        case .playlistSortListSelected: return SpriteRect(.pledit, 177, 111, 22, 18)
        case .playlistFileInfo: return SpriteRect(.pledit, 154, 130, 22, 18)
        case .playlistFileInfoSelected: return SpriteRect(.pledit, 177, 130, 22, 18)
        case .playlistMiscOptions: return SpriteRect(.pledit, 154, 149, 22, 18)
        case .playlistMiscOptionsSelected: return SpriteRect(.pledit, 177, 149, 22, 18)
        case .playlistNewList: return SpriteRect(.pledit, 204, 111, 22, 18)
        case .playlistNewListSelected: return SpriteRect(.pledit, 227, 111, 22, 18)
        case .playlistSaveList: return SpriteRect(.pledit, 204, 130, 22, 18)
        case .playlistSaveListSelected: return SpriteRect(.pledit, 227, 130, 22, 18)
        case .playlistLoadList: return SpriteRect(.pledit, 204, 149, 22, 18)
        case .playlistLoadListSelected: return SpriteRect(.pledit, 227, 149, 22, 18)
        case .playlistAddMenuBar: return SpriteRect(.pledit, 48, 111, 3, 54)
        case .playlistRemoveMenuBar: return SpriteRect(.pledit, 100, 111, 3, 72)
        case .playlistSelectMenuBar: return SpriteRect(.pledit, 150, 111, 3, 54)
        case .playlistMiscMenuBar: return SpriteRect(.pledit, 200, 111, 3, 54)
        case .playlistListBar: return SpriteRect(.pledit, 250, 111, 3, 54)
        case .playlistCloseSelected: return SpriteRect(.pledit, 52, 42, 9, 9)
        case .playlistCollapseSelected: return SpriteRect(.pledit, 62, 42, 9, 9)
        case .playlistExpandSelected: return SpriteRect(.pledit, 150, 42, 9, 9)
        }
    }

    /// The sheet this sprite is cut from.
    public var file: SkinFile { rect.file }
}

/// The bitmap font in text.bmp: a 31 x 3 grid of 5x6 cells used for the
/// scrolling title in the main window.
public enum BitmapFontTable {
    public static let cellWidth = 5
    public static let cellHeight = 6
    public static let columns = 31
    public static let rows = 3

    /// Character to its cell, as (row, column).
    public static let glyphs: [Character: (row: Int, column: Int)] = [
        "a": (0, 0),
        "b": (0, 1),
        "c": (0, 2),
        "d": (0, 3),
        "e": (0, 4),
        "f": (0, 5),
        "g": (0, 6),
        "h": (0, 7),
        "i": (0, 8),
        "j": (0, 9),
        "k": (0, 10),
        "l": (0, 11),
        "m": (0, 12),
        "n": (0, 13),
        "o": (0, 14),
        "p": (0, 15),
        "q": (0, 16),
        "r": (0, 17),
        "s": (0, 18),
        "t": (0, 19),
        "u": (0, 20),
        "v": (0, 21),
        "w": (0, 22),
        "x": (0, 23),
        "y": (0, 24),
        "z": (0, 25),
        "@": (0, 27),
        " ": (0, 30),
        "0": (1, 0),
        "1": (1, 1),
        "2": (1, 2),
        "3": (1, 3),
        "4": (1, 4),
        "5": (1, 5),
        "6": (1, 6),
        "7": (1, 7),
        "8": (1, 8),
        "9": (1, 9),
        ".": (1, 11),
        ":": (1, 12),
        "(": (1, 13),
        ")": (1, 14),
        "-": (1, 15),
        "'": (1, 16),
        "!": (1, 17),
        "_": (1, 18),
        "+": (1, 19),
        "\\": (1, 20),
        "/": (1, 21),
        "[": (1, 22),
        "]": (1, 23),
        "^": (1, 24),
        "&": (1, 25),
        "%": (1, 26),
        ",": (1, 27),
        "=": (1, 28),
        "#": (1, 30),
        "?": (2, 3),
        "*": (2, 4),
        "<": (1, 22),
        ">": (1, 23),
        "{": (1, 22),
        "}": (1, 23),

        // Cells the generated pass missed, recovered by hand.
        "\"": (0, 26),
        "\u{2026}": (1, 10),
        // Row two begins with the Nordic vowels, which is what puts "?" at
        // column 3 and "*" at column 4.
        "\u{00E5}": (2, 0),
        "\u{00F6}": (2, 1),
        "\u{00E4}": (2, 2),
    ]
}
