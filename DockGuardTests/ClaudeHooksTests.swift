import Foundation
import Testing
@testable import DockGuard

/// Claude Code 연결 (PLAN.md 14): 다른 설정·훅을 건드리지 않고 DockGuard 훅만 넣고 빼는지
@MainActor
struct ClaudeHooksTests {
    /// 사용자 훅이 이미 있는 설정 (순서·들여쓰기·한글·이스케이프·숫자를 일부러 섞음)
    static let sample = """
    {
      "permissions": { "allow": ["Bash(ls:*)"], "deny": [] },
      "model": "opus",
      "hooks": {
        "Stop": [
          { "hooks": [ { "type": "command", "command": "say \\"끝\\" {done}", "timeout": 30 } ] }
        ],
        "PostToolUse": [
          { "matcher": "Edit", "hooks": [ { "type": "command", "command": "fmt" } ] }
        ]
      },
      "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" },
      "language": "korean"
    }

    """

    // MARK: 훅 넣고 빼기

    @Test func 넣으면_세_가지_모두_연결되고_사용자_훅은_남음() throws {
        let before = try #require(try JSONSerialization.jsonObject(with: Data(Self.sample.utf8)) as? [String: Any])
        let hooks = ClaudeHooks.adding(to: before["hooks"])
        #expect(ClaudeHooks.status(of: hooks) == .connected)
        let stop = try #require(hooks["Stop"] as? [[String: Any]])
        #expect(stop.count == 2)
        #expect(((stop[0]["hooks"] as? [[String: Any]])?.first?["command"] as? String) == "say \"끝\" {done}")
        #expect(hooks["PostToolUse"] != nil)
        #expect((hooks["Notification"] as? [[String: Any]])?.first?["matcher"] as? String == "permission_prompt")
    }

    @Test func 두_번_넣어도_한_벌만() {
        let once = ClaudeHooks.adding(to: nil)
        let twice = ClaudeHooks.adding(to: once)
        #expect(NSDictionary(dictionary: once).isEqual(to: twice))
    }

    @Test func 빼면_우리_훅만_사라지고_빈_이벤트는_지움() throws {
        let before = try #require(try JSONSerialization.jsonObject(with: Data(Self.sample.utf8)) as? [String: Any])
        let added = ClaudeHooks.adding(to: before["hooks"])
        let removed = try #require(ClaudeHooks.removing(from: added))
        #expect(NSDictionary(dictionary: removed).isEqual(to: before["hooks"] as! [String: Any]))
        #expect(ClaudeHooks.status(of: removed) == .notConnected)
        #expect(ClaudeHooks.removing(from: ClaudeHooks.adding(to: nil)) == nil)   // 우리 것뿐이면 hooks 자체를 지움
    }

    @Test func 일부만_있으면_partial() {
        var hooks = ClaudeHooks.adding(to: nil)
        hooks["Notification"] = nil
        #expect(ClaudeHooks.status(of: hooks) == .partial)
        #expect(ClaudeHooks.status(of: ClaudeHooks.adding(to: hooks)) == .connected)
        #expect(ClaudeHooks.status(of: nil) == .notConnected)
    }

    @Test func 복사용_설정글도_같은_훅() throws {
        let json = try #require(try JSONSerialization.jsonObject(with: Data(AppState.agentHookSettings.utf8)) as? [String: Any])
        #expect(ClaudeHooks.status(of: json["hooks"]) == .connected)
    }

    // MARK: 글자 단위로 hooks만 바꾸기

    @Test func hooks_밖의_글자는_그대로() throws {
        let out = try JSONTopLevelEditor.setting("hooks", to: ["Stop": []], in: Self.sample)
        #expect(out.hasPrefix("""
        {
          "permissions": { "allow": ["Bash(ls:*)"], "deny": [] },
          "model": "opus",
          "hooks": {
        """))
        #expect(out.hasSuffix("""
          },
          "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" },
          "language": "korean"
        }

