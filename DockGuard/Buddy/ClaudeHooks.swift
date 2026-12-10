import Foundation

/// Claude Code 설정(`~/.claude/settings.json`)에 DockGuard 훅을 넣고 빼기 (PLAN.md 14).
///
/// 원칙
/// - `hooks` 밖은 한 글자도 바꾸지 않는다: 파일 글자에서 `hooks` 값 자리만 찾아 바꿔 끼운다.
/// - 이미 있는 훅은 그대로 두고 DockGuard 항목(`dockguard://buddy/`를 부르는 명령)만 더하고 뺀다.
/// - 읽지 못하는 파일(JSON이 아님 등)은 건드리지 않는다. 쓰기 전에는 같은 폴더에 백업한다.
nonisolated enum ClaudeHooks {
    /// (이벤트, matcher, 보낼 신호) — Claude Code 공식 문서 hooks.md로 확인 (PLAN.md 13)
    static let entries: [(event: String, matcher: String?, signal: BuddySignal)] = [
        ("UserPromptSubmit", nil, .working),
        ("Stop", nil, .done),
        ("Notification", "permission_prompt", .attention),
    ]

    /// `open -g`: 앱을 앞으로 띄우지 않음 · 출력 없음: 대화에 섞이지 않음 · `|| true`: DockGuard가 없어도 막지 않음
    static func command(_ signal: BuddySignal) -> String {
        "open -g \"\(signal.url.absoluteString)\" >/dev/null 2>&1 || true"
    }

    static func handler(_ signal: BuddySignal) -> [String: Any] {
        ["type": "command", "command": command(signal), "async": true]
    }

    static func group(_ entry: (event: String, matcher: String?, signal: BuddySignal)) -> [String: Any] {
        var g: [String: Any] = ["hooks": [handler(entry.signal)]]
        if let matcher = entry.matcher { g["matcher"] = matcher }
        return g
    }

    /// DockGuard가 넣은 훅인지 (사용자가 손으로 넣은 것도 같은 주소를 부르면 우리 것으로 봄)
    static func isOurs(_ handler: Any) -> Bool {
        ((handler as? [String: Any])?["command"] as? String)?.contains("\(BuddySignal.scheme)://\(BuddySignal.host)/") == true
    }

    enum Status: Equatable, Sendable {
        /// 세 가지 모두 있음
        case connected
        /// 일부만 있음 (다시 연결하면 채움)
        case partial
        case notConnected
    }

    static func status(of hooks: Any?) -> Status {
        let hooks = hooks as? [String: Any] ?? [:]
        let found = entries.filter { entry in
            groups(hooks[entry.event]).contains { g in
                handlers(g).contains { isOurs($0) && (($0 as? [String: Any])?["command"] as? String)?.contains("/\(entry.signal.rawValue)\"") == true }
            }
        }.count
        return found == entries.count ? .connected : found == 0 ? .notConnected : .partial
    }

    /// 우리 훅을 모두 빼고(낡은 것 정리) 새로 넣는다. 다른 훅은 그대로.
    static func adding(to hooks: Any?) -> [String: Any] {
        var result = removing(from: hooks) ?? [:]
        for entry in entries {
            result[entry.event] = groups(result[entry.event]) + [group(entry)]
        }
        return result
    }

    /// 우리 훅만 뺀다. 비게 된 그룹·이벤트는 지우고, `hooks`가 통째로 비면 nil.
    static func removing(from hooks: Any?) -> [String: Any]? {
        guard var result = hooks as? [String: Any] else { return nil }
        for (event, value) in result {
            guard let list = value as? [Any] else { continue }
            let cleaned: [Any] = list.compactMap { g in
                guard var g = g as? [String: Any], let hs = g["hooks"] as? [Any] else { return g }
                let kept = hs.filter { !isOurs($0) }
                if kept.isEmpty, !hs.isEmpty { return nil }
                g["hooks"] = kept
                return g
            }
            if cleaned.isEmpty, !list.isEmpty { result[event] = nil } else { result[event] = cleaned }
        }
        return result.isEmpty ? nil : result
    }

    private static func groups(_ value: Any?) -> [Any] { value as? [Any] ?? [] }
    private static func handlers(_ group: Any) -> [Any] { (group as? [String: Any])?["hooks"] as? [Any] ?? [] }
}

// MARK: - JSON 글자에서 맨 바깥 키 하나의 값만 바꿔 끼우기

