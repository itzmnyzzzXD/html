import Foundation
import SwiftUI
import WidgetKit

enum SuiteTheme: String, CaseIterable, Identifiable {
    case sky, midnight, monochrome
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sky: return "WWDC Sky"
        case .midnight: return "Midnight CAD"
        case .monochrome: return "Monochrome"
        }
    }
    var gradient: LinearGradient {
        let colors: [Color]
        switch self {
        case .sky:
            colors = [Color(red: 0.06, green: 0.56, blue: 1.0), Color(red: 0.00, green: 0.36, blue: 0.88), Color(red: 0.03, green: 0.22, blue: 0.66)]
        case .midnight:
            colors = [Color(red: 0.05, green: 0.10, blue: 0.19), Color(red: 0.03, green: 0.07, blue: 0.14), Color(red: 0.015, green: 0.03, blue: 0.08)]
        case .monochrome:
            colors = [Color(white: 0.17), Color(white: 0.08), Color.black]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var accent: Color {
        switch self {
        case .sky: return Color(red: 0.55, green: 0.85, blue: 1.0)
        case .midnight: return Color(red: 0.45, green: 0.78, blue: 1.0)
        case .monochrome: return .white
        }
    }
    var secondaryText: Color { Color.white.opacity(0.72) }
}

struct SuiteTodo: Codable, Identifiable, Equatable {
    var id: String
    var text: String
    var isDone: Bool
    init(id: String = UUID().uuidString, text: String, isDone: Bool = false) {
        self.id = id
        self.text = text
        self.isDone = isDone
    }
}

enum SuiteStore {
    // Standard defaults avoids requiring an App Group entitlement just to install.
    // Widgets use their own defaults container when a signing profile lacks App Groups.
    static let defaults = UserDefaults.standard
    static var theme: SuiteTheme { SuiteTheme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .sky }
    static var githubUsername: String { defaults.string(forKey: "githubUsername") ?? "itzmnyzzzXD" }
    static var githubOwner: String { defaults.string(forKey: "githubOwner") ?? "itzmnyzzzXD" }
    static var githubRepo: String { defaults.string(forKey: "githubRepo") ?? "html" }
    static var showGrid: Bool { defaults.object(forKey: "showGrid") as? Bool ?? true }
    static var cornerRadius: Double {
        min(max(defaults.object(forKey: "cornerRadius") as? Double ?? 20, 12), 30)
    }
    static var glassOpacity: Double {
        min(max(defaults.object(forKey: "glassOpacity") as? Double ?? 0.14, 0.05), 0.30)
    }
    static func loadTasks() -> [SuiteTodo] {
        guard let data = defaults.data(forKey: "todoItems"),
              let items = try? JSONDecoder().decode([SuiteTodo].self, from: data) else {
            return [
                SuiteTodo(text: "Configure the Blueprint widgets", isDone: true),
                SuiteTodo(text: "Connect a GitHub repository"),
                SuiteTodo(text: "Import an IPA into the library"),
                SuiteTodo(text: "Review the latest build")
            ]
        }
        return items
    }
    static func saveTasks(_ tasks: [SuiteTodo]) {
        guard let data = try? JSONEncoder().encode(tasks) else { return }
        defaults.set(data, forKey: "todoItems")
        WidgetCenter.shared.reloadTimelines(ofKind: "DevScratchpadWidget")
    }
}

struct GitHubActivitySnapshot {
    var dayCounts: [String: Int]
    var latestHash: String?
    var latestRepo: String?
    var pullRequestEvents: Int
    var issueEvents: Int
    var totalEvents: Int
}

struct GitHubRun: Decodable, Identifiable {
    let id: Int64
    let name: String
    let status: String
    let conclusion: String?
    let headBranch: String
    let headSHA: String
    let htmlURL: String
    let updatedAt: String
    enum CodingKeys: String, CodingKey {
        case id, name, status, conclusion
        case headBranch = "head_branch"
        case headSHA = "head_sha"
        case htmlURL = "html_url"
        case updatedAt = "updated_at"
    }
    var shortSHA: String { String(headSHA.prefix(7)) }
    var resultLabel: String {
        if status != "completed" { return status.capitalized }
        return (conclusion ?? "completed").replacingOccurrences(of: "_", with: " ").capitalized
    }
}

enum GitHubServiceError: LocalizedError {
    case invalidURL
    case httpStatus(Int)
    case invalidResponse
    var errorDescription: String? {
        switch self {
        case .invalidURL: return "The GitHub repository address is invalid."
        case .httpStatus(let code): return "GitHub returned HTTP \(code). Check repository visibility and its address. (HTTP \(code))"
        case .invalidResponse: return "GitHub returned data that could not be read."
        }
    }
}

enum GitHubService {
    private struct Event: Decodable {
        struct Repository: Decodable { let name: String }
        struct Payload: Decodable { let head: String? }
        let type: String
        let createdAt: String
        let repo: Repository
        let payload: Payload?
        enum CodingKeys: String, CodingKey {
            case type, repo, payload
            case createdAt = "created_at"
        }
    }
    private struct RunsResponse: Decodable {
        let workflowRuns: [GitHubRun]
        enum CodingKeys: String, CodingKey { case workflowRuns = "workflow_runs" }
    }

    static func activity(username: String) async -> GitHubActivitySnapshot? {
        let trimmed = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://api.github.com/users/\(encoded)/events/public?per_page=100") else { return nil }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 15
            request.setValue("BlueprintSuite-iPadOS", forHTTPHeaderField: "User-Agent")
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            let events = try JSONDecoder().decode([Event].self, from: data)
            let parser = ISO8601DateFormatter()
            let keyFormatter = DateFormatter()
            keyFormatter.locale = Locale(identifier: "en_US_POSIX")
            keyFormatter.timeZone = TimeZone(secondsFromGMT: 0)
            keyFormatter.dateFormat = "yyyy-MM-dd"
            var days: [String: Int] = [:]
            var latestHash: String?
            var latestRepo: String?
            var prs = 0
            var issues = 0
            for event in events {
                if let date = parser.date(from: event.createdAt) {
                    days[keyFormatter.string(from: date), default: 0] += 1
                }
                if event.type == "PullRequestEvent" { prs += 1 }
                if event.type == "IssuesEvent" { issues += 1 }
                if event.type == "PushEvent", latestHash == nil,
                   let hash = event.payload?.head, !hash.isEmpty {
                    latestHash = String(hash.prefix(7))
                    latestRepo = event.repo.name
                }
            }
            return GitHubActivitySnapshot(dayCounts: days, latestHash: latestHash, latestRepo: latestRepo, pullRequestEvents: prs, issueEvents: issues, totalEvents: events.count)
        } catch {
            return nil
        }
    }

    static func workflowRuns(owner: String, repo: String) async throws -> [GitHubRun] {
        let cleanOwner = owner.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanRepo = repo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanOwner.isEmpty, !cleanRepo.isEmpty,
              let ownerPart = cleanOwner.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let repoPart = cleanRepo.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://api.github.com/repos/\(ownerPart)/\(repoPart)/actions/runs?per_page=20") else {
            throw GitHubServiceError.invalidURL
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("BlueprintSuite-iPadOS", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw GitHubServiceError.invalidResponse }
        guard http.statusCode == 200 else { throw GitHubServiceError.httpStatus(http.statusCode) }
        return try JSONDecoder().decode(RunsResponse.self, from: data).workflowRuns
    }
}
