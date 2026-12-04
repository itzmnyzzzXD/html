import AppIntents
import Foundation
import SwiftUI
import UIKit
import WidgetKit

// MARK: - Blueprint 26 visual system

enum BlueprintPalette {
    case wwdcBlue
    case midnightCAD

    var backgroundGradient: LinearGradient {
        switch self {
        case .wwdcBlue:
            return LinearGradient(
                colors: [
                    Color(red: 0.04, green: 0.45, blue: 0.96),
                    Color(red: 0.02, green: 0.28, blue: 0.78),
                    Color(red: 0.03, green: 0.16, blue: 0.52)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .midnightCAD:
            return LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.08, blue: 0.14),
                    Color(red: 0.03, green: 0.05, blue: 0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    var minorGridColor: Color {
        switch self {
        case .wwdcBlue: return Color.white.opacity(0.08)
        case .midnightCAD: return Color.cyan.opacity(0.07)
        }
    }

    var majorGridColor: Color {
        switch self {
        case .wwdcBlue: return Color.white.opacity(0.18)
        case .midnightCAD: return Color.cyan.opacity(0.16)
        }
    }

    var accentCyan: Color {
        Color(red: 0.35, green: 0.88, blue: 1.0)
    }

    var mintOk: Color {
        Color(red: 0.25, green: 0.95, blue: 0.68)
    }
}

struct BlueprintBackgroundView: View {
    let palette: BlueprintPalette

    var body: some View {
        ZStack {
            palette.backgroundGradient

            Canvas { context, size in
                let minorStep: CGFloat = 14
                let majorStep: CGFloat = 56

                var minorPath = Path()
                for x in stride(from: CGFloat(0), through: size.width, by: minorStep) {
                    minorPath.move(to: CGPoint(x: x, y: 0))
                    minorPath.addLine(to: CGPoint(x: x, y: size.height))
                }
                for y in stride(from: CGFloat(0), through: size.height, by: minorStep) {
                    minorPath.move(to: CGPoint(x: 0, y: y))
                    minorPath.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(minorPath, with: .color(palette.minorGridColor), lineWidth: 0.5)

                var majorPath = Path()
                for x in stride(from: CGFloat(0), through: size.width, by: majorStep) {
                    majorPath.move(to: CGPoint(x: x, y: 0))
                    majorPath.addLine(to: CGPoint(x: x, y: size.height))
                }
                for y in stride(from: CGFloat(0), through: size.height, by: majorStep) {
                    majorPath.move(to: CGPoint(x: 0, y: y))
                    majorPath.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(majorPath, with: .color(palette.majorGridColor), lineWidth: 0.8)

                let inset: CGFloat = 10
                let arm: CGFloat = 5
                let corners = [
                    CGPoint(x: inset, y: inset),
                    CGPoint(x: size.width - inset, y: inset),
                    CGPoint(x: inset, y: size.height - inset),
                    CGPoint(x: size.width - inset, y: size.height - inset)
                ]
                var crossPath = Path()
                for point in corners {
                    crossPath.move(to: CGPoint(x: point.x - arm, y: point.y))
                    crossPath.addLine(to: CGPoint(x: point.x + arm, y: point.y))
                    crossPath.move(to: CGPoint(x: point.x, y: point.y - arm))
                    crossPath.addLine(to: CGPoint(x: point.x, y: point.y + arm))
                }
                context.stroke(crossPath, with: .color(.white.opacity(0.35)), lineWidth: 1)
            }
            .allowsHitTesting(false)
        }
    }
}

struct GlassModule<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
            )
    }
}

struct BlueprintHeader: View {
    let tag: String
    let status: String
    let statusColor: Color

    var body: some View {
        HStack(spacing: 6) {
            Text(tag)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.92))
                .tracking(0.8)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 5, height: 5)
                Text(status)
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.black.opacity(0.24)))
        }
    }
}

// MARK: - System Telemetry

private struct SystemTelemetryEntry: TimelineEntry {
    let date: Date
    let batteryLevel: Int?
    let batteryState: String
    let thermalState: String
    let pingMs: Int?
    let uptimeHours: Int
    let systemVersion: String
}

