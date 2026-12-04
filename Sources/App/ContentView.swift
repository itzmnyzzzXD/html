import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WidgetKit

enum AppSection: String, CaseIterable, Identifiable {
    case dashboard, widgets, ipaLibrary, githubBuilds, customize
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .widgets: return "Widgets"
        case .ipaLibrary: return "IPA Library"
        case .githubBuilds: return "GitHub Builds"
        case .customize: return "Customize"
        }
    }
    var symbol: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .widgets: return "rectangle.3.group"
        case .ipaLibrary: return "shippingbox"
        case .githubBuilds: return "chevron.left.forwardslash.chevron.right"
        case .customize: return "slider.horizontal.3"
        }
    }
}

struct BlueprintRootView: View {
    @State private var selection: AppSection? = .dashboard
    @AppStorage("theme", store: SuiteStore.defaults) private var themeRaw = SuiteTheme.sky.rawValue
    private var theme: SuiteTheme { SuiteTheme(rawValue: themeRaw) ?? .sky }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Workspace") {
                    ForEach(AppSection.allCases) { section in
                        Label(section.title, systemImage: section.symbol).tag(Optional(section))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(.ultraThinMaterial)
            .navigationTitle("Blueprint Suite")
            .navigationSplitViewColumnWidth(min: 210, ideal: 245, max: 300)
        } detail: {
            Group {
                switch selection ?? .dashboard {
                case .dashboard: DashboardView()
                case .widgets: WidgetCatalogView()
                case .ipaLibrary: IPALibraryView()
                case .githubBuilds: GitHubBuildsView()
                case .customize: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.gradient.ignoresSafeArea())
        }
        .tint(theme.accent)
    }
}

struct SuitePanel<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(1.1)
                .foregroundStyle(SuiteStore.theme.secondaryText)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: SuiteStore.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: SuiteStore.cornerRadius, style: .continuous)
                .stroke(Color.white.opacity(0.16), lineWidth: 1)
        }
    }
}

struct PageContainer<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content
    init(_ title: String, subtitle: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text(subtitle).font(.system(size: 14)).foregroundStyle(.white.opacity(0.72))
                }
                content
            }
            .padding(24)
            .frame(maxWidth: 1050, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollIndicators(.visible)
    }
}

struct DashboardView: View {
    @State private var batteryText = "Checking"
    @State private var batteryState = "Device"
    @State private var latencyText = "Checking"
    @State private var githubText = "Not loaded"
    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        PageContainer("Developer Blueprint", subtitle: "Your iPad workspace, widgets, IPA files, and GitHub build activity.") {
            LazyVGrid(columns: columns, spacing: 14) {
                SuitePanel("System telemetry") {
                    HStack(alignment: .firstTextBaseline) {
                        Text(batteryText).font(.system(size: 34, weight: .bold, design: .rounded))
                        Spacer()
                        Image(systemName: "battery.100percent").font(.title2).foregroundStyle(.green)
                    }
                    Text(batteryState).font(.system(size: 13, design: .monospaced)).foregroundStyle(.white.opacity(0.72))
                    Divider().overlay(.white.opacity(0.2))
                    HStack {
                        Label("HTTPS latency", systemImage: "network")
                        Spacer()
                        Text(latencyText).font(.system(.body, design: .monospaced).weight(.semibold))
                    }.font(.system(size: 13))
                    Text("Brightness and system volume are not exposed to third-party home-screen widgets.")
                        .font(.system(size: 11)).foregroundStyle(.white.opacity(0.62))
                }
                SuitePanel("GitHub activity") {
                    HStack {
                        Text("@\(SuiteStore.githubUsername)").font(.system(size: 18, weight: .bold, design: .rounded))
                        Spacer()
                        Image(systemName: "arrow.triangle.branch").font(.title2)
                    }
                    Text(githubText).font(.system(size: 12, design: .monospaced)).foregroundStyle(.white.opacity(0.75))
                    Text("Public account events; private activity is not included.")
                        .font(.system(size: 11)).foregroundStyle(.white.opacity(0.62))
                }
                SuitePanel("Widget suite") {
                    Label("System Telemetry · Medium", systemImage: "gauge.with.dots.needle.50percent")
                    Label("GitHub Pulse · Medium", systemImage: "chart.bar.xaxis")
                    Label("Dev Scratchpad · Large", systemImage: "terminal")
                    Text("Add them from the iPad Home Screen widget gallery.")
                        .font(.system(size: 11)).foregroundStyle(.white.opacity(0.65))
                }
                SuitePanel("Build target") {
                    Text("\(SuiteStore.githubOwner)/\(SuiteStore.githubRepo)")
                        .font(.system(size: 15, weight: .bold, design: .monospaced)).lineLimit(1)
                    Text("The repository's Actions workflow builds an unsigned IPA and uploads it as an artifact.")
                        .font(.system(size: 12)).foregroundStyle(.white.opacity(0.72))
                }
            }
        }
        .task { await refreshDevice() }
    }

    private func refreshDevice() async {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        batteryText = level >= 0 ? "\(Int((level * 100).rounded()))%" : "N/A"
        switch UIDevice.current.batteryState {
        case .charging: batteryState = "Charging"
        case .full: batteryState = "Fully charged"
        case .unplugged: batteryState = "On battery"
        default: batteryState = "Battery state unavailable"
        }

        if let url = URL(string: "https://www.cloudflare.com/cdn-cgi/trace") {
            let start = Date()
            do {
                let (_, response) = try await URLSession.shared.data(from: url)
                if let http = response as? HTTPURLResponse, (200..<400).contains(http.statusCode) {
                    latencyText = "\(Int(Date().timeIntervalSince(start) * 1000)) ms"
                } else {
                    latencyText = "Offline"
                }
            } catch {
                latencyText = "Offline"
            }
        }

        if let activity = await GitHubService.activity(username: SuiteStore.githubUsername) {
            githubText = "\(activity.totalEvents) recent public events · \(activity.pullRequestEvents) PR · \(activity.issueEvents) issue"
        } else {
            githubText = "Could not load public events"
        }
    }
}

