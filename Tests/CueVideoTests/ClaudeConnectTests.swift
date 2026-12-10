import XCTest
@testable import CueVideo

final class ClaudeConnectTests: XCTestCase {
    private let other: [String: Any] = ["command": "/other"]

    func testConnectingReplacesTheLegacyEntryAndKeepsTheRest() {
        let servers = ClaudeConnect.updating(["churchfront-video": ["command": "/old"], "other": other], command: "/new")

        XCTAssertEqual(Set(servers.keys), ["camaras-us", "other"])
        XCTAssertEqual((servers["camaras-us"] as? [String: Any])?["command"] as? String, "/new")
    }

    func testDisconnectingRemovesBothEntriesAndKeepsTheRest() {
        let servers = ClaudeConnect.updating(["churchfront-video": ["command": "/old"], "camaras-us": ["command": "/new"], "other": other], command: nil)

        XCTAssertEqual(Set(servers.keys), ["other"])
    }
}