private struct SystemTelemetryProvider: TimelineProvider {
    func placeholder(in context: Context) -> SystemTelemetryEntry {
        SystemTelemetryEntry(
            date: .now,
            batteryLevel: nil,
            batteryState: "WAITING FOR DEVICE",
            thermalState: "—",
            pingMs: nil,
            uptimeHours: 0,
            systemVersion: UIDevice.current.systemVersion
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SystemTelemetryEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            Task { completion(await collectTelemetry()) }
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SystemTelemetryEntry>) -> Void) {
        Task {
            let entry = await collectTelemetry()
            let refresh = Calendar.current.date(byAdding: .minute, value: 15, to: .now)
                ?? .now.addingTimeInterval(900)
            completion(Timeline(entries: [entry], policy: .after(refresh)))
        }
    }

    private func collectTelemetry() async -> SystemTelemetryEntry {
        let device = await MainActor.run { () -> (Int?, String, String) in
            UIDevice.current.isBatteryMonitoringEnabled = true
            let rawLevel = UIDevice.current.batteryLevel
            let level = rawLevel >= 0 ? Int((rawLevel * 100).rounded()) : nil

            let state: String
            switch UIDevice.current.batteryState {
            case .charging: state = "CHARGING"
            case .full: state = "CHARGED"
            case .unplugged: state = "ON BATTERY"
            default: state = "UNKNOWN"
            }
            return (level, state, UIDevice.current.systemVersion)
        }

        let thermal: String
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: thermal = "NOMINAL"
        case .fair: thermal = "FAIR"
        case .serious: thermal = "WARM"
        case .critical: thermal = "THROTTLE"
        @unknown default: thermal = "UNKNOWN"
        }

        let uptime = Int(ProcessInfo.processInfo.systemUptime / 3600)
        let latency = await measureHTTPSRTT()

        return SystemTelemetryEntry(
            date: .now,
            batteryLevel: device.0,
            batteryState: device.1,
            thermalState: thermal,
            pingMs: latency,
            uptimeHours: uptime,
            systemVersion: device.2
        )
    }

    private func measureHTTPSRTT() async -> Int? {
        guard let url = URL(string: "https://www.cloudflare.com/cdn-cgi/trace") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 4
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let start = Date()
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<400).contains(http.statusCode) else {
                return nil
            }
            return Int(Date().timeIntervalSince(start) * 1000)
        } catch {
            return nil
        }
    }
}

private struct SystemTelemetryWidgetView: View {
    let entry: SystemTelemetryEntry
    private let palette: BlueprintPalette = .wwdcBlue

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BlueprintHeader(
                tag: "SYS.TELEMETRY // IPADOS \(entry.systemVersion)",
                status: entry.pingMs.map { "\($0)ms RTT" } ?? "OFFLINE",
                statusColor: entry.pingMs == nil ? .orange : palette.mintOk
            )

            HStack(spacing: 8) {
                GlassModule {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("POWER")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.65))
                        Text(entry.batteryLevel.map { "\($0)%" } ?? "N/A")
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        ProgressView(value: Double(entry.batteryLevel ?? 0), total: 100)
                            .tint(palette.accentCyan)
                        Text(entry.batteryState)
                            .font(.system(size: 8, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.accentCyan)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GlassModule {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("HTTPS RTT")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.65))
                        Text(entry.pingMs.map { "\($0)ms" } ?? "ERR")
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                        Text("THERMAL: \(entry.thermalState)")
                            .font(.system(size: 8, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.mintOk)
                            .lineLimit(1)
                        Text("UPTIME: \(entry.uptimeHours)H")
                            .font(.system(size: 8, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(12)
        .containerBackground(for: .widget) {
            BlueprintBackgroundView(palette: palette)
        }
    }
}

struct SystemTelemetryWidget: Widget {
    let kind = "SystemTelemetry26"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SystemTelemetryProvider()) { entry in
            SystemTelemetryWidgetView(entry: entry)
        }
        .configurationDisplayName("System Telemetry 26")
        .description("Battery, thermal state, uptime, and HTTPS response latency.")
        .supportedFamilies([.systemMedium])
    }
}

