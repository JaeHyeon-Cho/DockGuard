import CoreGraphics
import Testing
@testable import DockGuard

/// Dock 친구 자리 계산 (Cocoa 좌표). 실제 내장 모니터 값: frame (0,0,1728,1117), visibleFrame y 55부터 (Dock 높이 55).
struct BuddyPlacementTests {
    let screen = CGRect(x: 0, y: 0, width: 1728, height: 1117)
    let visible = CGRect(x: 0, y: 55, width: 1728, height: 1029)   // 위 33은 메뉴 막대
    let size = CGSize(width: 72, height: 72)
    let m = BuddyPlacement.margin

    @Test func CG_좌표를_Cocoa_좌표로() {
        // 주 화면 높이 1117에서, CG로 맨 아래 55pt 띠 → Cocoa에서는 y 0부터
        let bar = BuddyPlacement.cocoaRect(fromCG: CGRect(x: 500, y: 1062, width: 700, height: 55), primaryHeight: 1117)
        #expect(bar == CGRect(x: 500, y: 0, width: 700, height: 55))
    }

    @Test func Dock_막대_오른쪽_바닥() {
        let bar = CGRect(x: 500, y: 0, width: 700, height: 55)
        let f = BuddyPlacement.frame(screen: screen, visible: visible, dockBar: bar, orientation: .bottom, corner: .right, size: size)
        #expect(f == CGRect(x: 1200 + m, y: 0, width: 72, height: 72))
    }

    @Test func Dock_막대_왼쪽_바닥() {
        let bar = CGRect(x: 500, y: 0, width: 700, height: 55)
        let f = BuddyPlacement.frame(screen: screen, visible: visible, dockBar: bar, orientation: .bottom, corner: .left, size: size)
        #expect(f == CGRect(x: 500 - m - 72, y: 0, width: 72, height: 72))
    }

    @Test func Dock이_구석까지_닿으면_Dock_위() {
        let wide = CGRect(x: 20, y: 0, width: 1700, height: 55)
        let right = BuddyPlacement.frame(screen: screen, visible: visible, dockBar: wide, orientation: .bottom, corner: .right, size: size)
        #expect(right == CGRect(x: 1720 - 72 - m, y: 55, width: 72, height: 72))
        let left = BuddyPlacement.frame(screen: screen, visible: visible, dockBar: wide, orientation: .bottom, corner: .left, size: size)
        #expect(left == CGRect(x: 20 + m, y: 55, width: 72, height: 72))
    }

    @Test func Dock_막대를_모르면_구석_Dock_높이_위() {
        let f = BuddyPlacement.frame(screen: screen, visible: visible, dockBar: nil, orientation: .bottom, corner: .right, size: size)
        #expect(f == CGRect(x: 1728 - 72 - m, y: 55, width: 72, height: 72))
    }

    @Test func 자동_숨김이면_바닥() {
        let noDock = CGRect(x: 0, y: 0, width: 1728, height: 1084)   // 아래 여백 없음
        let f = BuddyPlacement.frame(screen: screen, visible: noDock, dockBar: nil, orientation: .bottom, corner: .right, size: size)
        #expect(f.minY == 0)
    }

    @Test func 다른_화면의_Dock_막대는_무시() {
        let elsewhere = CGRect(x: 3000, y: 1200, width: 700, height: 55)
        let f = BuddyPlacement.frame(screen: screen, visible: visible, dockBar: elsewhere, orientation: .bottom, corner: .right, size: size)
        #expect(f == CGRect(x: 1728 - 72 - m, y: 55, width: 72, height: 72))
    }

    @Test func 옆_Dock이_같은_구석이면_안쪽으로() {
        let rightDock = CGRect(x: 0, y: 0, width: 1660, height: 1084)   // 오른쪽 68pt가 Dock
        let f = BuddyPlacement.frame(screen: screen, visible: rightDock, dockBar: nil, orientation: .right, corner: .right, size: size)
        #expect(f == CGRect(x: 1728 - 72 - m - 68, y: 0, width: 72, height: 72))
        let leftCorner = BuddyPlacement.frame(screen: screen, visible: rightDock, dockBar: nil, orientation: .right, corner: .left, size: size)
        #expect(leftCorner == CGRect(x: m, y: 0, width: 72, height: 72))
    }

