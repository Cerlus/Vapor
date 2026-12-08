import SwiftUI
import AppKit

// MARK: - Theme

enum Theme {
    static let cyan = Color(red: 0.37, green: 0.89, blue: 1.0)
    static let violet = Color(red: 0.66, green: 0.42, blue: 1.0)
    static let ink = LinearGradient(colors: [cyan, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let card = Color.white.opacity(0.055)
    static let version = "0.1"
}

struct ContentView: View {
    @EnvironmentObject var model: VaporModel
    @State private var showLog = false

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar()
            Divider().opacity(0.25)
            Group {
                if !model.wineFound {
                    NeedsWineView()
                } else if !model.steamInstalled {
                    SetupView()
                } else {
                    LibraryView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            LogPanel(expanded: $showLog)
        }
        .background(VaporBackground())
        .preferredColorScheme(.dark)
        .onAppear { model.refresh() }
    }
}

/// Deep navy with two slow-drifting clouds of colour — the "vapor".
struct VaporBackground: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                LinearGradient(colors: [Color(red: 0.07, green: 0.09, blue: 0.17),
                                        Color(red: 0.04, green: 0.05, blue: 0.10)],
                               startPoint: .top, endPoint: .bottom)
                Circle()
                    .fill(Theme.cyan.opacity(0.22))
                    .frame(width: 520, height: 520)
                    .blur(radius: 140)
                    .offset(x: -260 + sin(t / 9) * 140, y: 180 + cos(t / 11) * 90)
                Circle()
                    .fill(Theme.violet.opacity(0.22))
                    .frame(width: 600, height: 600)
                    .blur(radius: 160)
                    .offset(x: 300 + cos(t / 10) * 150, y: -120 + sin(t / 13) * 110)
            }
            .ignoresSafeArea()
        }
    }
}

// MARK: - Header

struct HeaderBar: View {
    @EnvironmentObject var model: VaporModel

    var body: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 46, height: 46)
                .shadow(color: Theme.cyan.opacity(0.35), radius: 10)
            VStack(alignment: .leading, spacing: 1) {
                Text("Vapor")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Text("BY ARCHIUSDEV")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .kerning(2.2)
                    .foregroundStyle(.secondary)
            }
            StatusPill(status: model.status)
                .padding(.leading, 6)
            Text(WineRuntime.isCrossOverEngine(model.winePath) ? "CX engine" : "WineHQ engine")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Spacer()
            if model.wineFound && model.steamInstalled {
                if model.status == .steamRunning {
                    Button { model.stopSteam() } label: { Label("Stop Steam", systemImage: "stop.fill") }
                        .controlSize(.large)
                } else {
                    Button { model.launchSteam() } label: {
                        Label("Launch Steam", systemImage: "play.fill").padding(.horizontal, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.cyan.opacity(0.85))
                    .controlSize(.large)
                    .disabled(model.isBusy)
                }
            }
            Button { model.refresh() } label: { Image(systemName: "arrow.clockwise") }
                .controlSize(.large)
                .help("Refresh library")
            SettingsLink { Image(systemName: "gearshape") }
                .controlSize(.large)
                .help("Settings (⌘,)")
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .background(.ultraThinMaterial.opacity(0.35))
    }
}

struct StatusPill: View {
    let status: VaporModel.Status
    @State private var pulse = false

    private var info: (String, Color) {
        switch status {
        case .idle: return ("Ready to steam", .gray)
        case .working(let s): return (s, .orange)
        case .steamRunning: return ("Steam is running", .green)
        case .error(let e): return (e, .red)
        }
    }

    private var isLive: Bool {
        if case .idle = status { return false }
        if case .error = status { return false }
        return true
    }

    var body: some View {
        HStack(spacing: 7) {
            ZStack {
                Circle().fill(info.1.opacity(0.35))
                    .frame(width: 14, height: 14)
                    .scaleEffect(isLive && pulse ? 1.0 : 0.4)
                    .opacity(isLive && pulse ? 0 : 1)
                Circle().fill(info.1).frame(width: 8, height: 8)
            }
            Text(info.0).font(.caption.weight(.medium)).lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(info.1.opacity(0.14), in: Capsule())
        .onAppear {
            withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) { pulse = true }
        }
    }
}

// MARK: - States

struct NeedsWineView: View {
    @EnvironmentObject var model: VaporModel

    var body: some View {
        EmptyStateCard(symbol: "wineglass",
                       title: "No Wine engine yet",
                       message: "Vapor needs a Wine engine to run Windows Steam. Run install-wine.sh, create a Sikarugir wrapper, or point Vapor at one you have.") {
            HStack {
                Button("Choose engine…") { model.chooseWine() }
                Button("Check again") { model.refresh() }
            }
        }
    }
}

struct SetupView: View {
    @EnvironmentObject var model: VaporModel