// MARK: - GitHub Pulse (real public REST API)

private struct GitHubPulseEntry: TimelineEntry {
    let date: Date
    let username: String
    let latestRepo: String?
    let latestSHA: String?
    let latestMessage: String?
    let activityMatrix: [Int]
    let pullRequestEvents: Int
    let issueEvents: Int
    let totalEvents: Int
    let errorMessage: String?
}

private struct GitHubEvent: Decodable {
    struct Repository: Decodable {
        let name: String
    }

    struct Payload: Decodable {
        struct Commit: Decodable {
            let sha: String
            let message: String
        }
        let head: String?
        let commits: [Commit]?
    }

    let type: String
    let createdAt: String
    let repo: Repository
    let payload: Payload?

    enum CodingKeys: String, CodingKey {
        case type, repo, payload
        case createdAt = "created_at"
    }
}

private enum GitHubPulseError: Error {
    case invalidURL
    case invalidResponse
    case httpStatus(Int)
}

private struct GitHubPulseProvider: TimelineProvider {
    private let githubUser = "itzmnyzzzXD"

    func placeholder(in context: Context) -> GitHubPulseEntry {
        GitHubPulseEntry(
            date: .now,
            username: githubUser,
            latestRepo: nil,
            latestSHA: nil,
            latestMessage: nil,
            activityMatrix: Array(repeating: 0, count: 84),
            pullRequestEvents: 0,
            issueEvents: 0,
            totalEvents: 0,
            errorMessage: "LIVE DATA LOADS WHEN ADDED"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (GitHubPulseEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            Task { completion(await fetchGitHubData()) }
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GitHubPulseEntry>) -> Void) {
        Task {
            let entry = await fetchGitHubData()
            let refresh = Calendar.current.date(byAdding: .minute, value: 30, to: .now)
                ?? .now.addingTimeInterval(1800)
            completion(Timeline(entries: [entry], policy: .after(refresh)))
        }
    }

    private func fetchGitHubData() async -> GitHubPulseEntry {
        guard let encodedUser = githubUser.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://api.github.com/users/\(encodedUser)/events/public?per_page=100") else {
            return unavailable("INVALID USERNAME OR URL")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("BlueprintSuite-iPadOS", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw GitHubPulseError.invalidResponse
            }
            guard http.statusCode == 200 else {
                throw GitHubPulseError.httpStatus(http.statusCode)
            }

            let events = try JSONDecoder().decode([GitHubEvent].self, from: data)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
            let today = calendar.startOfDay(for: .now)
            let firstDay = calendar.date(byAdding: .day, value: -83, to: today) ?? today

            var matrix = Array(repeating: 0, count: 84)
            var pullRequests = 0
            var issues = 0

            let parserWithFractional = ISO8601DateFormatter()
            parserWithFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let parser = ISO8601DateFormatter()

            for event in events {
                if event.type == "PullRequestEvent" { pullRequests += 1 }
                if event.type == "IssuesEvent" { issues += 1 }

                let created = parserWithFractional.date(from: event.createdAt)
                    ?? parser.date(from: event.createdAt)
                guard let created else { continue }
                let eventDay = calendar.startOfDay(for: created)
                let offset = calendar.dateComponents([.day], from: firstDay, to: eventDay).day ?? -1
                if (0..<84).contains(offset) {
                    matrix[offset] += 1
                }
            }

            let latestPush = events.first(where: { $0.type == "PushEvent" })
            let latestEvent = latestPush ?? events.first
            let latestCommit = latestPush?.payload?.commits?.last
            let rawSHA = latestCommit?.sha ?? latestPush?.payload?.head
            let latestSHA = rawSHA.map { String($0.prefix(7)) }
            let message = latestCommit?.message
                .components(separatedBy: .newlines)
                .first
            let latestMessage: String?
            if let message, !message.isEmpty {
                latestMessage = message
            } else if latestPush != nil {
                latestMessage = "Push event received; commit details are not included in the public event payload."
            } else if let latestEvent {
                latestMessage = "Latest public activity: \(latestEvent.type)."
            } else {
                latestMessage = nil
            }

            let repoName = latestPush?.repo.name ?? latestEvent?.repo.name
            let shortRepo = repoName?.split(separator: "/").last.map(String.init)

            return GitHubPulseEntry(
                date: .now,
                username: githubUser,
                latestRepo: shortRepo,
                latestSHA: latestSHA,
                latestMessage: latestMessage,
                activityMatrix: matrix,
                pullRequestEvents: pullRequests,
                issueEvents: issues,
                totalEvents: events.count,
                errorMessage: nil
            )
        } catch GitHubPulseError.httpStatus(let code) {
            return unavailable("GITHUB HTTP \(code)")
        } catch {
            return unavailable("PUBLIC API UNAVAILABLE")
        }
    }

