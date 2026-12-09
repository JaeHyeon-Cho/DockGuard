import Foundation

/// 친구를 클릭했을 때 말풍선에 띄울 한마디. 클릭하기 직전의 기분에 따라 고른다.
nonisolated enum BuddyLines {
    static func lines(mood: BuddyMood, heat: BuddyHeat) -> [String] {
        switch mood {
        case .excited where heat == .blazing:
            [String(localized: "불타오른다🔥"), String(localized: "멈출 수 없어!"), String(localized: "손가락에 불났어요")]
        case .excited:
            [String(localized: "타닥타닥!"), String(localized: "같이 치는 중"), String(localized: "좋은 리듬이에요")]
        case .sleepy:
            [String(localized: "음냐… 5분만…"), String(localized: "꿈에서 타이핑 중"), String(localized: "zzz… 응?")]
        case .idle, .surprised:
            [String(localized: "냐옹?"), String(localized: "오늘도 화이팅!"), String(localized: "Dock은 내가 지킨다"),
             String(localized: "잠깐 쉬어도 돼요"), String(localized: "손가락 괜찮아요?")]
        }
    }

    /// `index`번째 한마디 (같은 말이 연달아 나오지 않게 부르는 쪽에서 번호를 돌림)
    static func line(mood: BuddyMood, heat: BuddyHeat, index: Int) -> String {
        let all = lines(mood: mood, heat: heat)
        return all[((index % all.count) + all.count) % all.count]
    }
}
