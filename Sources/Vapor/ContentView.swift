import SwiftUI
import AppKit

// MARK: - Theme

enum Theme {
    static let cyan = Color(red: 0.37, green: 0.89, blue: 1.0)
    static let violet = Color(red: 0.66, green: 0.42, blue: 1.0)
    static let ink = LinearGradient(colors: [cyan, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let card = Color.white.opacity(0.055)
    static let version = "0.3"
}

struct ContentView: View {
    @EnvironmentObject var model: VaporModel
    @State private var showLog = false

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar()
            Divider().opacity(0.25)
            Group {
                if !model.setupComplete || model.showChecklist {
                    SetupChecklistView()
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

enum GameStore {
    case steam, epic
    var label: String { self == .steam ? "STEAM" : "EPIC" }
}

struct LibraryView: View {
    @EnvironmentObject var model: VaporModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                SteamSection()
                EpicSection()
            }
            .padding(22)
        }
    }
}

struct SectionHeader<Trailing: View>: View {
    let title: String
    let count: Int?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 20, weight: .bold, design: .rounded))
            if let count {
                Text("\(count) game\(count == 1 ? "" : "s")").font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            trailing
        }
    }
}

private let libraryColumns = [GridItem(.adaptive(minimum: 250), spacing: 18)]

struct SteamSection: View {
    @EnvironmentObject var model: VaporModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Steam", count: model.games.count) { EmptyView() }
            if model.games.isEmpty {
                InlineNote(symbol: "gamecontroller.fill",
                           text: "Nothing's steaming yet. Launch Steam, install a Windows game, and it'll appear here.")
            } else {
                LazyVGrid(columns: libraryColumns, spacing: 18) {
                    ForEach(model.games) { game in
                        LibraryCard(title: game.name, seed: game.id, localArt: game.localHeader,
                                    remoteArt: game.headerURL, store: .steam) { model.launchGame(game) }
                    }
                }
            }
        }
    }
}

struct EpicSection: View {
    @EnvironmentObject var model: VaporModel
    @State private var filter = ""

    private var installed: [EpicGame] { model.epicGames.filter(\.isInstalled) }
    private var available: [EpicGame] {
        model.epicGames.filter { !$0.isInstalled && (filter.isEmpty || $0.title.localizedCaseInsensitiveContains(filter)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Epic Games", count: model.epicSignedIn ? installed.count : nil) {
                if model.epicSignedIn {
                    Button { model.syncEpic() } label: { Label("Sync", systemImage: "arrow.triangle.2.circlepath") }
                        .disabled(model.isBusy)
                }
            }
            if !model.hasLegendary {
                EpicSetupCard()
            } else if !model.epicSignedIn {
                EpicSignInCard()
            } else {
                if installed.isEmpty {
                    InlineNote(symbol: "arrow.down.circle",
                               text: "No Epic games installed yet. Pick one below and Vapor downloads the Windows version.")
                } else {
                    LazyVGrid(columns: libraryColumns, spacing: 18) {
                        ForEach(installed) { game in
                            LibraryCard(title: game.title, seed: game.id, localArt: nil,
                                        remoteArt: game.art, store: .epic) { model.launchEpic(game) }
                        }
                    }
                }
                if !model.epicGames.isEmpty {
                    HStack {
                        Text("Not installed").font(.system(.headline, design: .rounded))
                        Text("\(available.count)").foregroundStyle(.secondary)
                        Spacer()
                        TextField("Search", text: $filter)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 220)
                    }
                    .padding(.top, 6)
                    LazyVStack(spacing: 8) {
                        ForEach(available) { EpicRow(game: $0) }
                    }
                }
            }
        }
    }
}

/// One owned-but-not-installed Epic game, with an Install button and live progress.
struct EpicRow: View {
    @EnvironmentObject var model: VaporModel
    let game: EpicGame

    var body: some View {
        HStack(spacing: 12) {
            CoverArt(title: game.title, seed: game.id, localArt: nil, remoteArt: game.art)
                .frame(width: 96, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            Text(game.title).font(.system(.body, design: .rounded)).lineLimit(1)
            Spacer()
            if model.epicInstalling == game.id {
                ProgressView().controlSize(.small)
                Text(model.epicProgress).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            } else {
                Button { model.installEpic(game) } label: { Label("Install", systemImage: "arrow.down.circle") }
                    .disabled(model.epicInstalling != nil)
            }
        }
        .padding(8)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 10))
    }
}

