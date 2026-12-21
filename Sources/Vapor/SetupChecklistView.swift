import SwiftUI
import AppKit

/// First-run guided setup: four steps that tick themselves off as Vapor
/// detects each piece on the Mac.
struct SetupChecklistView: View {
    @EnvironmentObject var model: VaporModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Let's get Steam brewing")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    Text("Four steps. Vapor checks each one automatically and ticks it off. Nothing is installed without you clicking.")
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 4)

                StepRow(number: 1, done: model.hasHomebrew,
                        title: "Homebrew",
                        detail: "The Mac package manager Vapor uses to install Sikarugir. Homebrew's installer needs your password, so it runs in Terminal.") {
                    Link("Get Homebrew", destination: URL(string: "https://brew.sh")!)
                    Button("Check again") { model.refresh() }
                }

                StepRow(number: 2, done: model.hasSikarugir,
                        title: "Sikarugir",
                        detail: "Free, open-source Wine wrapper built from CodeWeavers' CrossOver sources. Runs: brew tap / trust / install sikarugir-app/sikarugir.",
                        enabled: model.hasHomebrew) {
                    Button { model.installSikarugir() } label: { Label("Install Sikarugir", systemImage: "arrow.down.circle") }
                        .disabled(model.isBusy || !model.hasHomebrew)
                }

                StepRow(number: 3, done: model.hasEngine,
                        title: "Engine wrapper",
                        detail: "In Sikarugir Creator: click + and install the newest WS12WineSikarugir engine → Update Wrapper → Create New Blank Wrapper (any name). Vapor finds it automatically.",
                        enabled: model.hasSikarugir) {
                    Button { model.openSikarugirCreator() } label: { Label("Open Sikarugir Creator", systemImage: "arrow.up.forward.app") }
                        .disabled(!model.hasSikarugir)
                    Button("Choose engine manually…") { model.chooseWine() }
                }

                StepRow(number: 4, done: model.steamInstalled,
                        title: "Windows Steam",
                        detail: "Downloads Valve's official SteamSetup.exe and installs it silently inside your wrapper. Takes a minute or two.",
                        enabled: model.hasEngine) {
                    if model.isBusy {
                        ProgressView().controlSize(.small)
                    } else {
                        Button { model.setUpSteam() } label: { Label("Set Up Steam", systemImage: "shippingbox") }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.cyan.opacity(0.85))
                            .disabled(!model.hasEngine)
                    }
                }

                if model.setupComplete {
                    Button { model.showChecklist = false } label: {
                        Label("All set — go to my library", systemImage: "arrow.right.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.cyan.opacity(0.85))
                    .controlSize(.large)
                }

                Text("Prefer doing it yourself? The README's Manual setup covers the same steps. Epic Games is optional and is set up from your library afterwards.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(28)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct StepRow<Actions: View>: View {
    let number: Int
    let done: Bool
    let title: String
    let detail: String
    var enabled: Bool = true
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(done ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Color.white.opacity(0.08)))
                    .frame(width: 32, height: 32)
                if done {
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .bold))
                } else {
                    Text("\(number)").font(.system(size: 14, weight: .bold, design: .rounded))
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title).font(.system(.headline, design: .rounded))
                    if done {
                        Text("Done").font(.caption.weight(.semibold)).foregroundStyle(.green)
                    }
                }
                Text(detail).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !done {
                    HStack(spacing: 10) { actions }
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(done ? 0.12 : 0.07)))
        .opacity(enabled || done ? 1 : 0.5)
    }
}
