import SwiftUI

/// Dock 친구 펫 하나. 펫마다 다른 것(머리·앞발 그림, 말투, 체형 치수)만 정한다.
/// 키보드·불꽃·키 불빛·속도선, 기분·세기 판단, 자리 잡기, 드래그는 모든 펫이 함께 쓴다.
///
/// 새 펫 추가하기 (CLAUDE.md "Dock 친구 펫 추가" 참고):
/// 1. `Characters/` 폴더에 이 틀을 따르는 타입을 만든다 (`CatBuddy`를 본보기로).
/// 2. `BuddyCharacters.all`에 한 줄 넣는다.
/// 3. 이름·말풍선 문구를 `Localizable.xcstrings`에 한·영으로 넣는다.
/// 펫이 둘 이상이 되면 설정 ▸ Dock 친구 ▸ 종류 메뉴가 저절로 나타난다.
nonisolated protocol BuddyCharacter: Sendable {
    /// 저장에 쓰는 바뀌지 않는 이름 (예: "cat"). 한 번 배포하면 바꾸지 않는다.
    var id: String { get }
    /// 메뉴에 보일 이름 (지역화)
    var name: String { get }
    /// 움직임에 쓰는 치수 (96pt 캔버스 기준 단위)
    var geometry: BuddyGeometry { get }

    /// 머리(얼굴·귀·땀방울·z 등). 키보드 뒤에서 상체만 보이게 그린다.
    func drawHead(_ face: BuddyFace, in ctx: inout GraphicsContext, canvas: BuddyCanvas)
    /// 앞발 하나. **키보드에 닿은 위치**로 그린다 (들 때는 화면 쪽에서 `geometry.pawLift`만큼 올린다).
    func drawPaw(left: Bool, in ctx: inout GraphicsContext, canvas: BuddyCanvas)
    /// 클릭했을 때 말풍선 한마디 후보 (클릭 직전 기분·세기별, 비어 있으면 안 됨)
    func lines(mood: BuddyMood, heat: BuddyHeat) -> [String]
    /// AI 에이전트 신호를 받았을 때 한마디 (`working`은 말 없이 생각 중 표시만). 기본 문구가 있어 펫마다 바꿀 때만 만든다.
    func agentLine(_ signal: BuddySignal) -> String?
    /// 키캡 뽁뽁이를 다 눌렀을 때 한마디. 기본 문구가 있다.
    var keyPadCompletedLine: String { get }
    /// 키우기(밥·똥·배고픔) 한마디 후보 (PLAN.md 18, 비어 있으면 안 됨). 기본 문구가 있다.
    func nurtureLines(_ event: BuddyNurtureEvent) -> [String]
}

nonisolated extension BuddyCharacter {
    func agentLine(_ signal: BuddySignal) -> String? {
        switch signal {
        case .working: nil
        case .done: String(localized: "다 됐어요!")
        case .attention: String(localized: "확인해 주세요!")
        }
    }

    var keyPadCompletedLine: String { String(localized: "다 눌렀다! 🎉") }

    func nurtureLines(_ event: BuddyNurtureEvent) -> [String] {
        switch event {
        case .fed: [String(localized: "냠냠! 고마워요")]
        case .cleaned: [String(localized: "깨끗해졌다!")]
        case .noFood: [String(localized: "밥그릇이 비었어요")]
        case .peckish: [String(localized: "출출한데…")]
        case .starving: [String(localized: "배고파요…"), String(localized: "밥 주세요…")]
        case .messy: [String(localized: "여기 좀 치워 줘요")]
        }
    }
}

/// 펫 체형에 따른 치수 (96pt 캔버스 기준 단위)
nonisolated struct BuddyGeometry: Sendable, Equatable {
    /// 앞발이 가운데에서 좌우로 떨어진 거리
    var pawX: CGFloat = 17
    /// 앞발을 들 때 올리는 높이
    var pawLift: CGFloat = 11
    /// 튀는 글자가 시작하는 자리 (가운데에서 좌우로, 아래에서 위로)
    var sparkX: CGFloat = 36
    var sparkY: CGFloat = 32
}

