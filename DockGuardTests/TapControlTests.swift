import Testing
@testable import DockGuard

/// 이벤트 탭 상태 전환 (실제 탭 대신 Int를 핸들로 씀).
/// `#expect` 안에서는 상태를 바꾸는 호출을 할 수 없어서, 결과를 먼저 변수에 받은 뒤 확인한다.
struct TapControlTests {
    @Test func 정상_시작과_중지() throws {
        var c = TapControl<Int>()
        let g = try #require(start(&c))
        #expect(c.state == .starting)
        let attached = c.attach(7, generation: g)
        #expect(attached)
        #expect(c.state == .running)
        #expect(c.handle == 7)
        let released = c.stop()
        #expect(released == 7)          // 정리할 핸들을 돌려줌
        #expect(c.state == .stopped)
        #expect(c.handle == nil)
    }

    @Test func 시작_중이면_다시_시작하지_않음() {
        var c = TapControl<Int>()
        let first = c.beginStart()
        let second = c.beginStart()
        #expect(first != nil)
        #expect(second == nil)
    }

    @Test func 시작_중에_중지되면_만든_탭을_버림() throws {
        var c = TapControl<Int>()
        let g = try #require(start(&c))
        _ = c.stop()
        let attached = c.attach(7, generation: g)
        #expect(!attached)               // 이 탭은 버려야 함
        #expect(c.state == .stopped)
        #expect(c.handle == nil)
    }

    @Test func 끝나는_옛_스레드가_새_탭을_덮어쓰지_않음() throws {
        var c = TapControl<Int>()
        let old = try #require(start(&c))
        _ = c.attach(1, generation: old)
        _ = c.stop()
        let new = try #require(start(&c))
        _ = c.attach(2, generation: new)
        c.threadEnded(generation: old)   // 옛 스레드가 늦게 끝남
        #expect(c.state == .running)
        #expect(c.handle == 2)
        c.fail(generation: old)          // 옛 스레드의 실패 보고도 무시
        #expect(c.state == .running)
    }

    @Test func 스스로_끝나면_다시_시작할_수_있음() throws {
        var c = TapControl<Int>()
        let g = try #require(start(&c))
        _ = c.attach(1, generation: g)
        c.threadEnded(generation: g)
        #expect(c.state == .stopped)
        #expect(start(&c) != nil)
    }

    @Test func 실패는_다시_시도로만_풀림() throws {
        var c = TapControl<Int>()
        let g = try #require(start(&c))
        c.fail(generation: g)
        #expect(c.state == .failed)
        #expect(start(&c) == nil)        // 자동으로 무한 재시도하지 않음
        _ = c.stop()                     // "다시 시도" = stop 후 start
        #expect(start(&c) != nil)
    }

    @Test func 점검() throws {
        var c = TapControl<Int>()
        #expect(health(&c, alive: true) == "notRunning")   // 멈춘 탭은 점검하지 않음
        let g = try #require(start(&c))
        #expect(health(&c, alive: true) == "notRunning")   // 시작 중에도 점검하지 않음
        _ = c.attach(5, generation: g)
        #expect(health(&c, alive: true) == "alive 5")
        #expect(c.state == .running)
        #expect(health(&c, alive: false) == "dead 5")      // 무효가 된 탭 → 정리할 핸들과 함께 중지
        #expect(c.state == .stopped)
        #expect(start(&c) != nil)                          // 다음 점검에서 다시 만들 수 있음
    }

    // MARK: - 도우미

    private func start(_ c: inout TapControl<Int>) -> Int? {
        c.beginStart()
    }

    private func health(_ c: inout TapControl<Int>, alive: Bool) -> String {
        switch c.checkHealth(isAlive: { _ in alive }) {
        case .notRunning: "notRunning"
        case .alive(let h): "alive \(h)"
        case .dead(let h): "dead \(h.map(String.init) ?? "nil")"
        }
    }
}
