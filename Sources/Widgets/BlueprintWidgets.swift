import AppIntents
import SwiftUI
import WidgetKit
import UIKit

private struct TelemetryEntry: TimelineEntry {
    let date: Date
    let batteryPercent: Int?
    let batteryState: String
    let latencyMS: Int?
    let systemVersion: String
    let deviceModel: String
}

private struct TelemetryProvider: TimelineProvider {
    func placeholder(in context: Context) -> TelemetryEntry {
        TelemetryEntry(date: .now, batteryPercent: 80, batteryState: "Battery", latencyMS: 22, systemVersion: UIDevice.current.systemVersion, deviceModel: "iPad")
    }

    func getSnapshot(in context: Context, completion: @escaping (TelemetryEntry) -> Void) {
        Task { completion(await makeEntry()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TelemetryEntry>) -> Void) {
        Task {
            let entry = await makeEntry()
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(30 * 60))))
        }
    }

    private func makeEntry() async -> TelemetryEntry {
        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        let rawLevel = device.batteryLevel
        let battery = rawLevel >= 0 ? Int((rawLevel * 100).rounded()) : nil
        let state: String
        switch device.batteryState {
        case .charging: state = "Charging"
        case .full: state = "Full"
        case .unplugged: state = "On battery"
        default: state = "Unavailable"
        }

        var latency: Int?
        if let url = URL(string: "https://www.cloudflare.com/cdn-cgi/trace") {
            let start = Date()
            do {
                let (_, response) = try await URLSession.shared.data(from: url)
                if let http = response as? HTTPURLResponse, (200..<400).contains(http.statusCode) {
                    latency = Int(Date().timeIntervalSince(start) * 1000)
                }
            } catch {
                latency = nil
            }
        }

        return TelemetryEntry(date: .now, batteryPercent: battery, batteryState: state, latencyMS: latency, systemVersion: device.systemVersion, deviceModel: device.model)
    }
}

private struct TelemetryWidgetView: View {
    let entry: TelemetryEntry
    private var theme: SuiteTheme { SuiteStore.theme }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Image(systemName: "ipad.landscape")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 30, height: 30)
                    .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 2) {
                    Text("SYS // TELEMETRY").font(.system(size: 11, weight: .bold))
                    Text("\(entry.deviceModel) · iPadOS \(entry.systemVersion)")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(theme.secondaryText)
                }
                Spacer(minLength: 3)
                Text(entry.latencyMS.map { "\($0)ms" } ?? "OFFLINE")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(.white.opacity(0.14), in: Capsule())
            }

            HStack(spacing: 8) {
                telemetryTile("BATTERY", value: entry.batteryPercent.map { "\($0)%" } ?? "N/A", detail: entry.batteryState, icon: "battery.100percent")
                telemetryTile("NETWORK", value: entry.latencyMS.map { "\($0) ms" } ?? "Offline", detail: "HTTPS RTT", icon: "network")
                telemetryTile("SYSTEM", value: entry.systemVersion, detail: "iPadOS", icon: "gearshape.2")
            }

            HStack {
                Text("DEVICE STATUS")
                Spacer()
                Text(entry.date, style: .time)
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundStyle(theme.secondaryText)
        }
        .foregroundStyle(.white)
        .padding(14)
        .containerBackground(for: .widget) { widgetBackground }
    }

    private var widgetBackground: some View {
        ZStack {
            theme.gradient
            if SuiteStore.showGrid { BlueprintGrid() }
        }
    }

    private func telemetryTile(_ label: String, value: String, detail: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label).font(.system(size: 8, weight: .bold)).foregroundStyle(theme.secondaryText)
                Spacer(minLength: 1)
                Image(systemName: icon).font(.system(size: 10)).foregroundStyle(theme.accent)
            }
            Text(value).font(.system(size: 14, weight: .bold, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.7)
            Text(detail).font(.system(size: 9, design: .monospaced)).foregroundStyle(theme.secondaryText).lineLimit(1)
        }
        .padding(9)
        .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
        .background(.white.opacity(SuiteStore.glassOpacity), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.17), lineWidth: 1))
    }
}

