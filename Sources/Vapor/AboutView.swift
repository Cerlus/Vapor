import SwiftUI
import AppKit

/// Vapor's own About window (replaces the default macOS About panel).
struct AboutView: View {
    private struct Credit: Identifiable {
        let id = UUID()
        let name: String
        let role: String
        let url: String
    }

    private let credits: [Credit] = [
        .init(name: "Wine", role: "Runs Windows programs on macOS (LGPL)", url: "https://www.winehq.org"),
        .init(name: "CodeWeavers", role: "Open-source CrossOver Wine sources", url: "https://www.codeweavers.com/crossover/source"),
        .init(name: "Sikarugir", role: "Wine wrapper and engine Vapor drives", url: "https://github.com/Sikarugir-App/Sikarugir"),
        .init(name: "Gcenx", role: "macOS Wine builds and packaging", url: "https://github.com/Gcenx"),
        .init(name: "DXMT", role: "DirectX 11 → Metal translation", url: "https://github.com/3Shain/dxmt"),
        .init(name: "DXVK + MoltenVK", role: "DirectX → Vulkan → Metal translation", url: "https://github.com/doitsujin/dxvk"),
        .init(name: "Apple Game Porting Toolkit", role: "D3DMetal graphics translation", url: "https://developer.apple.com/games/game-porting-toolkit/"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 96, height: 96)
                    .shadow(color: Theme.cyan.opacity(0.4), radius: 14)
                Text("Vapor")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Text("Version \(Theme.version)")
                    .font(.caption).foregroundStyle(.secondary)
                Text("Made by **ArchiusDev**")
                    .font(.callout)
                Text("Play your Windows Steam games on an Apple Silicon Mac.")
                    .font(.callout).foregroundStyle(.secondary)
                Link(destination: URL(string: "https://github.com/Cerlus/Vapor")!) {
                    Label("View on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                        .font(.callout.weight(.semibold))
                }
                .padding(.top, 2)
            }
            .padding(.top, 26)
            .padding(.bottom, 18)

            GroupBox {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Free to use, share and modify (MIT License).", systemImage: "heart.fill")
                    Label("Vapor is a launcher. The real magic is open-source work by these projects:", systemImage: "sparkles")
                }
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 22)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(credits) { credit in
                        HStack(alignment: .firstTextBaseline) {
                            if let url = URL(string: credit.url) {
                                Link(credit.name, destination: url).font(.callout.weight(.semibold))
                            }
                            Text("— \(credit.role)").font(.callout).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 26)
                .padding(.vertical, 12)
            }
            .frame(maxHeight: 200)

            Divider().opacity(0.3)
            VStack(spacing: 4) {
                Text("Not affiliated with Valve, CodeWeavers, Apple or the Sikarugir project.")
                Text("Steam is a trademark of Valve Corporation. No Steam or game files are included.")
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .padding(14)
        }
        .frame(width: 460)
        .background(VaporBackground())
        .preferredColorScheme(.dark)
    }
}
