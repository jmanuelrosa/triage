import Foundation

public struct Rule: Codable, Equatable {
    public var host: String?
    public var path: String?
    public var sourceApp: String?
    public var cwd: String?
    public var slackWorkspace: String?
    public var browser: String

    public init(
        host: String? = nil,
        path: String? = nil,
        sourceApp: String? = nil,
        cwd: String? = nil,
        slackWorkspace: String? = nil,
        browser: String
    ) {
        self.host = host
        self.path = path
        self.sourceApp = sourceApp
        self.cwd = cwd
        self.slackWorkspace = slackWorkspace
        self.browser = browser
    }

    enum CodingKeys: String, CodingKey {
        case host
        case path
        case sourceApp = "source_app"
        case cwd
        case slackWorkspace = "slack_workspace"
        case browser
    }
}

public struct MatchContext: Equatable {
    public var host: String?
    public var path: String
    public var sourceBundleID: String?
    public var sourceAppName: String?
    /// Resolved current working directory associated with the URL, from one
    /// of two signals: the AE sender's parent process (terminal-launched via
    /// `/usr/bin/open`), or — for loopback URLs — the process listening on
    /// the URL's TCP port (dev-server auto-open path). `nil` when neither
    /// signal applies. Rules with `cwd:` only match when this is set, by
    /// design — see RuleMatcher.
    public var cwd: String?
    /// Set only for links clicked in Slack, and only when some rule asks for it.
    public var slackWorkspace: SlackWorkspace?

    public init(
        host: String?,
        path: String,
        sourceBundleID: String? = nil,
        sourceAppName: String? = nil,
        cwd: String? = nil,
        slackWorkspace: SlackWorkspace? = nil
    ) {
        self.host = host
        self.path = path
        self.sourceBundleID = sourceBundleID
        self.sourceAppName = sourceAppName
        self.cwd = cwd
        self.slackWorkspace = slackWorkspace
    }
}
