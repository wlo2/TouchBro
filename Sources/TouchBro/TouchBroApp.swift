import SwiftUI
import AppKit

// Plain AppKit entry point: a SwiftUI App needs a scene, and its placeholder
// Settings scene showed up as an empty "TouchBro Settings" window.
@main
enum TouchBroApp {
    static func main() {
        if CommandLine.arguments.contains(Permissions.accessibilityCheckArgument) {
            exit(AXIsProcessTrusted() ? 0 : 1)
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let monitor = ForceClickMonitor()
    private var statusItem: NSStatusItem?
    private var enabledItem: NSMenuItem?
    private var shortcutInfoItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerDefaults()
        setupStatusItem()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            guard !Permissions.accessibilityGranted else { return }
            SettingsWindowController.shared.show()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.shared.show()
        return true
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenuState()
    }

    @objc private func openSettings() {
        SettingsWindowController.shared.show()
    }

    @objc private func toggleEnabled() {
        let defaults = UserDefaults.standard
        let current = defaults.bool(forKey: DefaultsKeys.isEnabled)
        defaults.set(!current, forKey: DefaultsKeys.isEnabled)
        refreshMenuState()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func registerDefaults() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [
            DefaultsKeys.shortcutKey: "C",
            DefaultsKeys.shortcutModifiers: ShortcutModifiers.command.rawValue,
            DefaultsKeys.isEnabled: true,
            DefaultsKeys.debugLogging: false,
            DefaultsKeys.excludedApps: ["com.apple.finder"]
        ])
    }

    private func setupStatusItem() {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = statusItem

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "hand.tap", accessibilityDescription: "TouchBro")
            button.image?.isTemplate = true
            button.toolTip = "TouchBro"
        }

        let menu = NSMenu()
        menu.delegate = self

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let enabledItem = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "")
        enabledItem.target = self
        self.enabledItem = enabledItem
        menu.addItem(enabledItem)

        let shortcutInfoItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        shortcutInfoItem.isEnabled = false
        self.shortcutInfoItem = shortcutInfoItem
        menu.addItem(shortcutInfoItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit TouchBro", action: #selector(quitApp), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        refreshMenuState()
    }

    private func refreshMenuState() {
        let defaults = UserDefaults.standard
        let isEnabled = defaults.bool(forKey: DefaultsKeys.isEnabled)
        enabledItem?.state = isEnabled ? .on : .off

        let (key, modifiers) = Shortcut.current
        let display = Shortcut.displayString(key: key, modifiers: modifiers)
        shortcutInfoItem?.title = "Force Click -> \(display)"
    }
}

final class SettingsWindowController {
    static let shared = SettingsWindowController()

    private var window: NSWindow?

    private init() { }

    func show() {
        DispatchQueue.main.async {
            if self.window == nil {
                self.window = self.makeWindow()
            }

            NSApp.activate(ignoringOtherApps: true)
            self.window?.makeKeyAndOrderFront(nil)
            self.window?.orderFrontRegardless()
        }
    }

    private func makeWindow() -> NSWindow {
        let hostingController = NSHostingController(rootView: SettingsView())
        let window = NSWindow(contentViewController: hostingController)
        window.title = "TouchBro Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 520, height: 620))
        window.minSize = NSSize(width: 520, height: 620)
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}
