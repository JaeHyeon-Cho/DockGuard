import CoreGraphics
import Testing
@testable import DockGuard

struct DisplayLayoutTests {
    // PLAN.md 0장의 실제 배치
    let builtin = CGRect(x: 0, y: 0, width: 1728, height: 1117)
    let fiveKA = CGRect(x: -1376, y: -1440, width: 2560, height: 1440)
    let fiveKB = CGRect(x: 1184, y: -1440, width: 2560, height: 1440)
    var current: [CGRect] { [builtin, fiveKA, fiveKB] }

    @Test func 현재배치_대상은_내장() {
        let edges = DisplayLayout.blockedEdges(bounds: current, targetIndex: 0)
        #expect(edges == [
            BlockedEdge(edgeY: 0, minX: -1376, maxX: 0),
            BlockedEdge(edgeY: 0, minX: 1728, maxX: 3744),
        ])
    }

    @Test func 현재배치_대상은_5K_A() {
        let edges = DisplayLayout.blockedEdges(bounds: current, targetIndex: 1)
        #expect(edges == [
            BlockedEdge(edgeY: 1117, minX: 0, maxX: 1728),   // 내장 아래 변 전체
            BlockedEdge(edgeY: 0, minX: 1728, maxX: 3744),   // 5K B 중 내장과 안 겹치는 부분
        ])
    }

    @Test func 현재배치_대상은_5K_B() {
        let edges = DisplayLayout.blockedEdges(bounds: current, targetIndex: 2)
        #expect(edges == [
            BlockedEdge(edgeY: 1117, minX: 0, maxX: 1728),
            BlockedEdge(edgeY: 0, minX: -1376, maxX: 0),
        ])
    }

    @Test func 가로배치_같은높이() {
        let a = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let b = CGRect(x: 1920, y: 0, width: 1920, height: 1080)
        #expect(DisplayLayout.blockedEdges(bounds: [a, b], targetIndex: 0) == [
            BlockedEdge(edgeY: 1080, minX: 1920, maxX: 3840),
        ])
    }

    @Test func 가로배치_높이가_다름() {
        let a = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let b = CGRect(x: 1920, y: -200, width: 1080, height: 1920)  // 세로로 세운 모니터
        #expect(DisplayLayout.blockedEdges(bounds: [a, b], targetIndex: 0) == [
            BlockedEdge(edgeY: 1720, minX: 1920, maxX: 3000),
        ])
        #expect(DisplayLayout.blockedEdges(bounds: [a, b], targetIndex: 1) == [
            BlockedEdge(edgeY: 1080, minX: 0, maxX: 1920),
        ])
    }

    @Test func 아래_모니터가_완전히_덮으면_막지_않음() {
        let upper = CGRect(x: 100, y: -500, width: 500, height: 500)
        let lower = CGRect(x: 0, y: 0, width: 1000, height: 800)
        #expect(DisplayLayout.blockedEdges(bounds: [lower, upper], targetIndex: 0).isEmpty)
        #expect(DisplayLayout.blockedEdges(bounds: [lower, upper], targetIndex: 1) == [
            BlockedEdge(edgeY: 800, minX: 0, maxX: 1000),
        ])
    }

    @Test func 아래_모니터_두대_사이_틈은_막음() {
        let upper = CGRect(x: 0, y: -1000, width: 3000, height: 1000)
        let left = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let right = CGRect(x: 2000, y: 0, width: 1000, height: 800)
        let edges = DisplayLayout.blockedEdges(bounds: [left, upper, right], targetIndex: 0)
        #expect(edges == [
            BlockedEdge(edgeY: 0, minX: 1000, maxX: 2000),   // upper의 가운데 틈
            BlockedEdge(edgeY: 800, minX: 2000, maxX: 3000), // right 아래 변
        ])
    }

    @Test func 대상이_없으면_막지_않음() {
        #expect(DisplayLayout.blockedEdges(bounds: current, targetIndex: nil).isEmpty)
        #expect(DisplayLayout.blockedEdges(bounds: current, targetIndex: 5).isEmpty)
    }

    @Test func 모니터_한대() {
        #expect(DisplayLayout.blockedEdges(bounds: [builtin], targetIndex: 0).isEmpty)
    }

    @Test func 커서_고정_위치() {
        let edges = DisplayLayout.blockedEdges(bounds: current, targetIndex: 0)
        // 막힌 구간의 마지막 줄 → 2pt 위로 고정
        #expect(CursorGuard.clamped(CGPoint(x: -500, y: -0.5), edges: edges) == CGPoint(x: -500, y: -2))
        #expect(CursorGuard.clamped(CGPoint(x: 2000, y: -1), edges: edges) == CGPoint(x: 2000, y: -2))
        // 통로(x 0~1728)와 막힌 구간 위쪽은 그대로
        #expect(CursorGuard.clamped(CGPoint(x: 500, y: -0.5), edges: edges) == nil)
        #expect(CursorGuard.clamped(CGPoint(x: -500, y: -3), edges: edges) == nil)
        // 내장 모니터 위
        #expect(CursorGuard.clamped(CGPoint(x: 500, y: 1116), edges: edges) == nil)
    }

    // MARK: - 대상 찾기 · 메뉴 이름

    @Test func 이름이_겹치지_않으면_그대로() {
        let names = DisplayLayout.menuNames([("내장 Retina 디스플레이", builtin), ("LG A", fiveKA), ("LG B", fiveKB)])
        #expect(names == ["내장 Retina 디스플레이", "LG A", "LG B"])
    }

    @Test func 같은_이름_2대는_왼쪽_오른쪽() {
        // 목록 순서와 화면 위치가 달라도 x 좌표로 정한다
        let names = DisplayLayout.menuNames([("내장", builtin), ("LG UltraFine", fiveKB), ("LG UltraFine", fiveKA)])
        let (left, right) = (String(localized: "왼쪽"), String(localized: "오른쪽"))
        #expect(names == ["내장", "LG UltraFine (\(right))", "LG UltraFine (\(left))"])
    }

    @Test func 같은_이름_3대는_번호() {
        let a = CGRect(x: 0, y: 0, width: 100, height: 100)
        let b = CGRect(x: 100, y: 0, width: 100, height: 100)
        let c = CGRect(x: 200, y: 0, width: 100, height: 100)
        let names = DisplayLayout.menuNames([("M", c), ("M", a), ("M", b)])
        let nth = { (n: Int) in String(localized: "왼쪽에서 \(n)번째") }
        #expect(names == ["M (\(nth(3)))", "M (\(nth(1)))", "M (\(nth(2)))"])
    }

    @Test func 대상_UUID로_찾기() {
        let displays = [
            DisplayInfo(id: 1, uuid: "U-BUILTIN", name: "내장", bounds: builtin, isMain: true, isBuiltin: true),
            DisplayInfo(id: 2, uuid: "U-A", name: "A", bounds: fiveKA, isMain: false, isBuiltin: false),
        ]
        #expect(DisplayLayout.targetIndex(of: "U-A", in: displays) == 1)
        #expect(DisplayLayout.targetIndex(of: "U-MISSING", in: displays) == nil)  // 뽑힌 모니터
        #expect(DisplayLayout.targetIndex(of: nil, in: displays) == nil)
    }

    // MARK: - 모니터 조합별 대상

    private func info(_ uuid: String, main: Bool = false) -> DisplayInfo {
        DisplayInfo(id: 0, uuid: uuid, name: uuid, bounds: .zero, isMain: main, isBuiltin: false)
    }

    @Test func 조합_키는_순서와_무관() {
        #expect(DisplayLayout.configurationKey([info("B"), info("A")]) == DisplayLayout.configurationKey([info("A"), info("B")]))
        #expect(DisplayLayout.configurationKey([info("A"), info("B")]) != DisplayLayout.configurationKey([info("A")]))
    }

    @Test func 클램쉘_처음이면_주_모니터() {
        // 기본 대상(내장)이 없는 조합 → 주 모니터
        let clamshell = [info("TFG"), info("V28UE", main: true)]
        #expect(DisplayLayout.resolveTarget(saved: nil, fallback: "BUILTIN", displays: clamshell) == "V28UE")
    }

    @Test func 조합에서_고른_대상이_우선() {
        let clamshell = [info("TFG"), info("V28UE", main: true)]
        #expect(DisplayLayout.resolveTarget(saved: "TFG", fallback: "BUILTIN", displays: clamshell) == "TFG")
    }

    @Test func 덮개를_열면_기본_대상으로() {
        // 3대 조합에서 고른 적 없음 → 기본 대상(내장)이 연결돼 있으므로 내장
        let all = [info("BUILTIN", main: true), info("TFG"), info("V28UE")]
        #expect(DisplayLayout.resolveTarget(saved: nil, fallback: "BUILTIN", displays: all) == "BUILTIN")
    }

    @Test func 저장된_대상이_빠졌으면_다음_후보() {
        let all = [info("BUILTIN"), info("V28UE", main: true)]
        #expect(DisplayLayout.resolveTarget(saved: "TFG", fallback: "BUILTIN", displays: all) == "BUILTIN")
        #expect(DisplayLayout.resolveTarget(saved: "TFG", fallback: "GONE", displays: all) == "V28UE")
        #expect(DisplayLayout.resolveTarget(saved: nil, fallback: nil, displays: []) == nil)
    }

    @Test func 여백을_바꾸면_고정_위치도_바뀜() {
        let edges = DisplayLayout.blockedEdges(bounds: current, targetIndex: 0)
        #expect(CursorGuard.clamped(CGPoint(x: -500, y: -0.5), edges: edges, margin: 3) == CGPoint(x: -500, y: -4))
        #expect(CursorGuard.clamped(CGPoint(x: -500, y: -3), edges: edges, margin: 3) == CGPoint(x: -500, y: -4))
        #expect(CursorGuard.clamped(CGPoint(x: -500, y: -5), edges: edges, margin: 3) == nil)
        // 여백 0: 마지막 줄만 막음
        #expect(CursorGuard.clamped(CGPoint(x: -500, y: -0.5), edges: edges, margin: 0) == CGPoint(x: -500, y: -1))
    }

    // MARK: - Dock 위치

    @Test func Dock_위치_해석() {
        #expect(DockSettings.parseOrientation("bottom") == .bottom)
        #expect(DockSettings.parseOrientation("left") == .left)
        #expect(DockSettings.parseOrientation("right") == .right)
        // 값이 없거나 모르는 값이면 기본값(아래)
        #expect(DockSettings.parseOrientation(nil) == .bottom)
        #expect(DockSettings.parseOrientation("top") == .bottom)
        #expect(DockSettings.parseOrientation(1) == .bottom)
    }

    @Test func 아래일_때만_막기가_필요() {
        #expect(DockOrientation.bottom.movesBetweenDisplays)
        #expect(!DockOrientation.left.movesBetweenDisplays)
        #expect(!DockOrientation.right.movesBetweenDisplays)
    }

    // MARK: - Dock 위치 찾기

    @Test func Dock_창이_덮는_모니터() {
        // 실제로 본 값: Dock 창이 내장 모니터 전체와 같은 크기
        #expect(DockLocator.displayIndex(containing: [builtin], in: current) == 0)
        #expect(DockLocator.displayIndex(containing: [fiveKB], in: current) == 2)
        // 아래쪽 띠 모양 창이어도 그 모니터
        let strip = CGRect(x: -1000, y: -80, width: 1500, height: 80)
        #expect(DockLocator.displayIndex(containing: [strip], in: current) == 1)
        // 창이 없거나, 어느 모니터와도 절반 이상 겹치지 않으면 모름
        #expect(DockLocator.displayIndex(containing: [], in: current) == nil)
        #expect(DockLocator.displayIndex(containing: [CGRect(x: 9000, y: 9000, width: 10, height: 10)], in: current) == nil)
    }
}
