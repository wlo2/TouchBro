import SwiftUI
import ApplicationServices
import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import os

struct SettingsView: View {
    @AppStorage(DefaultsKeys.shortcutKey) private var shortcutKey = "C"
    @AppStorage(DefaultsKeys.shortcutModifiers) private var shortcutModifiers = ShortcutModifiers.command.rawValue
    @AppStorage(DefaultsKeys.isEnabled) private var isEnabled = true
    @State private var launchAtLoginEnabled = LaunchAtLogin.isEnabled

    private var modifiers: ShortcutModifiers {
        ShortcutModifiers(rawValue: shortcutModifiers)
    }

    private var shortcutDisplay: String {
        Shortcut.displayString(key: shortcutKey, modifiers: modifiers)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Force Click Action")
                .font(.title2)
                .bold()

            Toggle("Enabled", isOn: $isEnabled)

            VStack(alignment: .leading, spacing: 8) {
                Text("Shortcut")
                    .font(.headline)

                Text("Current: \(shortcutDisplay)")
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    Picker("Key", selection: $shortcutKey) {
                        ForEach(Shortcut.allowedKeys, id: \.self) { key in
                            Text(key).tag(key)
                        }
                    }
                    .frame(width: 90)

                    Toggle("Cmd", isOn: binding(for: .command))
                    Toggle("Opt", isOn: binding(for: .option))
                    Toggle("Ctrl", isOn: binding(for: .control))
                    Toggle("Shift", isOn: binding(for: .shift))
                }
            }

            Divider()

            PermissionsView()

            Divider()
            
            ExceptionsView()
            
            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Toggle("Start With macOS", isOn: Binding(
                    get: { launchAtLoginEnabled },
                    set: { newValue in
                        launchAtLoginEnabled = LaunchAtLogin.setEnabled(newValue)
                    }
                ))
            }

            Divider()

            VStack(spacing: 6) {
                Text("gggggJJJJJJJJJJJJJEEEEEEEBBBBbbbBDDDDDDDDdddddddDDDDT Industries 2026")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Link("GitHub", destination: URL(string: "https://github.com/wlo2/TouchBro")!)
                    .font(.footnote)

                Text("v" + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
        .frame(width: 520, alignment: .topLeading)
        .onAppear {
            launchAtLoginEnabled = LaunchAtLogin.isEnabled
        }
    }

    private func binding(for modifier: ShortcutModifiers) -> Binding<Bool> {
        Binding(
            get: { modifiers.contains(modifier) },
            set: { newValue in
                var updated = modifiers
                if newValue {
                    updated.insert(modifier)
                } else {
                    updated.remove(modifier)
                }
                shortcutModifiers = updated.rawValue
            }
        )
    }
}

private struct PermissionsView: View {
    @State private var accessibilityGranted = Permissions.accessibilityGranted

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Permissions")
                .font(.headline)

            HStack {
                Text("Accessibility")
                Spacer()
                Text(accessibilityGranted ? "Granted" : "Needed")
                    .foregroundStyle(accessibilityGranted ? .green : .red)
            }

            HStack(spacing: 12) {
                Button("Request Accessibility") {
                    Permissions.requestAccessibility()
                    refresh()
                }
            }
            .buttonStyle(.bordered)

            Text("TouchBro uses mouse event monitors, so Input Monitoring is not required.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Text("On macOS 27.3 and later, this is under System & App Protection Override: turn on Control Your Entire Mac and All Apps for TouchBro. The status updates within a few seconds.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: Permissions.accessibilityDidChange)) { _ in
            refresh()
        }
    }

    private func refresh() {
        accessibilityGranted = Permissions.accessibilityGranted
    }
}

private struct ExceptionsView: View {
    @State private var excludedApps: [String] = []
    @State private var selection: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Exceptions")
                .font(.headline)
            
            Text("TouchBro will not trigger in these applications:")
                .font(.footnote)
                .foregroundStyle(.secondary)
            
            List(selection: $selection) {
                ForEach(excludedApps, id: \.self) { bundleId in
                    Text(bundleId)
                }
            }
            .frame(height: 100)
            .border(Color.secondary.opacity(0.2))
            
            HStack(spacing: 12) {
                Button("+ Add App") {
                    DispatchQueue.main.async {
                        let panel = NSOpenPanel()
                        panel.allowedContentTypes = [.application]
                        panel.allowsMultipleSelection = false
                        panel.canChooseDirectories = false
                        panel.canChooseFiles = true
                        
                        NSApp.activate(ignoringOtherApps: true)
                        
                        if panel.runModal() == .OK, let url = panel.url {
                            if let bundle = Bundle(url: url), let bundleId = bundle.bundleIdentifier {
                                if !excludedApps.contains(bundleId) {
                                    excludedApps.append(bundleId)
                                    save()
                                }
                            }
                        }
                    }
                }
                
                Button("- Remove Selected") {
                    if let sel = selection {
                        excludedApps.removeAll { $0 == sel }
                        selection = nil
                        save()
                    }
                }
                .disabled(selection == nil)
            }
        }
        .onAppear {
            load()
        }
    }
    
    private func load() {
        excludedApps = UserDefaults.standard.stringArray(forKey: DefaultsKeys.excludedApps) ?? []
    }
    
    private func save() {
        UserDefaults.standard.set(excludedApps, forKey: DefaultsKeys.excludedApps)
    }
}

enum Permissions {
    /// Run with this argument, TouchBro only reports AXIsProcessTrusted() in its exit status.
    static let accessibilityCheckArgument = "--accessibility-check"
    static let accessibilityDidChange = Notification.Name("TouchBroAccessibilityDidChange")

    /// Since macOS 27.3, AXIsProcessTrusted() keeps its first answer for the life of the process
    /// and misses a later grant, so a `false` is checked again in a new process.
    private static let confirmedByFreshProcess = OSAllocatedUnfairLock(initialState: false)

    static var accessibilityGranted: Bool {
        confirmedByFreshProcess.withLock { $0 } || AXIsProcessTrusted()
    }

    /// Asks a short-lived copy of TouchBro, which has no cached answer. Blocks up to 2 s, so
    /// call it off the main thread.
    static func recheckInFreshProcess() -> Bool {
        if accessibilityGranted { return true }
        guard let executable = Bundle.main.executableURL else { return false }

        let process = Process()
        process.executableURL = executable
        process.arguments = [accessibilityCheckArgument]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        do {
            try process.run()
        } catch {
            return false
        }
        guard exited.wait(timeout: .now() + 2) == .success else {
            process.terminate()
            return false
        }
        guard process.terminationReason == .exit, process.terminationStatus == 0 else { return false }

        confirmedByFreshProcess.withLock { $0 = true }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: accessibilityDidChange, object: nil)
        }
        return true
    }

    static func requestAccessibility() {
        guard !accessibilityGranted else { return }
        // The prompt is what adds TouchBro to the Accessibility list. macOS may not show it again
        // after it was dismissed, so the page is opened too.
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        else { return }
        NSWorkspace.shared.open(url)
    }
}

enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Returns the real state afterwards, so a failed change flips the toggle back.
    static func setEnabled(_ enabled: Bool) -> Bool {
        _ = try? (enabled ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister())
        return isEnabled
    }
}