        """))
    }

    @Test(arguments: [
        ("{}", #"{"a":1,"hooks":{"x":true}}"#),
        ("{\n}\n", nil),
        (#"{"a":1}"#, nil),
        ("{\n  \"a\": 1,\n  \"hooks\": {}\n}\n", nil),
        ("{\n  \"hooks\": {},\n  \"a\": 1\n}\n", nil),
        ("{\n  \"hooks\": {}\n}\n", nil),
        (#"{"s": "}\"{", "hooks": {"y": "[\\\"]"}, "n": -1.5e3, "t": null}"#, nil),
    ] as [(String, String?)])
    func 여러_모양에서_넣고_빼도_올바른_JSON(text: String, _: String?) throws {
        let original = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        for value in [["new": [1, 2]] as Any, nil] {
            let out = try JSONTopLevelEditor.setting("hooks", to: value, in: text)
            let parsed = try #require(try JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String: Any])
            var a = original, b = parsed
            a["hooks"] = nil; b["hooks"] = nil
            #expect(NSDictionary(dictionary: a).isEqual(to: b), "\(text) → \(out)")
            if let value { #expect((parsed["hooks"] as? NSDictionary)?.isEqual(to: value as! [String: Any]) == true) }
            else { #expect(parsed["hooks"] == nil) }
        }
    }

    @Test(arguments: ["", "[]", "{", #"{"a": }"#, #"{"a": 1,}"#, "// 주석\n{}", #"{"a": "끝나지 않은}"#])
    func JSON이_아니면_건드리지_않음(text: String) {
        #expect(throws: JSONTopLevelEditor.EditError.self) { try JSONTopLevelEditor.setting("hooks", to: [:], in: text) }
    }

    // MARK: 파일

    private func tempSettings(_ text: String?) throws -> (dir: URL, installer: ClaudeHookInstaller) {
        let dir = FileManager.default.temporaryDirectory.appending(path: "dockguard-test-\(UUID().uuidString)/.claude")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appending(path: "settings.json")
        if let text { try Data(text.utf8).write(to: url) }
        return (dir, ClaudeHookInstaller(settingsURL: url))
    }

    @Test func 파일에_연결하고_끊기_백업과_권한() throws {
        let (dir, installer) = try tempSettings(Self.sample)
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        let url = installer.settingsURL
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        #expect(installer.state() == .hooks(.notConnected))

        let backup = try #require(try installer.install(now: Date(timeIntervalSince1970: 0)))
        #expect(try String(contentsOf: backup, encoding: .utf8) == Self.sample)
        #expect(backup.lastPathComponent.hasPrefix("settings.json.bak-dockguard-"))
        #expect(installer.state() == .hooks(.connected))
        #expect((try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int) == 0o600)
        #expect(try installer.install(now: Date(timeIntervalSince1970: 1)) == nil)   // 이미 연결 → 안 씀

        let second = try #require(try installer.uninstall(now: Date(timeIntervalSince1970: 0)))   // 같은 초
        #expect(second != backup)
        #expect(try String(contentsOf: backup, encoding: .utf8) == Self.sample)   // 앞 백업은 그대로
        #expect(installer.state() == .hooks(.notConnected))
        let after = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let original = try #require(try JSONSerialization.jsonObject(with: Data(Self.sample.utf8)) as? [String: Any])
        #expect(NSDictionary(dictionary: after).isEqual(to: original))
    }

    @Test func 설정_파일이_없으면_새로_만듦_폴더가_없으면_오류() throws {
        let (dir, installer) = try tempSettings(nil)
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        #expect(installer.state() == .hooks(.notConnected))
        #expect(try installer.install() == nil)   // 백업할 원본 없음
        #expect(installer.state() == .hooks(.connected))

        let missing = ClaudeHookInstaller(settingsURL: dir.deletingLastPathComponent().appending(path: "nope/.claude/settings.json"))
        #expect(missing.state() == .noClaude)
        #expect(throws: ClaudeHookInstaller.InstallError.noClaudeFolder) { try missing.install() }
    }

    @Test func 깨진_파일은_건드리지_않음() throws {
        let broken = "{ \"model\": \"opus\", // 주석\n }"
        let (dir, installer) = try tempSettings(broken)
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        #expect(installer.state() == .unreadable)
        #expect(throws: ClaudeHookInstaller.InstallError.unreadable) { try installer.install() }
        #expect(try String(contentsOf: installer.settingsURL, encoding: .utf8) == broken)
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path) == ["settings.json"])   // 백업도 안 만듦
    }

    @Test func 심볼릭_링크면_실제_파일을_고침() throws {
        let (dir, installer) = try tempSettings(nil)
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        let real = dir.deletingLastPathComponent().appending(path: "dotfiles-settings.json")
        try Data(Self.sample.utf8).write(to: real)
        try FileManager.default.createSymbolicLink(at: installer.settingsURL, withDestinationURL: real)
        try installer.install()
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: installer.settingsURL.path) == real.path)
        #expect(installer.state() == .hooks(.connected))
    }
}
