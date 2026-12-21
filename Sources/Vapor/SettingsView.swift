import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject var model: VaporModel

    var body: some View {
        Form {
            Section("Wine engine") {
                HStack {
                    // Shown with ~ for the home folder, so no username appears on screen.
                    Text((model.winePath as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    Spacer()
                    Button("Choose…") { model.chooseWine() }
                }
                Text(model.wineFound ? "Engine found" : "Engine not found")
                    .font(.caption)
                    .foregroundStyle(model.wineFound ? Color.green : Color.red)
            }
            if model.wrapperApp != nil {
                Section("Graphics (CX engine)") {
                    Picker("Translator", selection: $model.renderer) {
                        ForEach(Renderer.allCases) { Text($0.label).tag($0) }
                    }
                    Toggle("Show FPS overlay (Metal HUD)", isOn: $model.showFPS)
                    Text("Applies the next time Steam starts. Quit Steam fully to switch.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Configure engine (Winetricks…)") { model.openEngineConfigure() }
                }
            }
            Section("Steam") {
                TextField("Launch options", text: $model.launchFlags)
                Button("Reset launch options") { model.launchFlags = Defaults.launchFlags }
                Toggle("Verbose Wine logs", isOn: $model.verboseLogs)
            }
            Section("Epic Games") {
                if let legendary = model.legendaryPath {
                    Text("Legendary: " + (legendary as NSString).abbreviatingWithTildeInPath)
                        .font(.caption).foregroundStyle(.secondary)
                    if model.epicSignedIn {
                        HStack {
                            Button("Sync library") { model.syncEpic() }
                            Button("Show Epic games folder") { model.showEpicFolder() }
                            Button("Sign out", role: .destructive) { model.signOutEpic() }
                        }
                    } else {
                        Text("Not signed in. Sign in from the library.").font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("Set up Epic from the library (installs Legendary).").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Setup") {
                Button("Show setup checklist") { model.showChecklist = true }
            }
            Section("Bottle") {
                HStack {
                    Button("Show bottle in Finder") { NSWorkspace.shared.open(Paths.bottle) }
                    Button("Wine settings (winecfg)") { model.runWinecfg() }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 540)
        .padding()
    }
}
