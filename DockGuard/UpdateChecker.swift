import Foundation

/// GitHub Releases에서 새 버전이 있는지 확인한다. (PLAN.md 9.3 F)
///
/// - 확인만 한다. **다운로드·설치는 하지 않는다** — 새 버전 페이지를 브라우저로 여는 것까지.
/// - 보내는 것은 일반 HTTP 요청뿐 (User-Agent에 앱 버전). 로그인·토큰 없음.
nonisolated enum UpdateChecker {
    /// 이 앱의 저장소. 포크해서 쓰면 여기만 바꾸면 된다.
    static let repository = "JaeHyeon-Cho/DockGuard"
    static var releasesPageURL: URL { URL(string: "https://github.com/\(repository)/releases")! }
    private static var latestAPIURL: URL { URL(string: "https://api.github.com/repos/\(repository)/releases/latest")! }

    enum Result: Equatable, Sendable {
        case upToDate(current: String)
        case available(version: String, page: URL)
        case failed(String)
    }

    /// GitHub API 응답 중 쓰는 필드만
    struct Release: Decodable, Equatable, Sendable {
        let tagName: String
        let htmlURL: String
        let draft: Bool
        let prerelease: Bool

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name", htmlURL = "html_url", draft, prerelease
        }
    }

    /// 지금 앱 버전 (`CFBundleShortVersionString`)
    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    // MARK: - 확인 (네트워크)

    static func check(currentVersion: String = currentVersion) async -> Result {
        var request = URLRequest(url: latestAPIURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("DockGuard/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let data: Data, response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            return .failed(String(localized: "연결할 수 없음"))
        }
        guard let http = response as? HTTPURLResponse else { return .failed(String(localized: "응답 형식 오류")) }
        switch http.statusCode {
        case 200: break
        case 404: return .failed(String(localized: "릴리스를 찾을 수 없음"))
        case 403, 429: return .failed(String(localized: "요청이 많아 잠시 뒤 다시 시도"))
        default: return .failed(String(localized: "서버 응답 \(http.statusCode)"))
        }
        return evaluate(data, currentVersion: currentVersion)
    }

    // MARK: - 해석 (순수 함수)

    /// API 응답을 해석해서 결과를 정한다.
    static func evaluate(_ data: Data, currentVersion: String) -> Result {
        guard let release = try? JSONDecoder().decode(Release.self, from: data) else {
            return .failed(String(localized: "응답 형식 오류"))
        }
        // /releases/latest는 원래 초안·사전 출시를 주지 않지만, 혹시 와도 무시한다.
        guard !release.draft, !release.prerelease else { return .upToDate(current: currentVersion) }
        guard let newer = isNewer(release.tagName, than: currentVersion) else {
            return .failed(String(localized: "버전을 읽을 수 없음 (\(release.tagName))"))
        }
        guard newer else { return .upToDate(current: currentVersion) }
        guard let page = trustedPage(release.htmlURL) else {
            return .failed(String(localized: "릴리스 주소가 이 저장소가 아님"))
        }
        return .available(version: normalized(release.tagName), page: page)
    }

    /// `latest`가 `current`보다 새 버전인지. 둘 중 하나라도 숫자 버전이 아니면 nil.
    /// `v` 접두사는 무시하고, 점으로 나눈 숫자를 차례로 비교한다 (`0.10` > `0.9`, `0.2` == `0.2.0`).
    static func isNewer(_ latest: String, than current: String) -> Bool? {
        guard let a = components(latest), let b = components(current) else { return nil }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    /// 브라우저로 열어도 되는 주소인지: 이 저장소의 GitHub 페이지(https)만 허용.
    static func trustedPage(_ string: String) -> URL? {
        guard let url = URL(string: string),
              url.scheme == "https",
              url.host == "github.com",
              url.path.hasPrefix("/\(repository)/")
        else { return nil }
        return url
    }

    static func normalized(_ tag: String) -> String {
        tag.hasPrefix("v") || tag.hasPrefix("V") ? String(tag.dropFirst()) : tag
    }

    private static func components(_ version: String) -> [Int]? {
        let parts = normalized(version.trimmingCharacters(in: .whitespaces)).split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard let n = Int(part), n >= 0 else { return nil }
            numbers.append(n)
        }
        return numbers
    }
}