struct SystemTelemetryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SystemTelemetryWidget", provider: TelemetryProvider()) { entry in
            TelemetryWidgetView(entry: entry)
        }
        .configurationDisplayName("System Telemetry")
        .description("Battery, iPadOS version, and HTTPS network latency.")
        .supportedFamilies([.systemMedium])
    }
}

private struct GitHubEntry: TimelineEntry {
    let date: Date
    let username: String
    let activity: GitHubActivitySnapshot?
}

private struct GitHubProvider: TimelineProvider {
    func placeholder(in context: Context) -> GitHubEntry {
        GitHubEntry(date: .now, username: "GitHub", activity: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (GitHubEntry) -> Void) {
        Task {
            let username = SuiteStore.githubUsername
            completion(GitHubEntry(date: .now, username: username, activity: await GitHubService.activity(username: username)))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GitHubEntry>) -> Void) {
        Task {
            let username = SuiteStore.githubUsername
            let activity = await GitHubService.activity(username: username)
            let entry = GitHubEntry(date: .now, username: username, activity: activity)
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(60 * 60))))
        }
    }
}

private struct GitHubPulseWidgetView: View {
    let entry: GitHubEntry
    private var theme: SuiteTheme { SuiteStore.theme }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 12)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("GIT // @\(entry.username.uppercased())").font(.system(size: 11, weight: .bold))
                    Text(entry.activity?.latestRepo.map { "\($0) @ \(entry.activity?.latestHash ?? "—")" } ?? "PUBLIC ACTIVITY")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                Text(entry.activity.map { "\($0.totalEvents) EVENTS" } ?? "NO DATA")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .padding(6)
                    .background(.white.opacity(0.13), in: Capsule())
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("12-WEEK PUBLIC ACTIVITY").font(.system(size: 8, weight: .bold, design: .monospaced))
                    Spacer()
                    Text("84 DAYS").font(.system(size: 8, design: .monospaced)).foregroundStyle(theme.secondaryText)
                }
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(0..<84, id: \.self) { index in
                        let count = activityCount(daysAgo: 83 - index)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(activityColor(count))
                            .frame(height: 8)
                    }
                }
            }
            .padding(9)
            .background(.white.opacity(SuiteStore.glassOpacity), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.15), lineWidth: 1))

            HStack {
                Text("PR EVENTS \(entry.activity?.pullRequestEvents ?? 0)")
                Spacer()
                Text("ISSUE EVENTS \(entry.activity?.issueEvents ?? 0)")
            }
            .font(.system(size: 8, weight: .medium, design: .monospaced))
            .foregroundStyle(theme.secondaryText)
        }
        .foregroundStyle(.white)
        .padding(14)
        .containerBackground(for: .widget) {
            ZStack {
                theme.gradient
                if SuiteStore.showGrid { BlueprintGrid() }
            }
        }
    }

    private func activityCount(daysAgo: Int) -> Int {
        guard let activity = entry.activity,
              let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: entry.date) else { return 0 }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return activity.dayCounts[formatter.string(from: date)] ?? 0
    }

    private func activityColor(_ count: Int) -> Color {
        if count == 0 { return .white.opacity(0.11) }
        if count == 1 { return theme.accent.opacity(0.36) }
        if count <= 3 { return theme.accent.opacity(0.65) }
        return .white.opacity(0.94)
    }
}

struct GitHubPulseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GitHubPulseWidget", provider: GitHubProvider()) { entry in
            GitHubPulseWidgetView(entry: entry)
        }
        .configurationDisplayName("GitHub Pulse")
        .description("Recent public GitHub activity over the last 12 weeks.")
        .supportedFamilies([.systemMedium])
    }
}

private struct ScratchpadEntry: TimelineEntry {
    let date: Date
    let tasks: [SuiteTodo]
}

private struct ScratchpadProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScratchpadEntry {
        ScratchpadEntry(date: .now, tasks: SuiteStore.loadTasks())
    }
    func getSnapshot(in context: Context, completion: @escaping (ScratchpadEntry) -> Void) {
        completion(ScratchpadEntry(date: .now, tasks: SuiteStore.loadTasks()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ScratchpadEntry>) -> Void) {
        let entry = ScratchpadEntry(date: .now, tasks: SuiteStore.loadTasks())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(30 * 60))))
    }
}