struct WidgetCatalogView: View {
    private let widgets: [(String, String, String, String)] = [
        ("System Telemetry", "gauge.with.dots.needle.50percent", "Medium · 4×2", "Battery state, system version, and HTTPS round-trip latency."),
        ("GitHub Pulse", "chart.bar.xaxis", "Medium · 4×2", "Recent public GitHub events and an 84-day activity matrix."),
        ("Dev Scratchpad", "terminal", "Large · 4×4", "Local checklist, Unix epoch, UTC clock, and URL launchers.")
    ]
    var body: some View {
        PageContainer("Widgets", subtitle: "Three native WidgetKit extensions based on the supplied Scriptable designs.") {
            ForEach(widgets, id: \.0) { widget in
                SuitePanel(widget.0) {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: widget.1)
                            .font(.system(size: 25, weight: .semibold))
                            .frame(width: 48, height: 48)
                            .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(widget.2).font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(SuiteStore.theme.accent)
                            Text(widget.3).font(.system(size: 14)).foregroundStyle(.white.opacity(0.82))
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            SuitePanel("Add to Home Screen") {
                Text("Touch and hold an empty area of the iPad Home Screen, tap Edit, choose Add Widget, then search for Blueprint Suite. Choose the widget size and add it.")
                    .font(.system(size: 14)).foregroundStyle(.white.opacity(0.82))
                Button { WidgetCenter.shared.reloadAllTimelines() } label: {
                    Label("Refresh widget timelines", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
            }
            SuitePanel("Refresh behavior") {
                Text("WidgetKit controls refresh scheduling. The widgets request periodic updates, but iPadOS may delay them to manage battery and system resources.")
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.68))
            }
        }
    }
}

private struct IPARecord: Identifiable {
    let id: String
    let url: URL
    let byteCount: Int64
    var filename: String { url.lastPathComponent }
}

private enum IPAStorage {
    static func directory() throws -> URL {
        let documents = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let directory = documents.appendingPathComponent("IPAs", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func records() -> [IPARecord] {
        guard let directory = try? directory(),
              let urls = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey]) else { return [] }
        return urls.filter { $0.pathExtension.lowercased() == "ipa" }.map { url in
            let values = try? url.resourceValues(forKeys: [.fileSizeKey])
            return IPARecord(id: url.path, url: url, byteCount: Int64(values?.fileSize ?? 0))
        }.sorted { $0.filename.localizedCaseInsensitiveCompare($1.filename) == .orderedAscending }
    }
}

struct IPALibraryView: View {
    @State private var files: [IPARecord] = []
    @State private var showingImporter = false
    @State private var message: String?

