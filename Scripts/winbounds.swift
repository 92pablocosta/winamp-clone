#!/usr/bin/env swift
// Reports the on-screen bounds of our windows, straight from the window server.
//
// This is the check that matters for fidelity: it reads what the system
// actually put on screen, not what the app believes its frame to be. Reading
// window geometry needs no screen recording permission.
//
//   swift Scripts/winbounds.swift [owner]      default owner: Winamp

import CoreGraphics
import Foundation

let owner = CommandLine.arguments.dropFirst().first ?? "Winamp"

guard
    let windows = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
    ) as? [[String: Any]]
else {
    FileHandle.standardError.write(Data("error: window list unavailable\n".utf8))
    exit(1)
}

let matches = windows.filter { $0[kCGWindowOwnerName as String] as? String == owner }

guard !matches.isEmpty else {
    print("no on-screen windows owned by \"\(owner)\"")
    exit(1)
}

for window in matches {
    guard
        let boundsDict = window[kCGWindowBounds as String] as? [String: Any],
        let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary)
    else { continue }

    let number = window[kCGWindowNumber as String] as? Int ?? -1
    let layer = window[kCGWindowLayer as String] as? Int ?? 0
    let width = Int(bounds.width.rounded())
    let height = Int(bounds.height.rounded())
    let x = Int(bounds.origin.x.rounded())
    let y = Int(bounds.origin.y.rounded())

    print("#\(number) layer \(layer)  origin \(x),\(y)  size \(width)x\(height)")
}