struct ToggleTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Scratchpad Task"
    static var openAppWhenRun = false
    @Parameter(title: "Task ID") var taskID: String
    init() { taskID = "" }
    init(taskID: String) { self.taskID = taskID }
    func perform() async throws -> some IntentResult {
        var tasks = SuiteStore.loadTasks()
        if let index = tasks.firstIndex(where: { $0.id == taskID }) {
            tasks[index].isDone.toggle()
            SuiteStore.saveTasks(tasks)
        }
        return .result()
    }
}

private struct ScratchpadWidgetView: View {
    let entry: ScratchpadEntry
    private var theme: SuiteTheme { SuiteStore.theme }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 29, height: 29)
                    .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("DEV // WORKSTATION").font(.system(size: 11, weight: .bold))
                    Text("iPadOS \(UIDevice.current.systemVersion) · LOCAL TASKS")
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(theme.secondaryText)
                }
                Spacer()
                Text("Shared checklist")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.secondaryText)
            }

            HStack(spacing: 8) {
                timeBox("UNIX EPOCH", value: String(Int(entry.date.timeIntervalSince1970)))
                timeBox("ISO-8601 UTC", value: ISO8601DateFormatter().string(from: entry.date).prefix(16).description + "Z")
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("SCRATCHPAD · CHECKLIST").font(.system(size: 9, weight: .bold, design: .monospaced))
                    Spacer()
                    Text("\(entry.tasks.filter(\.isDone).count)/\(entry.tasks.count) DONE")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.accent)
                }
                ForEach(entry.tasks.prefix(5)) { task in
                    Button(intent: ToggleTaskIntent(taskID: task.id)) {
                        HStack(spacing: 8) {
                            Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(task.isDone ? .green : theme.accent)
                            Text(task.text)
                                .font(.system(size: 10, weight: .medium))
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
            .padding(10)
            .background(.white.opacity(SuiteStore.glassOpacity), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.15), lineWidth: 1))

            HStack(spacing: 8) {
                launcher("Scriptable", symbol: "chevron.left.forwardslash.chevron.right", url: "scriptable://")
                launcher("Working Copy", symbol: "arrow.triangle.branch", url: "working-copy://")
                launcher("Termius", symbol: "terminal.fill", url: "termius://")
                launcher("Developer", symbol: "hammer.fill", url: "developer://")
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .containerBackground(for: .widget) {
            ZStack {
                theme.gradient
                if SuiteStore.showGrid { BlueprintGrid() }
            }
        }
    }

    private func timeBox(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 7, weight: .bold, design: .monospaced)).foregroundStyle(theme.secondaryText)
            Text(value).font(.system(size: 9, weight: .bold, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 9))
    }

    private func launcher(_ title: String, symbol: String, url: String) -> some View {
        Group {
            if let destination = URL(string: url) {
                Link(destination: destination) {
                    VStack(spacing: 4) {
                        Image(systemName: symbol).font(.system(size: 13, weight: .semibold))
                        Text(title).font(.system(size: 7, weight: .semibold)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 9))
                }
            }
        }
        .foregroundStyle(.white)
    }
}

struct DevScratchpadWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DevScratchpadWidget", provider: ScratchpadProvider()) { entry in
            ScratchpadWidgetView(entry: entry)
        }
        .configurationDisplayName("Dev Scratchpad")
        .description("Checklist, time telemetry, and app launchers.")
        .supportedFamilies([.systemLarge])
    }
}

private struct BlueprintGrid: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            stride(from: 0.0, through: size.width, by: 18).forEach { x in
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
            }
            stride(from: 0.0, through: size.height, by: 18).forEach { y in
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(path, with: .color(.white.opacity(0.07)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
    }
}

@main
struct BlueprintWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SystemTelemetryWidget()
        GitHubPulseWidget()
        DevScratchpadWidget()
    }
}