    @Test func 화면_밖으로_나가지_않음() {
        // 화면 오른쪽 끝을 넘는 Dock 막대 정보가 와도 화면 안
        let odd = CGRect(x: 1700, y: 0, width: 100, height: 55)
        let f = BuddyPlacement.frame(screen: screen, visible: visible, dockBar: odd, orientation: .bottom, corner: .right, size: size)
        #expect(screen.contains(f))
    }

    @Test func 위쪽_화면에서도_그_화면_기준() {
        // 내장 위에 있는 외장 모니터 (Cocoa 좌표에서 y가 더 큼)
        let upper = CGRect(x: 902, y: 1117, width: 2560, height: 1440)
        let f = BuddyPlacement.frame(screen: upper, visible: upper, dockBar: nil, orientation: .bottom, corner: .right, size: size)
        #expect(f == CGRect(x: 902 + 2560 - 72 - m, y: 1117, width: 72, height: 72))
    }

    // MARK: - 드래그해 놓은 자리

    let upper = CGRect(x: 902, y: 1117, width: 2560, height: 1440)

    @Test func 화면_안이면_그대로() {
        let r = CGRect(x: 300, y: 400, width: 96, height: 96)
        #expect(BuddyPlacement.fitted(r, into: [screen, upper]) == r)
    }

    @Test func 걸쳐_있으면_많이_겹친_화면_안으로() {
        // 내장 화면 오른쪽 끝에 조금 걸침 → 내장 안으로
        let r = CGRect(x: 1700, y: 300, width: 96, height: 96)
        #expect(BuddyPlacement.fitted(r, into: [screen, upper]) == CGRect(x: 1728 - 96, y: 300, width: 96, height: 96))
    }

    @Test func 어디에도_없으면_가까운_화면으로() {
        // 화면 사이 빈 곳(내장 왼쪽 아래 바깥)
        let r = CGRect(x: -500, y: -300, width: 96, height: 96)
        #expect(BuddyPlacement.fitted(r, into: [screen, upper]) == CGRect(x: 0, y: 0, width: 96, height: 96))
    }

    @Test func 화면이_없으면_nil() {
        #expect(BuddyPlacement.fitted(CGRect(x: 0, y: 0, width: 96, height: 96), into: []) == nil)
    }

    // MARK: - 전체 화면 감지

    @Test func 전체_화면_판단() {
        typealias W = FullScreenDetector.Window
        let builtinCG = CGRect(x: 0, y: 0, width: 1728, height: 1117)
        let me: pid_t = 100
        let full = W(bounds: builtinCG, layer: 0, alpha: 1, pid: 200)
        let zoomed = W(bounds: CGRect(x: 0, y: 33, width: 1728, height: 1029), layer: 0, alpha: 1, pid: 200)  // 크게 키운 창
        let dockLayer = W(bounds: builtinCG, layer: 20, alpha: 1, pid: 300)                                   // Dock 레벨 창
        let mine = W(bounds: builtinCG, layer: 0, alpha: 1, pid: me)
        let invisible = W(bounds: builtinCG, layer: 0, alpha: 0, pid: 200)
        let otherScreen = W(bounds: CGRect(x: 902, y: -1440, width: 2560, height: 1440), layer: 0, alpha: 1, pid: 200)

        #expect(FullScreenDetector.isFullScreen([full], on: builtinCG, ownPID: me))
        #expect(!FullScreenDetector.isFullScreen([zoomed, dockLayer, mine, invisible, otherScreen], on: builtinCG, ownPID: me))
        #expect(FullScreenDetector.isFullScreen([otherScreen], on: otherScreen.bounds, ownPID: me))
        #expect(!FullScreenDetector.isFullScreen([], on: builtinCG, ownPID: me))
    }
}