    var body: some View {
        PageContainer("IPA Library", subtitle: "Keep your exported IPA packages organized on this iPad.") {
            SuitePanel("Import packages") {
                Text("Import IPA files from Files. Blueprint Suite copies them into its private document storage and can export them again through the share sheet.")
                    .font(.system(size: 13)).foregroundStyle(.white.opacity(0.75))
                Button { showingImporter = true } label: {
                    Label("Import IPA files", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                if let message {
                    Text(message).font(.system(size: 12)).foregroundStyle(.white.opacity(0.7))
                }
            }

            SuitePanel("Stored files · \(files.count)") {
                if files.isEmpty {
                    ContentUnavailableView("No IPA files", systemImage: "shippingbox", description: Text("Import an IPA to add it to your library."))
                        .foregroundStyle(.white)
                } else {
                    ForEach(files) { file in
                        HStack(spacing: 12) {
                            Image(systemName: "app.fill").font(.title2).frame(width: 42, height: 42)
                                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(file.filename).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                Text(ByteCountFormatter.string(fromByteCount: file.byteCount, countStyle: .file))
                                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(.white.opacity(0.65))
                            }
                            Spacer(minLength: 4)
                            ShareLink(item: file.url) {
                                Image(systemName: "square.and.arrow.up").font(.title3)
                            }
                            .accessibilityLabel("Export \(file.filename)")
                            Button(role: .destructive) {
                                try? FileManager.default.removeItem(at: file.url)
                                refresh()
                            } label: {
                                Image(systemName: "trash").font(.title3)
                            }
                            .accessibilityLabel("Delete \(file.filename)")
                        }
                        .padding(.vertical, 4)
                    }
                }
            }

            SuitePanel("Installation limitation") {
                Text("iPadOS does not allow an ordinary third-party app to install arbitrary IPA files. This library stores and exports packages; use an authorized signing/installation workflow separately.")
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.70))
            }
        }
        .onAppear(perform: refresh)
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in
            importFiles(result)
        }
    }

    private func refresh() { files = IPAStorage.records() }

    private func importFiles(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            message = error.localizedDescription
        case .success(let urls):
            var imported = 0
            do {
                let destination = try IPAStorage.directory()
                for source in urls where source.pathExtension.lowercased() == "ipa" {
                    let accessed = source.startAccessingSecurityScopedResource()
                    defer { if accessed { source.stopAccessingSecurityScopedResource() } }
                    var target = destination.appendingPathComponent(source.lastPathComponent)
                    if FileManager.default.fileExists(atPath: target.path) {
                        let name = source.deletingPathExtension().lastPathComponent
                        target = destination.appendingPathComponent("\(name)-\(Int(Date().timeIntervalSince1970)).ipa")
                    }
                    try FileManager.default.copyItem(at: source, to: target)
                    imported += 1
                }
                message = imported == 0 ? "No .ipa files were selected." : "Imported \(imported) IPA file(s)."
                refresh()
            } catch {
                message = "Import failed: \(error.localizedDescription)"
            }
        }
    }
}