/// 등록된 펫 목록
nonisolated enum BuddyCharacters {
    /// 메뉴에 보이는 순서. 첫 번째가 기본값.
    static let all: [any BuddyCharacter] = [
        CatBuddy(),
        CapybaraBuddy(),
        GuineaPigBuddy(),
    ]

    static var defaultCharacter: any BuddyCharacter { all[0] }

    /// 저장된 ID로 펫을 찾는다. 없는 ID(지운 펫, 더 새 버전에서 저장한 값 등)면 기본 펫.
    static func character(id: String?) -> any BuddyCharacter {
        all.first { $0.id == id } ?? defaultCharacter
    }

    /// 고를 펫이 둘 이상일 때만 종류 메뉴를 보인다.
    static var isSelectable: Bool { all.count > 1 }
}

/// 그림 그리는 캔버스. 96pt 기준 단위 `u`로 그려서 크기를 바꿔도 비율이 같다.
/// 모든 펫이 함께 쓰는 키보드 자리와 색도 여기에 있다.
nonisolated struct BuddyCanvas: Sendable {
    let W: CGFloat, H: CGFloat, u: CGFloat

    init(size: CGSize) {
        W = size.width; H = size.height; u = size.width / 96
    }

    static let ink = Color(red: 0.22, green: 0.15, blue: 0.12)
    static let board = Color(red: 0.24, green: 0.26, blue: 0.32)
    static let keycap = Color(red: 0.88, green: 0.90, blue: 0.95)
    static let lit = Color(red: 1, green: 0.85, blue: 0.4)
    static let hot = Color(red: 1.0, green: 0.42, blue: 0.18)

    /// 키보드 자리 (모든 펫 공통)
    var keyboardRect: CGRect { CGRect(x: 8 * u, y: H - 26 * u, width: 80 * u, height: 20 * u) }

    /// 키가 놓이는 안쪽 (키보드 가장자리에서 가로 4u, 세로 3u 안)
    private var keyArea: CGRect { keyboardRect.insetBy(dx: 4 * u, dy: 3 * u) }
    /// 키 한 칸의 간격(키 + 틈)
    private var keyPitch: CGSize { CGSize(width: keyArea.width / CGFloat(KeyPad.cols), height: keyArea.height / CGFloat(KeyPad.rows)) }
    private var keyGap: CGFloat { 1.6 * u }

    /// 키 하나의 자리 (`KeyPad.cols`열 `KeyPad.rows`줄, 2026-12-10 사용자 요청으로 8×3 → 5×2로 줄이고 키를 키움)
    func keyRect(row: Int, col: Int) -> CGRect {
        CGRect(x: keyArea.minX + CGFloat(col) * keyPitch.width, y: keyArea.minY + CGFloat(row) * keyPitch.height,
               width: keyPitch.width - keyGap, height: keyPitch.height - keyGap)
    }

    /// 캔버스 좌표(위가 0)의 점이 가리키는 키. 키 사이 틈은 가까운 키로, 키보드 밖이면 nil.
    func key(at p: CGPoint) -> (row: Int, col: Int)? {
        let kb = keyboardRect
        guard kb.contains(p) else { return nil }
        // 키 한 칸(키 + 오른쪽·아래 틈)을 틈의 절반만큼 당겨서, 틈을 누르면 가까운 키가 되게
        let col = Int(((p.x - keyArea.minX + keyGap / 2) / keyPitch.width).rounded(.down))
        let row = Int(((p.y - keyArea.minY + keyGap / 2) / keyPitch.height).rounded(.down))
        return (min(max(row, 0), KeyPad.rows - 1), min(max(col, 0), KeyPad.cols - 1))
    }

    /// 키보드에 닿은 앞발의 가운데 (펫 치수 기준)
    func pawCenter(left: Bool, geometry: BuddyGeometry) -> CGPoint {
        CGPoint(x: W / 2 + (left ? -1 : 1) * geometry.pawX * u, y: keyboardRect.minY - 2 * u)
    }
}