    var body: some View {
        EmptyStateCard(symbol: "shippingbox.fill",
                       title: "Let's get Steam brewing",
                       message: "Vapor will download Valve's official installer and set up Windows Steam in its own private bottle. First run takes a few minutes.") {
            if model.isBusy {
                ProgressView().controlSize(.large)
            } else {
                Button { model.setUpSteam() } label: {
                    Label("Set Up Steam", systemImage: "arrow.down.circle.fill").padding(.horizontal, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.cyan.opacity(0.85))
                .controlSize(.large)
            }
        }
    }
}

struct EmptyStateCard<Actions: View>: View {
    let symbol: String
    let title: String
    let message: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text(title).font(.system(size: 22, weight: .bold, design: .rounded))
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 440)
            actions.padding(.top, 6)
        }
        .padding(36)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color.white.opacity(0.07)))
    }
}

// MARK: - Library

struct LibraryView: View {
    @EnvironmentObject var model: VaporModel
    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 18)]

    var body: some View {
        if model.games.isEmpty {
            EmptyStateCard(symbol: "gamecontroller.fill",
                           title: "Nothing's steaming yet",
                           message: "Launch Steam, install a Windows game, and it'll appear here with a one-click Play button.") {
                EmptyView()
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Your Windows library")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                        Text("\(model.games.count) game\(model.games.count == 1 ? "" : "s")")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(model.games) { GameCard(game: $0) }
                    }
                }
                .padding(22)
            }
        }
    }
}

struct GameCard: View {
    @EnvironmentObject var model: VaporModel
    let game: SteamGame
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let url = game.localHeader, let nsImage = NSImage(contentsOf: url) {
                    Image(nsImage: nsImage).resizable().aspectRatio(contentMode: .fill)
                } else {
                    AsyncImage(url: game.headerURL) { phase in
                        if let image = phase.image {
                            image.resizable().aspectRatio(contentMode: .fill)
                        } else {
                            GeneratedArt(game: game)
                        }
                    }
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity)
            .aspectRatio(460.0 / 215.0, contentMode: .fit)
            .clipped()
            HStack {
                Text(game.name).font(.system(.headline, design: .rounded)).lineLimit(1)
                Spacer()
                Button { model.launchGame(game) } label: {
                    Label(hovering ? "Play" : "", systemImage: "play.fill")
                        .labelStyle(.titleAndIcon)
                        .padding(.horizontal, hovering ? 4 : 0)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.cyan.opacity(0.85))
            }
            .padding(12)
        }
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14)
            .strokeBorder(hovering ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Color.white.opacity(0.07)),
                          lineWidth: hovering ? 1.5 : 1))
        .shadow(color: Theme.cyan.opacity(hovering ? 0.30 : 0), radius: 18, y: 6)
        .scaleEffect(hovering ? 1.025 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: hovering)
        .onHover { hovering = $0 }
    }
}

/// Stand-in cover art for games Steam has no header image for (e.g. playtests).
struct GeneratedArt: View {
    let game: SteamGame

    private var hue: Double {
        let seed = game.id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return Double(seed % 360) / 360
    }

    private var initials: String {
        game.name.split(separator: " ")
            .filter { $0.first?.isLetter == true && !["the", "of", "a"].contains($0.lowercased()) }
            .prefix(2).compactMap(\.first).map(String.init).joined()
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hue: hue, saturation: 0.55, brightness: 0.42),
                                    Color(hue: (hue + 0.12).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 0.22)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(initials)
                .font(.system(size: 64, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
                .shadow(radius: 8)
            if game.name.localizedCaseInsensitiveContains("playtest") {
                Text("PLAYTEST")
                    .font(.system(size: 9, weight: .bold)).kerning(1.5)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(.black.opacity(0.35), in: Capsule())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(10)
            }
        }
    }
}

// MARK: - Log + footer

struct LogPanel: View {
    @EnvironmentObject var model: VaporModel
    @Binding var expanded: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { withAnimation { expanded.toggle() } } label: {
                    Label("Log", systemImage: expanded ? "chevron.down" : "chevron.up")
                }
                .buttonStyle(.plain)
                Spacer()
                Text("Vapor \(Theme.version) · made by ArchiusDev")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(model.log, forType: .string)
                }
                .buttonStyle(.plain).font(.caption)
                Button("Clear") { model.log = "" }
                    .buttonStyle(.plain).font(.caption)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 9)
            if expanded {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            Text(model.log.isEmpty ? "No output yet." : model.log)
                                .font(.system(size: 11, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                                .padding(.horizontal, 22)
                            Color.clear.frame(height: 1).id("end")
                        }
                    }
                    .frame(height: 180)
                    .onChange(of: model.log) { _, _ in proxy.scrollTo("end", anchor: .bottom) }
                }
            }
        }
        .background(Color.black.opacity(0.3))
    }
}
