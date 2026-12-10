import Foundation

/// 친구를 클릭했을 때 말풍선에 띄울 한마디. 클릭하기 직전의 기분에 따라, 펫마다 다른 말투로.
nonisolated enum BuddyLines {
    /// `index`번째 한마디 (같은 말이 연달아 나오지 않게 부르는 쪽에서 번호를 돌림)
    static func line(for character: any BuddyCharacter, mood: BuddyMood, heat: BuddyHeat, index: Int) -> String {
        let all = character.lines(mood: mood, heat: heat)
        guard !all.isEmpty else { return "…" }
        return all[((index % all.count) + all.count) % all.count]
    }
}
