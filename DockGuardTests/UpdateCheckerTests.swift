import Foundation
import Testing
@testable import DockGuard

/// 새 버전 알림 — 네트워크 없이 해석 로직만 확인한다.
struct UpdateCheckerTests {
    @Test(arguments: [
        ("v0.2", "0.1.1", true),
        ("0.1.2", "0.1.1", true),
        ("v0.10", "0.9", true),       // 문자열 비교가 아니라 숫자 비교
        ("v1.0", "0.99.9", true),
        ("v0.1.1", "0.1.1", false),   // 같음
        ("v0.2", "0.2.0", false),     // 끝의 0은 같은 버전
        ("v0.1", "0.1.1", false),     // 더 오래됨
    ])
    func 버전_비교(latest: String, current: String, expected: Bool) {
        #expect(UpdateChecker.isNewer(latest, than: current) == expected)
    }

    @Test(arguments: ["", "v", "latest", "v1.0-beta", "1..2", "v-1"])
    func 숫자가_아닌_버전은_모름(tag: String) {
        #expect(UpdateChecker.isNewer(tag, than: "0.1.1") == nil)
    }

    @Test func 주소는_이_저장소의_GitHub_페이지만() {
        let repo = UpdateChecker.repository
        #expect(UpdateChecker.trustedPage("https://github.com/\(repo)/releases/tag/v0.2") != nil)
        #expect(UpdateChecker.trustedPage("http://github.com/\(repo)/releases/tag/v0.2") == nil)        // https 아님
        #expect(UpdateChecker.trustedPage("https://github.com/someone/else/releases/tag/v0.2") == nil)  // 다른 저장소
        #expect(UpdateChecker.trustedPage("https://evil.example/\(repo)/releases") == nil)              // 다른 호스트
        #expect(UpdateChecker.trustedPage("https://github.com.evil.example/\(repo)/") == nil)
        #expect(UpdateChecker.trustedPage("https://github.com/\(repo)DockGuardFake/") == nil)          // 이름이 앞부분만 같음
    }

    // MARK: - API 응답 해석

    private func response(tag: String, url: String? = nil, draft: Bool = false, prerelease: Bool = false) -> Data {
        let page = url ?? "https://github.com/\(UpdateChecker.repository)/releases/tag/\(tag)"
        let json: [String: Any] = [
            "tag_name": tag, "html_url": page, "draft": draft, "prerelease": prerelease,
            "name": "DockGuard \(tag)", "assets": [],   // 쓰지 않는 필드가 있어도 됨
        ]
        return try! JSONSerialization.data(withJSONObject: json)
    }

    @Test func 새_버전이_있음() {
        let r = UpdateChecker.evaluate(response(tag: "v0.2"), currentVersion: "0.1.1")
        let page = URL(string: "https://github.com/\(UpdateChecker.repository)/releases/tag/v0.2")!
        #expect(r == .available(version: "0.2", page: page))
    }

    @Test func 최신_버전() {
        #expect(UpdateChecker.evaluate(response(tag: "v0.1.1"), currentVersion: "0.1.1") == .upToDate(current: "0.1.1"))
    }

    @Test func 초안과_사전_출시는_무시() {
        #expect(UpdateChecker.evaluate(response(tag: "v0.9", draft: true), currentVersion: "0.1.1") == .upToDate(current: "0.1.1"))
        #expect(UpdateChecker.evaluate(response(tag: "v0.9", prerelease: true), currentVersion: "0.1.1") == .upToDate(current: "0.1.1"))
    }

    @Test func 다른_저장소_주소면_열지_않음() {
        let r = UpdateChecker.evaluate(response(tag: "v0.2", url: "https://github.com/someone/else/releases/tag/v0.2"), currentVersion: "0.1.1")
        guard case .failed = r else { Issue.record("실패여야 함: \(r)"); return }
    }

    @Test func 이상한_응답() {
        for data in [Data("not json".utf8), Data("{}".utf8), Data(#"{"tag_name": 1}"#.utf8)] {
            guard case .failed = UpdateChecker.evaluate(data, currentVersion: "0.1.1") else {
                Issue.record("실패여야 함"); return
            }
        }
        guard case .failed = UpdateChecker.evaluate(response(tag: "nightly"), currentVersion: "0.1.1") else {
            Issue.record("숫자가 아닌 태그는 실패"); return
        }
    }
}
