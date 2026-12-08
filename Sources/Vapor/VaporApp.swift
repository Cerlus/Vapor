import SwiftUI

@main
struct VaporApp: App {
    @StateObject private var model = VaporModel()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup("Vapor") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 780, minHeight: 540)
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Vapor") { openWindow(id: "about") }
            }
        }

        Window("About Vapor", id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView().environmentObject(model)
        }
    }
}
