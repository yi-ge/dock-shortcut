// Run from the repository root with:
// swiftc "dock shortcut/DockTile.swift" Tests/main.swift -o /tmp/dock-tests && /tmp/dock-tests
import AppKit

func app(_ id: String?) -> DockTile.Tile {
    .application(DockTile.App(url: nil, identifier: id, element: nil))
}

let finder = app("com.apple.finder")
let pinned = app("pinned")
let running = app("running")
let recent = app("recent")
let items: [DockTile.Tile] = [finder, pinned, .other, running, recent, .other]
assert(DockTile.select(items, index: 0)?.identifier == "pinned")
assert(DockTile.select(items, index: 1)?.identifier == "running")
assert(DockTile.select(items, index: 2)?.identifier == "recent")
assert(DockTile.select(items, index: 3) == nil)
assert(DockTile.select([finder, running, pinned], index: 0)?.identifier == "running")
assert(DockTile.select([finder, app(nil), running], index: 1)?.identifier == "running")
assert(DockTile.select([finder, .unavailable, running], index: 0) == nil)
assert(DockTile.select((1...10).map { app(String($0)) }, index: 9)?.identifier == "10")
for liveOrder in [false, true] {
    assert(DockTile.application(at: 0, finderFirst: true, liveOrder: liveOrder)?.identifier == "com.apple.finder")
    assert(DockTile.application(at: -1, finderFirst: true, liveOrder: liveOrder) == nil)
}
print("Dock selection tests passed")