struct EpicSetupCard: View {
    @EnvironmentObject var model: VaporModel

    var body: some View {
        EpicCard(symbol: "square.stack.3d.down.right.fill",
                 title: "Bring in your Epic games",
                 message: "Vapor uses Legendary, a free open-source Epic client that runs natively on your Mac, to sign in, download and launch your games. No Epic launcher needed. Installs with Homebrew (pipx install legendary-gl).") {
            if model.isBusy {
                ProgressView().controlSize(.small)
            } else {
                Button { model.installLegendary() } label: { Label("Install Legendary", systemImage: "arrow.down.circle") }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.violet.opacity(0.85))
                    .disabled(!model.hasHomebrew)
            }
        }
    }
}

struct EpicSignInCard: View {
    @EnvironmentObject var model: VaporModel
    @State private var code = ""

    var body: some View {
        EpicCard(symbol: "person.badge.key.fill",
                 title: "Sign in to Epic",
                 message: "1. Open Epic's sign-in page and log in. 2. The page then shows a bit of text with an \"authorizationCode\". Copy the code (or the whole text) and paste it here. Vapor never sees your password.") {
            Button { model.openEpicLogin() } label: { Label("Open sign-in page", systemImage: "arrow.up.forward.square") }
            SecureField("Paste code", text: $code)
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)
                .onSubmit(submit)
            Button("Sign in", action: submit)
                .buttonStyle(.borderedProminent)
                .tint(Theme.violet.opacity(0.85))
                .disabled(code.isEmpty || model.isBusy)
        }
    }

    private func submit() {
        model.signInEpic(pasted: code)
        code = ""
    }
}

/// Compact card used for Epic setup steps inside the library.
struct EpicCard<Actions: View>: View {
    let symbol: String
    let title: String
    let message: String
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.system(.title3, design: .rounded).weight(.bold))
                Text(message).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) { actions }.padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.white.opacity(0.07)))
    }
}

struct InlineNote: View {
    let symbol: String
    let text: String

    var body: some View {
        Label(text, systemImage: symbol)
            .foregroundStyle(.secondary)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
    }
}

/// Local art first, then remote art, then generated art.
struct CoverArt: View {
    let title: String
    let seed: String
    let localArt: URL?
    let remoteArt: URL?

    var body: some View {
        if let url = localArt, let nsImage = NSImage(contentsOf: url) {
            Image(nsImage: nsImage).resizable().aspectRatio(contentMode: .fill)
        } else {
            AsyncImage(url: remoteArt) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    GeneratedArt(seed: seed, name: title)
                }
            }
        }
    }
}

struct LibraryCard: View {
    let title: String
    let seed: String
    let localArt: URL?
    let remoteArt: URL?
    let store: GameStore
    let play: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CoverArt(title: title, seed: seed, localArt: localArt, remoteArt: remoteArt)
                .frame(minWidth: 0, maxWidth: .infinity)
                .aspectRatio(460.0 / 215.0, contentMode: .fit)
                .clipped()
                .overlay(alignment: .topLeading) {
                    Text(store.label)
                        .font(.system(size: 9, weight: .heavy, design: .rounded)).kerning(1.4)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(.black.opacity(0.5), in: Capsule())
                        .overlay(Capsule().strokeBorder(store == .epic ? Theme.violet.opacity(0.7) : Theme.cyan.opacity(0.7)))
                        .padding(9)
                }
            HStack {
                Text(title).font(.system(.headline, design: .rounded)).lineLimit(1)
                Spacer()
                Button(action: play) {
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

/// Stand-in cover art for games with no image (e.g. playtests).
struct GeneratedArt: View {
    let seed: String
    let name: String

    private var hue: Double {
        let s = seed.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return Double(s % 360) / 360
    }

    private var initials: String {
        name.split(separator: " ")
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
                .minimumScaleFactor(0.3)
                .foregroundStyle(.white.opacity(0.85))
                .shadow(radius: 8)
            if name.localizedCaseInsensitiveContains("playtest") {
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
