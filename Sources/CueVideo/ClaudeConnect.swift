import Foundation
import AppKit

/// Adds Cámaras US to the Claude desktop app, so a church's Claude can set it up and
/// run it (through cuevideo-mcp, inside this app). One button in Setup > AI assistant.
///
/// Claude Desktop reads its local connectors from
/// ~/Library/Application Support/Claude/claude_desktop_config.json, under "mcpServers".
/// We add or update one entry, "camaras-us", and leave everything else in the file
/// as it was (the entry under the app's former name is removed). The first time we change an existing file, a copy is kept beside it.
enum ClaudeConnect {
    static let serverName = "camaras-us"
    /// The entry written before the rename. It is removed even if the original Churchfront
    /// Video app wrote it: both ship the same bundle ID, so only one of them is meant to be installed.
    static let legacyServerName = "churchfront-video"

    /// The "mcpServers" table with our entry pointing at `command`, or removed when it is nil.
    static func updating(_ servers: [String: Any], command: String?) -> [String: Any] {
        var servers = servers
        servers[legacyServerName] = nil
        servers[serverName] = command.map { ["command": $0, "args": [String]()] as [String: Any] }
        return servers
    }

    enum State: Equatable {
        case noClaude          // Claude Desktop isn't installed
        case notConnected
        case connected
        case stalePath         // connected, but to a copy of the app somewhere else
        case runFromDownloads  // this copy is running from the disk image or Downloads
    }

    static var configURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Claude/claude_desktop_config.json")
    }

    /// The MCP server inside this copy of the app.
    static var serverPath: String { Bundle.main.bundlePath + "/Contents/MacOS/cuevideo-mcp" }

    static var claudeInstalled: Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop") != nil
            || FileManager.default.fileExists(atPath: "/Applications/Claude.app")
    }

    /// Running from the disk image, or from a quarantined copy macOS moved aside: the path
    /// would stop working once the disk image is ejected, so ask for Applications first.
    static var runningFromTemporaryPlace: Bool {
        let p = Bundle.main.bundlePath
        return p.hasPrefix("/Volumes/") || p.contains("/AppTranslocation/")
    }

    static func state() -> State {
        if runningFromTemporaryPlace { return .runFromDownloads }
        guard claudeInstalled else { return .noClaude }
        let servers = readConfig()["mcpServers"] as? [String: Any] ?? [:]
        guard let entry = servers[serverName] as? [String: Any] else {
            return servers[legacyServerName] == nil ? .notConnected : .stalePath
        }
        return (entry["command"] as? String) == serverPath ? .connected : .stalePath
    }

    private static func readConfig() -> [String: Any] {
        guard let data = try? Data(contentsOf: configURL),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return obj
    }

    /// Adds (or points at this copy) the camaras-us entry. Returns an error message,
    /// or nil when it worked.
    @discardableResult
    static func connect() -> String? {
        if runningFromTemporaryPlace { return tr("Move Cámaras US to your Applications folder and open it from there first.", es: "Primero mové Cámaras US a la carpeta Aplicaciones y abrila desde ahí.") }
        let fm = FileManager.default
        let exists = fm.fileExists(atPath: configURL.path)
        var config: [String: Any] = [:]
        if exists {
            guard let data = try? Data(contentsOf: configURL) else { return tr("Couldn't read Claude's settings file.", es: "No se pudo leer el archivo de configuración de Claude.") }
            if !data.isEmpty {
                guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    return tr("Claude's settings file has a problem, so it was left alone: \(configURL.path)", es: "El archivo de configuración de Claude tiene un problema, así que no se tocó: \(configURL.path)")
                }
                config = obj
            }
            let backup = configURL.deletingLastPathComponent().appendingPathComponent("claude_desktop_config.before-camaras-us.json")
            if !fm.fileExists(atPath: backup.path) { try? fm.copyItem(at: configURL, to: backup) }
        }
        config["mcpServers"] = updating(config["mcpServers"] as? [String: Any] ?? [:], command: serverPath)
        do {
            try fm.createDirectory(at: configURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONSerialization.data(withJSONObject: config, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            try data.write(to: configURL, options: .atomic)
        } catch {
            return tr("Couldn't save Claude's settings: \(error.localizedDescription)", es: "No se pudo guardar la configuración de Claude: \(error.localizedDescription)")
        }
        return state() == .connected ? nil : tr("Saved, but Claude's settings didn't read back as expected.", es: "Se guardó, pero la configuración de Claude no se leyó como se esperaba.")
    }

    /// Takes the camaras-us entry out again, leaving the rest of the file alone.
    @discardableResult
    static func disconnect() -> String? {
        var config = readConfig()
        guard let servers = config["mcpServers"] as? [String: Any] else { return nil }
        config["mcpServers"] = updating(servers, command: nil)
        do {
            let data = try JSONSerialization.data(withJSONObject: config, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            try data.write(to: configURL, options: .atomic)
            return nil
        } catch { return tr("Couldn't save Claude's settings: \(error.localizedDescription)", es: "No se pudo guardar la configuración de Claude: \(error.localizedDescription)") }
    }

    /// What to say to Claude after connecting.
    static let firstPrompt = "Help me set up Cámaras US for our church. Find our ATEM switcher and PTZ cameras on the network, check with me which camera is which, and set them up."
}