    private func unavailable(_ message: String) -> GitHubPulseEntry {
        GitHubPulseEntry(
            date: .now,
            username: githubUser,
            latestRepo: nil,
            latestSHA: nil,
            latestMessage: nil,
            activityMatrix: Array(repeating: 0, count: 84),
            pullRequestEvents: 0,
            issueEvents: 0,
            totalEvents: 0,
            errorMessage: message
        )
    }
}

private struct GitHubPulseWidgetView: View {
    let entry: GitHubPulseEntry
    private let palette: BlueprintPalette = .midnightCAD
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 12)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BlueprintHeader(
                tag: "GIT.PULSE // @\(entry.username.uppercased())",
                status: entry.errorMessage ?? "\(entry.totalEvents) EVENTS",
                statusColor: entry.errorMessage == nil ? palette.mintOk : .orange
            )

            HStack(spacing: 8) {
                GlassModule {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(entry.latestRepo ?? "PUBLIC ACTIVITY")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.accentCyan)
                            .lineLimit(1)

                        Text(entry.latestMessage ?? entry.errorMessage ?? "No public events were returned.")
                            .font(.system(size: 9, weight: .regular, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 0)

                        Text(entry.latestSHA.map { "HEAD • \($0)" } ?? "HEAD • UNAVAILABLE")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.mintOk)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
                }

                GlassModule {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("ACTIVITY")
                            Spacer(minLength: 1)
                            Text("12W")
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.7))

                        LazyVGrid(columns: columns, spacing: 2) {
                            ForEach(0..<84, id: \.self) { index in
                                let count = entry.activityMatrix[index]
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(activityColor(count))
                                    .frame(height: 8)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
                }
                .frame(maxWidth: 142)
            }

            HStack {
                Text("PR EVENTS \(entry.pullRequestEvents)")
                Spacer()
                Text("ISSUE EVENTS \(entry.issueEvents)")
                Spacer()
                Link("GITHUB ↗", destination: URL(string: "https://github.com/\(entry.username)")!)
            }
            .font(.system(size: 8, weight: .medium, design: .monospaced))
            .foregroundStyle(.white.opacity(0.78))
        }
        .foregroundStyle(.white)
        .padding(12)
        .containerBackground(for: .widget) {
            BlueprintBackgroundView(palette: palette)
        }
    }

    private func activityColor(_ count: Int) -> Color {
        if count == 0 { return .white.opacity(0.10) }
        if count == 1 { return palette.accentCyan.opacity(0.35) }
        if count <= 3 { return palette.accentCyan.opacity(0.65) }
        return .white.opacity(0.94)
    }
}

struct GitHubPulseWidget: Widget {
    let kind = "GitHubPulse26"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: GitHubPulseProvider()) { entry in
            GitHubPulseWidgetView(entry: entry)
        }
        .configurationDisplayName("GitHub Pulse 26")
        .description("Real public GitHub events and an 84-day activity matrix.")
        .supportedFamilies([.systemMedium])
    }
}

// MARK: - Dev Scratchpad

private struct DevScratchpadEntry: TimelineEntry {
    let date: Date
    let tasks: [SuiteTodo]
}

