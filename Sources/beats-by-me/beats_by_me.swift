import SwiftUI
import AppKit
import ServiceManagement
internal import Combine

@main
struct SwatchBeatsApp: App {
    @StateObject private var model = BeatsModel()

    var body: some Scene {
        // Menu bar item
        MenuBarExtra(content: {
            // MENU CONTENT
            Button("Copy \(model.copyIncludesAt ? "" : "beats without @")") {
                model.copyToPasteboard()
            }
            Divider()
            SettingsLink { Text("Preferences…") }
            Button("Quit") { NSApp.terminate(nil) }
                .keyboardShortcut("q", modifiers: [.command])
        }, label: {
            // MENUBAR TITLE
            Text(model.title)
                .font(.system(.body, design: .monospaced))
                .help("Swatch Internet Time (@beats)")
        })
        .menuBarExtraStyle(.menu) // standard menu

        // Preferences window
        Settings {
            PreferencesView()
        }
    }
}

// MARK: - Model

final class BeatsModel: ObservableObject {
//    var objectWillChange: ObservableObjectPublisher
    
    @AppStorage("showTenths") var showTenths: Bool = false { didSet { updateTitle() } }
    @AppStorage("copyIncludesAt") var copyIncludesAt: Bool = true
    @AppStorage("launchAtLogin") var launchAtLogin: Bool = false

    @Published var title: String = "@000"

    private var timer: Timer?

    init() {
        // Sync stored toggle with actual system state (macOS 13+)
        if #available(macOS 13.0, *) {
            let enabled = (SMAppService.mainApp.status == .enabled)
            if enabled != launchAtLogin { launchAtLogin = enabled }
        }
        start()
    }

    deinit { timer?.invalidate() }

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateTitle()
        }
        RunLoop.main.add(timer!, forMode: .common)
        updateTitle()
    }

    func updateTitle() {
        let beatsValue = Self.swatchBeatsDouble(from: Date())
        if showTenths {
            title = "@\(Self.formatTenths(beatsValue))"
        } else {
            title = "@\(String(format: "%03d", Int(floor(beatsValue)) % 1000))"
        }
    }

    func copyToPasteboard() {
        let text = copyIncludesAt ? title : String(title.dropFirst())
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    func openPreferences() {
        NSApp.activate(ignoringOtherApps: true)
        // SwiftUI way to open Settings (works on macOS 13+)
        NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
    }

    // Swatch Internet Time math
    static func swatchBeatsDouble(from date: Date) -> Double {
        let utc = date.timeIntervalSince1970
        let bmt = utc + 3600.0 // UTC+1 fixed (no DST)
        let secondsInDay = (bmt.truncatingRemainder(dividingBy: 86400.0) + 86400.0)
            .truncatingRemainder(dividingBy: 86400.0)
        let beats = secondsInDay / 86.4
        return beats >= 0 ? beats.truncatingRemainder(dividingBy: 1000.0)
                          : (beats.truncatingRemainder(dividingBy: 1000.0) + 1000.0)
    }

    static func formatTenths(_ beats: Double) -> String {
        let whole = Int(floor(beats)) % 1000
        let tenth = Int((beats - floor(beats)) * 10.0 + 0.0001) % 10
        return "\(String(format: "%03d", whole)).\(tenth)"
    }
}

// MARK: - Preferences

struct PreferencesView: View {
    @AppStorage("showTenths") private var showTenths: Bool = false
    @AppStorage("copyIncludesAt") private var copyIncludesAt: Bool = true
    @AppStorage("launchAtLogin") private var launchAtLogin: Bool = false

    @State private var errorText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Form {
                Toggle("Show tenths (e.g., @123.4)", isOn: $showTenths)
                Toggle("Copy includes “@”", isOn: $copyIncludesAt)
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { oldValue, newValue in
                        setLaunchAtLogin(newValue)
                    }
                    .help("Start this app automatically when you log in (macOS 13+).")
            }
            .padding(.top, 8)

            if let errorText {
                Text("Couldn’t change Launch at login: \(errorText)")
                    .font(.footnote)
                    .foregroundColor(.red)
            }

            Divider()
            Text("Swatch Internet Time uses BMT (UTC+1 year-round). 1 beat = 86.4 seconds.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .padding(20)
        .frame(width: 420)
        .onAppear(perform: syncLaunchAtLoginState)
    }

    private func syncLaunchAtLoginState() {
        if #available(macOS 13.0, *) {
            let enabled = (SMAppService.mainApp.status == .enabled)
            if enabled != launchAtLogin {
                launchAtLogin = enabled
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        guard #available(macOS 13.0, *) else {
            errorText = "Requires macOS 13 or later."
            launchAtLogin = false
            return
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            errorText = nil
        } catch {
            launchAtLogin.toggle() // revert
            errorText = error.localizedDescription
        }
    }
}