/// 맨 바깥 객체의 키 하나만 바꾸고 나머지 글자(순서·들여쓰기·줄바꿈)는 그대로 둔다.
nonisolated enum JSONTopLevelEditor {
    enum EditError: Error, Equatable { case notAnObject, malformed }

    /// - Parameter value: 새 값 (nil이면 키를 지움)
    static func setting(_ key: String, to value: Any?, in text: String) throws -> String {
        let bytes = Array(text.utf8)
        let members = try scan(bytes)
        let indent = members.first.map { lineIndent(bytes, before: $0.keyStart) } ?? "  "
        let valueText: String? = try value.map { try encode($0, indent: indent) }

        var out = bytes
        if let index = members.firstIndex(where: { $0.key == key }) {
            let m = members[index]
            if let valueText {
                out.replaceSubrange(m.valueStart..<m.valueEnd, with: Array(valueText.utf8))
            } else if index + 1 < members.count {
                out.removeSubrange(m.keyStart..<members[index + 1].keyStart)   // 뒤 쉼표와 함께
            } else if index > 0 {
                out.removeSubrange(members[index - 1].valueEnd..<m.valueEnd)   // 앞 쉼표와 함께
            } else {
                out.removeSubrange(lineStart(bytes, of: m.keyStart)..<m.valueEnd)   // 하나뿐
            }
        } else if let valueText {
            let member = "\"\(key)\": \(valueText)"
            if let last = members.last {
                out.insert(contentsOf: Array(",\n\(indent)\(member)".utf8), at: last.valueEnd)
            } else {
                let open = bytes.firstIndex(of: UInt8(ascii: "{"))!
                out.insert(contentsOf: Array("\n\(indent)\(member)\n".utf8), at: open + 1)
            }
        }
        return String(decoding: out, as: UTF8.self)
    }

    private struct Member { var key: String; var keyStart: Int; var valueStart: Int; var valueEnd: Int }

    /// 맨 바깥 객체의 멤버 자리들
    private static func scan(_ b: [UInt8]) throws -> [Member] {
        var i = 0
        func skipSpace() { while i < b.count, [0x20, 0x09, 0x0A, 0x0D].contains(b[i]) { i += 1 } }
        func skipString() throws {
            guard i < b.count, b[i] == UInt8(ascii: "\"") else { throw EditError.malformed }
            i += 1
            while i < b.count {
                if b[i] == UInt8(ascii: "\\") { i += 2; continue }
                if b[i] == UInt8(ascii: "\"") { i += 1; return }
                i += 1
            }
            throw EditError.malformed
        }
        func skipValue() throws {
            guard i < b.count else { throw EditError.malformed }
            switch b[i] {
            case UInt8(ascii: "\""): try skipString()
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                var depth = 0
                while i < b.count {
                    switch b[i] {
                    case UInt8(ascii: "\""): try skipString(); continue
                    case UInt8(ascii: "{"), UInt8(ascii: "["): depth += 1
                    case UInt8(ascii: "}"), UInt8(ascii: "]"):
                        depth -= 1
                        if depth == 0 { i += 1; return }
                    default: break
                    }
                    i += 1
                }
                throw EditError.malformed
            default:   // 숫자·true·false·null
                let start = i
                while i < b.count, ![UInt8(ascii: ","), UInt8(ascii: "}"), UInt8(ascii: "]"), 0x20, 0x09, 0x0A, 0x0D].contains(b[i]) { i += 1 }
                if i == start { throw EditError.malformed }
            }
        }

        skipSpace()
        guard i < b.count, b[i] == UInt8(ascii: "{") else { throw EditError.notAnObject }
        i += 1
        var members: [Member] = []
        skipSpace()
        if i < b.count, b[i] == UInt8(ascii: "}") { return members }
        while true {
            skipSpace()
            let keyStart = i
            try skipString()
            guard let key = try JSONSerialization.jsonObject(with: Data(b[keyStart..<i]), options: .fragmentsAllowed) as? String
            else { throw EditError.malformed }
            skipSpace()
            guard i < b.count, b[i] == UInt8(ascii: ":") else { throw EditError.malformed }
            i += 1
            skipSpace()
            let valueStart = i
            try skipValue()
            members.append(Member(key: key, keyStart: keyStart, valueStart: valueStart, valueEnd: i))
            skipSpace()
            guard i < b.count else { throw EditError.malformed }
            if b[i] == UInt8(ascii: ",") { i += 1; continue }
            if b[i] == UInt8(ascii: "}") { break }
            throw EditError.malformed
        }
        i += 1
        skipSpace()
        guard i == b.count else { throw EditError.malformed }
        return members
    }

    private static func lineStart(_ b: [UInt8], of index: Int) -> Int {
        var j = index
        while j > 0, b[j - 1] != 0x0A { j -= 1 }
        // 그 줄 앞의 줄바꿈까지 지워서 빈 줄이 남지 않게
        return j > 0 ? j - 1 : j
    }

    private static func lineIndent(_ b: [UInt8], before index: Int) -> String {
        var j = index
        while j > 0, b[j - 1] == 0x20 || b[j - 1] == 0x09 { j -= 1 }
        guard j == 0 || b[j - 1] == 0x0A else { return "  " }   // 한 줄짜리 JSON
        return String(decoding: b[j..<index], as: UTF8.self)
    }

    /// 들여쓰기 2칸 JSON으로 쓰고, 둘째 줄부터 멤버 들여쓰기만큼 민다.
    private static func encode(_ value: Any, indent: String) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .enumerated()
            .map { $0.offset == 0 ? String($0.element) : indent + $0.element }
            .joined(separator: "\n")
    }
}

