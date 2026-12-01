import Foundation

/// The Slack workspace that was on screen when a link was clicked.
///
/// Slack's URL hand-off carries no workspace, so Triage reads the selection
/// Slack persists in its own `root-state.json`. A click can only come from
/// the visible workspace, so the selected one is the source.
public struct SlackWorkspace: Equatable {
    public var id: String
    public var name: String?
    public var domain: String?

    public init(id: String, name: String? = nil, domain: String? = nil) {
        self.id = id
        self.name = name
        self.domain = domain
    }
}

public enum SlackWorkspaceError: Error, Equatable, CustomStringConvertible {
    case readError(path: String, reason: String)
    case parseError(String)

    public var description: String {
        switch self {
        case .readError(let path, let reason):
            return "could not read \(path): \(reason)"
        case .parseError(let message):
            return "Slack root-state parse error: \(message)"
        }
    }
}

public enum SlackWorkspaceResolver {
    public static let slackBundleID = "com.tinyspeck.slackmacgap"

    /// The direct-download build first, then the Mac App Store build's container.
    public static var defaultRootStateURLs: [URL] {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let storagePath = "Library/Application Support/Slack/storage/root-state.json"
        return [
            home.appendingPathComponent(storagePath),
            home.appendingPathComponent("Library/Containers/\(slackBundleID)/Data/\(storagePath)"),
        ]
    }

    /// The selected workspace, or nil when Slack has none recorded.
    public static func parse(rootStateJSON data: Data) throws -> SlackWorkspace? {
        let state: RootStateModel
        do {
            state = try JSONDecoder().decode(RootStateModel.self, from: data)
        } catch {
            throw SlackWorkspaceError.parseError(String(describing: error))
        }
        guard let id = state.workspacesMeta?.selectedWorkspaceId, !id.isEmpty else { return nil }
        let entry = state.workspaces?[id]
        return SlackWorkspace(id: id, name: entry?.name, domain: entry?.domain)
    }

    /// Reads the first candidate that exists. Nil when none does, i.e. Slack
    /// has never run on this machine.
    public static func load(
        from candidates: [URL] = defaultRootStateURLs,
        fileManager: FileManager = .default
    ) throws -> SlackWorkspace? {
        guard let url = candidates.first(where: { fileManager.fileExists(atPath: $0.path) }) else {
            return nil
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw SlackWorkspaceError.readError(path: url.path, reason: error.localizedDescription)
        }
        return try parse(rootStateJSON: data)
    }
}

private struct RootStateModel: Decodable {
    struct Meta: Decodable {
        let selectedWorkspaceId: String?
    }

    struct Workspace: Decodable {
        let name: String?
        let domain: String?
    }

    let workspacesMeta: Meta?
    let workspaces: [String: Workspace]?
}