struct GitHubBuildsView: View {
    @AppStorage("githubOwner", store: SuiteStore.defaults) private var owner = "itzmnyzzzXD"
    @AppStorage("githubRepo", store: SuiteStore.defaults) private var repo = "html"
    @State private var runs: [GitHubRun] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        PageContainer("GitHub Builds", subtitle: "Recent GitHub Actions runs for the configured repository.") {
            SuitePanel("Repository") {
                HStack {
                    Text(owner).font(.system(size: 14, weight: .semibold, design: .monospaced))
                    Text("/").foregroundStyle(.white.opacity(0.5))
                    Text(repo).font(.system(size: 14, weight: .semibold, design: .monospaced))
                    Spacer()
                    Button { Task { await loadRuns() } } label: {
                        if isLoading { ProgressView().tint(.white) }
                        else { Label("Refresh", systemImage: "arrow.clockwise") }
                    }
                    .disabled(isLoading)
                }
                Text("Change the owner and repository in Customize. Public repositories can be read without a token; private repositories may require authenticated access.")
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.65))
            }

            if let errorMessage {
                SuitePanel("Could not load builds") {
                    Text(errorMessage).font(.system(size: 13)).foregroundStyle(.white.opacity(0.8))
                    Button("Try again") { Task { await loadRuns() } }
                }
            }

            SuitePanel("Workflow runs · \(runs.count)") {
                if runs.isEmpty && !isLoading && errorMessage == nil {
                    Text("No runs loaded yet. Tap Refresh to query GitHub Actions.")
                        .font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
                }
                ForEach(runs) { run in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(run.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                            Spacer()
                            Text(run.resultLabel.uppercased())
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 8).padding(.vertical, 5)
                                .background(statusColor(run).opacity(0.18), in: Capsule())
                                .foregroundStyle(statusColor(run))
                        }
                        HStack(spacing: 8) {
                            Text(run.headBranch).lineLimit(1)
                            Text("·").foregroundStyle(.white.opacity(0.4))
                            Text(run.shortSHA).font(.system(.caption, design: .monospaced))
                            Spacer()
                            if let url = URL(string: run.htmlURL) {
                                Link("Open run", destination: url).font(.system(size: 11, weight: .semibold))
                            }
                        }
                        .font(.system(size: 11)).foregroundStyle(.white.opacity(0.72))
                    }
                    .padding(.vertical, 7)
                    if run.id != runs.last?.id { Divider().overlay(.white.opacity(0.15)) }
                }
            }

            SuitePanel("Artifacts") {
                Text("The build workflow uploads the unsigned IPA as a GitHub Actions artifact. Open the run on GitHub to download the artifact ZIP. Artifact downloads may require a signed-in GitHub session.")
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.7))
            }
        }
        .task { await loadRuns() }
    }

    private func loadRuns() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do { runs = try await GitHubService.workflowRuns(owner: owner, repo: repo) }
        catch { errorMessage = error.localizedDescription }
    }

    private func statusColor(_ run: GitHubRun) -> Color {
        if run.status != "completed" { return .orange }
        switch run.conclusion {
        case "success": return .green
        case "failure": return .red
        case "cancelled": return .gray
        default: return .yellow
        }
    }
}

struct SettingsView: View {
    @AppStorage("theme", store: SuiteStore.defaults) private var themeRaw = SuiteTheme.sky.rawValue
    @AppStorage("githubUsername", store: SuiteStore.defaults) private var username = "itzmnyzzzXD"
    @AppStorage("githubOwner", store: SuiteStore.defaults) private var owner = "itzmnyzzzXD"
    @AppStorage("githubRepo", store: SuiteStore.defaults) private var repo = "html"
    @AppStorage("showGrid", store: SuiteStore.defaults) private var showGrid = true
    @AppStorage("cornerRadius", store: SuiteStore.defaults) private var cornerRadius = 20.0
    @AppStorage("glassOpacity", store: SuiteStore.defaults) private var glassOpacity = 0.14

    var body: some View {
        PageContainer("Customize", subtitle: "Appearance, widget behavior, and GitHub data sources.") {
            SuitePanel("Appearance") {
                Picker("Theme", selection: $themeRaw) {
                    ForEach(SuiteTheme.allCases) { theme in
                        Text(theme.title).tag(theme.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                Toggle("Blueprint grid overlay", isOn: $showGrid)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Glass opacity")
                        Spacer()
                        Text("\(Int(glassOpacity * 100))%").font(.system(.caption, design: .monospaced))
                    }
                    Slider(value: $glassOpacity, in: 0.05...0.30, step: 0.01)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Corner radius")
                        Spacer()
                        Text("\(Int(cornerRadius)) pt").font(.system(.caption, design: .monospaced))
                    }
                    Slider(value: $cornerRadius, in: 12...30, step: 1)
                }
            }

            SuitePanel("GitHub sources") {
                TextField("GitHub username for Pulse", text: $username)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Divider().overlay(.white.opacity(0.15))
                TextField("Repository owner", text: $owner)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Repository name", text: $repo)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
            }

            SuitePanel("Apply settings") {
                Button { WidgetCenter.shared.reloadAllTimelines() } label: {
                    Label("Apply and refresh widgets", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                Text("The widget extension keeps its own local data and does not use App Groups. WidgetKit controls the actual refresh schedule.")
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.65))
            }

            SuitePanel("Data and privacy") {
                Text("GitHub requests use the public REST API and the username/repository configured above. IPA files remain in this app's Documents/IPAs folder. The app does not upload imported files.")
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.7))
            }
        }
    }
}
