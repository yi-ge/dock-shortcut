// Pinned app lookup adapted from https://github.com/kcrawford/dockutil/blob/main/dockutil/DockTile.swift
// Copyright © 2022 Kyle Crawford. All rights reserved.

import AppKit

enum DockTile {
    static let liveOrderKey = "preference_liveDockOrder"
    static let finder = "com.apple.finder"

    struct App {
        let url: URL?
        let identifier: String?
        let element: AXUIElement?

        func open() {
            if let url {
                let configuration = NSWorkspace.OpenConfiguration()
                configuration.activates = true
                NSWorkspace.shared.openApplication(at: url, configuration: configuration, completionHandler: nil)
            } else if let element {
                // Some Dock icons have an action but no file URL.
                AXUIElementPerformAction(element, kAXPressAction as CFString)
            }
        }
    }

    static func application(at slot: Int, finderFirst: Bool, liveOrder: Bool) -> App? {
        guard slot >= 0 else { return nil }
        if finderFirst && slot == 0 { return installedApp(finder) }
        let index = finderFirst ? slot - 1 : slot
        guard liveOrder, AXIsProcessTrusted(), let items = dockItems() else {
            return pinnedApp(at: index)
        }
        let finderName = NSRunningApplication.runningApplications(withBundleIdentifier: finder).first?.localizedName
        let tiles = items.lazy.map { item -> Tile in
            guard let role = attribute(item, kAXSubroleAttribute) as? String else { return .unavailable }
            guard role == kAXApplicationDockItemSubrole else { return .other }

            let value = attribute(item, kAXURLAttribute)
            let url = (value as? URL) ?? (value as? String).flatMap(URL.init(string:))
            let fileURL = url.flatMap { $0.isFileURL ? $0 : nil }
            let identifier = fileURL.flatMap { Bundle(url: $0)?.bundleIdentifier }
            if identifier == nil, let finderName, attribute(item, kAXTitleAttribute) as? String == finderName {
                return .other
            }
            return .application(App(url: fileURL, identifier: identifier, element: item))
        }
        return select(tiles, index: index)
    }

    enum Tile {
        case application(App)
        case other
        case unavailable
    }

    // AXList children follow native Dock order, including unpinned and recent apps.
    // Stop on a failed read instead of silently shifting every subsequent shortcut.
    static func select<Tiles: Sequence>(_ tiles: Tiles, index: Int) -> App? where Tiles.Element == Tile {
        var remaining = index
        for tile in tiles {
            switch tile {
            case .unavailable: return nil
            case .other: continue
            case .application(let app):
                if app.identifier == finder { continue }
                if remaining == 0 { return app }
                remaining -= 1
            }
        }
        return nil
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private static func dockItems() -> [AXUIElement]? {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
            return nil
        }
        let root = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.25)
        guard let children = attribute(root, kAXChildrenAttribute) as? [AXUIElement],
              let list = children.first(where: { attribute($0, kAXRoleAttribute) as? String == kAXListRole })
        else { return nil }
        return attribute(list, kAXChildrenAttribute) as? [AXUIElement]
    }

    private static func installedApp(_ identifier: String) -> App? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) else { return nil }
        return App(url: url, identifier: identifier, element: nil)
    }

    static var pinnedTiles: [[String: Any]] {
        let domain = "com.apple.dock" as CFString
        CFPreferencesAppSynchronize(domain)
        return CFPreferencesCopyAppValue("persistent-apps" as CFString, domain) as? [[String: Any]] ?? []
    }

    private static func pinnedApp(at index: Int) -> App? {
        let tiles = pinnedTiles
        guard tiles.indices.contains(index),
              let data = tiles[index]["tile-data"] as? [String: Any],
              let identifier = data["bundle-identifier"] as? String,
              !identifier.isEmpty else { return nil }
        return installedApp(identifier)
    }
}
