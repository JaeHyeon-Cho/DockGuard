import SwiftUI

/// 펫이 앞발로 두드리는 물건 (키보드·피아노·드럼·다다미…). 펫과 따로 골라 어떤 조합이든 된다.
/// 물건마다 다른 것(그림, 칠 때·빠를 때 모습, 튀는 글자, 클릭할 자리)만 정한다.
///
/// 모든 물건은 캔버스의 같은 자리(`BuddyCanvas.keyboardRect` 둘레)에 그리고,
/// 앞발은 그 윗면(`pawCenter`)에 닿는다. 그래서 어떤 펫과도 맞는다.
///
/// 새 물건 추가하기: `Props/`에 이 틀을 따르는 타입을 만들고 `BuddyProps.all`에 한 줄, 이름·글자를 xcstrings에.
nonisolated protocol BuddyProp: Sendable {
    /// 저장에 쓰는 바뀌지 않는 이름 (예: "keyboard"). 한 번 배포하면 바꾸지 않는다.
    var id: String { get }
    /// 메뉴에 보일 이름 (지역화)
    var name: String { get }

    /// 평소 모습
    func draw(in ctx: inout GraphicsContext, canvas: BuddyCanvas)
    /// 폭발(불꽃) 단계에서 위에 겹치는 그림. 두 장(`frame` 0·1)을 번갈아 보여 준다.
    func drawHot(frame: Int, in ctx: inout GraphicsContext, canvas: BuddyCanvas)
    /// 한 번 칠 때 그 앞발 아래에 잠깐 번쩍이는 그림 (키 불빛, 북 울림, 먼지)
    func drawHit(left: Bool, in ctx: inout GraphicsContext, canvas: BuddyCanvas)

    /// 클릭할 수 있는 자리들 (캔버스 좌표, 위가 0). 하나씩 눌러 다 켜면 축하 (`KeyPad`).
    func pads(canvas: BuddyCanvas) -> [CGRect]
    /// 눌러서 켜진 자리 하나의 모습 (`pads`의 `index`번째)
    func drawPadLit(_ index: Int, in ctx: inout GraphicsContext, canvas: BuddyCanvas)

    /// 칠 때 튀어 오르는 글자 후보 (세기별, 비어 있으면 안 됨). 실제로 친 글자가 아니다.
    func sparks(_ heat: BuddyHeat) -> [String]
}

nonisolated extension BuddyProp {
    /// 캔버스 좌표의 점이 가리키는 자리. 자리 안이 먼저, 아니면 물건 둘레 안에서 가장 가까운 자리. 밖이면 nil.
    func pad(at p: CGPoint, canvas: BuddyCanvas) -> Int? {
        let all = pads(canvas: canvas)
        if let i = all.firstIndex(where: { $0.contains(p) }) { return i }
        let area = all.reduce(canvas.keyboardRect) { $0.union($1) }
        guard area.contains(p) else { return nil }
        func distance(_ r: CGRect) -> CGFloat { hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY)) }
        return all.indices.min { distance(all[$0]) < distance(all[$1]) }
    }

    /// 클릭 자리 수 (캔버스 크기와 상관없음)
    var padCount: Int { pads(canvas: BuddyCanvas(size: CGSize(width: 96, height: 96))).count }

    /// 그 자리를 누르면 어느 앞발로 칠지 (가운데보다 왼쪽이면 왼발)
    func padIsLeft(_ index: Int, canvas: BuddyCanvas) -> Bool {
        pads(canvas: canvas)[index].midX < canvas.W / 2
    }
}

/// 등록된 물건 목록
nonisolated enum BuddyProps {
    /// 메뉴에 보이는 순서. 첫 번째가 기본값.
    static let all: [any BuddyProp] = [
        KeyboardProp(),
        KeyboardProp.pinkKeyboard,
        PianoProp(),
        DrumProp(),
        TatamiProp(),
        TableProp(),
    ]

    static var defaultProp: any BuddyProp { all[0] }

    /// 저장된 ID로 찾는다. 없는 ID면 기본(키보드).
    static func prop(id: String?) -> any BuddyProp {
        all.first { $0.id == id } ?? defaultProp
    }
}