// MARK: - 파일 읽고 쓰기

nonisolated struct ClaudeHookInstaller: Sendable {
    enum InstallError: LocalizedError, Equatable {
        case noClaudeFolder
        case unreadable
        case verifyFailed

        var errorDescription: String? {
            switch self {
            case .noClaudeFolder: String(localized: "Claude Code 설정 폴더(~/.claude)가 없어요. Claude Code를 설치하고 한 번 실행해 주세요.")
            case .unreadable: String(localized: "Claude Code 설정 파일이 올바른 JSON이 아니라서 건드리지 않았어요.")
            case .verifyFailed: String(localized: "바꾼 결과를 확인하지 못해서 저장하지 않았어요.")
            }
        }
    }

    /// 지금 상태 (메뉴 표시용)
    enum State: Equatable, Sendable {
        case noClaude
        case unreadable
        case hooks(ClaudeHooks.Status)
    }

    var settingsURL: URL

    static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/settings.json")
    }

    /// 심볼릭 링크(예: dotfiles)면 실제 파일을 고친다.
    private var realURL: URL { settingsURL.resolvingSymlinksInPath() }

    func state() -> State {
        guard FileManager.default.fileExists(atPath: settingsURL.deletingLastPathComponent().path) else { return .noClaude }
        guard let text = try? read() else { return .unreadable }
        guard let object = parse(text) else { return .unreadable }
        return .hooks(ClaudeHooks.status(of: object["hooks"]))
    }

    /// 연결: 우리 훅을 넣는다. 바꾼 게 있으면 백업 파일 경로를 돌려준다.
    @discardableResult
    func install(now: Date = Date()) throws -> URL? {
        try edit(now: now) { ClaudeHooks.adding(to: $0) }
    }

    /// 연결 끊기: 우리 훅만 뺀다.
    @discardableResult
    func uninstall(now: Date = Date()) throws -> URL? {
        try edit(now: now) { ClaudeHooks.removing(from: $0) }
    }

    private func edit(now: Date, _ change: (Any?) -> [String: Any]?) throws -> URL? {
        guard FileManager.default.fileExists(atPath: settingsURL.deletingLastPathComponent().path) else { throw InstallError.noClaudeFolder }
        let exists = FileManager.default.fileExists(atPath: realURL.path)
        let original = exists ? try read() : "{}\n"
        guard let before = parse(original) else { throw InstallError.unreadable }

        let newHooks = change(before["hooks"])
        let updated = try JSONTopLevelEditor.setting("hooks", to: newHooks, in: original)

        // 확인: 올바른 JSON이고, hooks 밖은 그대로이고, hooks는 의도한 대로
        guard let after = parse(updated) else { throw InstallError.verifyFailed }
        var beforeRest = before, afterRest = after
        beforeRest["hooks"] = nil; afterRest["hooks"] = nil
        guard NSDictionary(dictionary: beforeRest).isEqual(to: afterRest),
              (after["hooks"] as? NSDictionary)?.isEqual(to: newHooks ?? [:]) ?? (newHooks == nil)
        else { throw InstallError.verifyFailed }

        guard updated != original else { return nil }
        var backup: URL?
        if exists {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyyMMdd-HHmmss"
            formatter.locale = Locale(identifier: "en_US_POSIX")
            // 같은 초에 두 번 바꿔도 앞 백업을 덮어쓰지 않게 -2, -3 …
            let base = "\(realURL.lastPathComponent).bak-dockguard-\(formatter.string(from: now))"
            let folder = realURL.deletingLastPathComponent()
            var url = folder.appending(path: base)
            var n = 2
            while FileManager.default.fileExists(atPath: url.path) {
                url = folder.appending(path: "\(base)-\(n)")
                n += 1
            }
            try FileManager.default.copyItem(at: realURL, to: url)
            backup = url
        }
        let attributes = exists ? try? FileManager.default.attributesOfItem(atPath: realURL.path) : nil
        try Data(updated.utf8).write(to: realURL, options: .atomic)
        if let permissions = attributes?[.posixPermissions] {
            try? FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: realURL.path)
        }
        return backup
    }

    private func read() throws -> String {
        guard FileManager.default.fileExists(atPath: realURL.path) else { return "{}\n" }
        return try String(contentsOf: realURL, encoding: .utf8)
    }

    private func parse(_ text: String) -> [String: Any]? {
        try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
    }
}