private struct DevScratchpadProvider: TimelineProvider {
    func placeholder(in context: Context) -> DevScratchpadEntry {
        DevScratchpadEntry(date: .now, tasks: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (DevScratchpadEntry) -> Void) {
        completion(DevScratchpadEntry(date: .now, tasks: SuiteStore.loadTasks()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DevScratchpadEntry>) -> Void) {
        let entry = DevScratchpadEntry(date: .now, tasks: SuiteStore.loadTasks())
        let refresh = Calendar.current.date(byAdding: .minute, value: 30, to: .now)
            ?? .now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

struct ToggleScratchpadTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Scratchpad Task"
    static var openAppWhenRun = false

    @Parameter(title: "Task ID") var taskID: String

    init() {
        taskID = ""
    }

    init(taskID: String) {
        self.taskID = taskID
    }

    func perform() async throws -> some IntentResult {
        var tasks = SuiteStore.loadTasks()
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else {
            return .result()
        }
        tasks[index].isDone.toggle()
        SuiteStore.saveTasks(tasks)
        return .result()
    }
}

private struct DevScratchpadWidgetView: View {
    let entry: DevScratchpadEntry
    private let palette: BlueprintPalette = .wwdcBlue

    private var completedCount: Int {
        entry.tasks.filter(\.isDone).count
    }

    private var utcString: String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: entry.date)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            BlueprintHeader(
                tag: "DEV // WORKSTATION",
                status: "LOCAL",
                statusColor: palette.mintOk
            )

            HStack(spacing: 8) {
                timeBox("UNIX EPOCH", value: String(Int(entry.date.timeIntervalSince1970)))
                timeBox("ISO-8601 UTC", value: utcString)
            }

            GlassModule {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("SCRATCHPAD // CHECKLIST")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                        Spacer(minLength: 4)
                        Text("\(completedCount)/\(entry.tasks.count) DONE")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.accentCyan)
                    }

                    if entry.tasks.isEmpty {
                        Text("NO LOCAL TASKS")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.65))
                    } else {
                        ForEach(entry.tasks.prefix(5)) { task in
                            Button(intent: ToggleScratchpadTaskIntent(taskID: task.id)) {
                                HStack(spacing: 8) {
                                    Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(task.isDone ? palette.mintOk : palette.accentCyan)
                                    Text(task.text)
                                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                                        .lineLimit(1)
                                        .strikethrough(task.isDone)
                                        .foregroundStyle(.white.opacity(task.isDone ? 0.55 : 0.95))
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 7) {
                launcher("Scriptable", symbol: "chevron.left.forwardslash.chevron.right", url: "scriptable://")
                launcher("Working Copy", symbol: "arrow.triangle.branch", url: "working-copy://")
                launcher("Termius", symbol: "terminal.fill", url: "termius://")
                launcher("GitHub", symbol: "chevron.left.forwardslash.chevron.right", url: "https://github.com/itzmnyzzzXD")
            }
        }
        .foregroundStyle(.white)
        .padding(12)
        .containerBackground(for: .widget) {
            BlueprintBackgroundView(palette: palette)
        }
    }

    private func timeBox(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 7, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.68))
            Text(value)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.55)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 0.7))
    }

    @ViewBuilder
    private func launcher(_ title: String, symbol: String, url: String) -> some View {
        if let destination = URL(string: url) {
            Link(destination: destination) {
                VStack(spacing: 4) {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                    Text(title)
                        .font(.system(size: 7, weight: .semibold, design: .monospaced))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 0.7))
            }
            .foregroundStyle(.white)
        }
    }
}

struct DevScratchpadWidget: Widget {
    let kind = "DevScratchpad26"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DevScratchpadProvider()) { entry in
            DevScratchpadWidgetView(entry: entry)
        }
        .configurationDisplayName("Dev Scratchpad 26")
        .description("Local checklist, Unix epoch, UTC clock, and deep links.")
        .supportedFamilies([.systemLarge])
    }
}

// MARK: - Widget bundle

@main
struct BlueprintWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SystemTelemetryWidget()
        GitHubPulseWidget()
        DevScratchpadWidget()
    }
}
