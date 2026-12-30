import SwiftUI

private func openTrail() {
    let workspace = NSWorkspace.shared
    if let url = workspace.urlForApplication(withBundleIdentifier: "io.github.bloodtrail") {
        workspace.openApplication(at: url, configuration: .init())
    } else { NSSound.beep() }
}

private final class DragSurface: NSHostingView<AnyView> {
    override func hitTest(_ point: NSPoint) -> NSView? { self }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { openTrail() }
        else { window?.performDrag(with: event) }
    }
}

@main final class Desktop: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var panels = [Tile: NSPanel]()
    private var item: NSStatusItem!
    private let defaults = UserDefaults.standard
    private var previous: Ticks?
    private var busy = false
    private var last = Reading()
    private var timer: Timer?

    static func main() {
        let app = NSApplication.shared
        let delegate = Desktop()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: "Blood Trail Widgets")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        let enabled = defaults.stringArray(forKey: "tiles") ?? [Tile.overview.rawValue]
        for tile in Tile.allCases where enabled.contains(tile.rawValue) { show(tile) }
        previous = ticks()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.refresh() }
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in self.refresh() }
        timer?.tolerance = 0.5
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        item.button?.performClick(nil)
        return false
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for tile in Tile.allCases {
            let entry = menu.addItem(withTitle: tile.rawValue, action: #selector(toggle(_:)), keyEquivalent: "")
            entry.target = self
            entry.state = panels[tile] == nil ? .off : .on
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Arrange on Desktop", action: #selector(arrange), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Open Blood Trail", action: #selector(launch), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quit Widgets", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func launch() { openTrail() }

    @objc private func toggle(_ sender: NSMenuItem) {
        guard let tile = Tile(rawValue: sender.title) else { return }
        if let panel = panels.removeValue(forKey: tile) {
            panel.orderOut(nil)
            panel.setFrameAutosaveName("")
        } else { show(tile) }
        defaults.set(Tile.allCases.filter { panels[$0] != nil }.map(\.rawValue), forKey: "tiles")
        refresh()
    }

    private func origin(_ size: NSSize, avoiding frames: [NSRect]) -> NSPoint {
        let screen = NSScreen.main!.visibleFrame.insetBy(dx: 14, dy: 14)
        for y in stride(from: screen.maxY - size.height, through: screen.minY, by: -180) {
            for x in stride(from: screen.minX, through: screen.maxX - size.width, by: 180) {
                let box = NSRect(origin: NSPoint(x: x, y: y), size: size)
                if !frames.contains(where: { $0.intersects(box) }) { return box.origin }
            }
        }
        return screen.origin
    }

    @objc private func arrange() {
        var frames = [NSRect]()
        for tile in Tile.allCases {
            guard let panel = panels[tile] else { continue }
            panel.setFrameOrigin(origin(panel.frame.size, avoiding: frames))
            frames.append(panel.frame)
        }
    }

    private func show(_ tile: Tile) {
        let size = NSSize(width: tile.wide ? 348 : 168, height: 168)
        let box = NSRect(origin: origin(size, avoiding: panels.values.map(\.frame)), size: size)
        let panel = NSPanel(contentRect: box, styleMask: [.borderless, .nonactivatingPanel],
                          backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hidesOnDeactivate = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.setFrameAutosaveName("BloodTrail \(tile.rawValue)")
        panels[tile] = panel
        draw(tile, panel)
        panel.orderFrontRegardless()
    }

    private func draw(_ tile: Tile, _ panel: NSPanel) {
        let face = Face(tile: tile, r: last).background(ink).clipShape(RoundedRectangle(cornerRadius: 20))
            .allowsHitTesting(false)
        if let host = panel.contentView as? DragSurface {
            host.rootView = AnyView(face)
        } else {
            panel.contentView = DragSurface(rootView: AnyView(face))
        }
    }

    private func refresh() {
        guard !busy, !panels.isEmpty else { return }
        busy = true
        let detail = panels[.tasks] != nil || panels[.trail] != nil
        let network = panels[.trail] != nil
        let start = previous
        previous = ticks()
        DispatchQueue.global(qos: .utility).async {
            let data = sample(since: start, detail: detail, network: network)
            DispatchQueue.main.async {
                self.last = data
                for (tile, panel) in self.panels { self.draw(tile, panel) }
                self.busy = false
            }
        }
    }
}
