import Foundation
import Testing
@testable import TriageCore

@Suite("SlackWorkspaceResolver")
struct SlackWorkspaceResolverTests {

    private static let twoWorkspacesJSON = """
    {
      "workspacesMeta": { "selectedWorkspaceId": "T002", "selectedUserId": "U1" },
      "workspaces": {
        "T001": { "id": "T001", "name": "Acme", "domain": "acme", "url": "https://acme.slack.com/" },
        "T002": { "id": "T002", "name": "Side Project", "domain": "side-project", "url": "https://side-project.slack.com/" }
      },
      "appTeams": { "selectedTeamId": {} }
    }
    """

    // MARK: - parse

    @Test func parse_returnsSelectedWorkspace() throws {
        let workspace = try SlackWorkspaceResolver.parse(rootStateJSON: Data(Self.twoWorkspacesJSON.utf8))
        #expect(workspace == SlackWorkspace(id: "T002", name: "Side Project", domain: "side-project"))
    }

    @Test func parse_noSelection_returnsNil() throws {
        let json = #"{ "workspaces": { "T001": { "name": "Acme", "domain": "acme" } } }"#
        #expect(try SlackWorkspaceResolver.parse(rootStateJSON: Data(json.utf8)) == nil)
    }

    /// A selection Slack hasn't listed yet still yields its id, so id rules keep working.
    @Test func parse_selectionMissingFromWorkspaces_returnsIDOnly() throws {
        let json = #"{ "workspacesMeta": { "selectedWorkspaceId": "T009" }, "workspaces": {} }"#
        let workspace = try SlackWorkspaceResolver.parse(rootStateJSON: Data(json.utf8))
        #expect(workspace == SlackWorkspace(id: "T009"))
    }

    @Test func parse_invalidJSON_throwsParseError() {
        #expect {
            try SlackWorkspaceResolver.parse(rootStateJSON: Data("not json".utf8))
        } throws: { error in
            if case SlackWorkspaceError.parseError = error { return true }
            return false
        }
    }

    // MARK: - load

    @Test func load_noCandidateExists_returnsNil() throws {
        let missing = Self.temporaryDirectory().appendingPathComponent("root-state.json")
        #expect(try SlackWorkspaceResolver.load(from: [missing]) == nil)
    }

    @Test func load_fallsBackToLaterCandidate() throws {
        let directory = Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let missing = directory.appendingPathComponent("direct/root-state.json")
        let present = directory.appendingPathComponent("container/root-state.json")
        try FileManager.default.createDirectory(
            at: present.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data(Self.twoWorkspacesJSON.utf8).write(to: present)

        let workspace = try SlackWorkspaceResolver.load(from: [missing, present])
        #expect(workspace?.domain == "side-project")
    }

    private static func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("SlackWorkspaceResolverTests-\(UUID().uuidString)")
    }
}
