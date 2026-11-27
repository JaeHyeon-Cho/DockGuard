import CoreGraphics
import Foundation

/// 모니터 연결·해제·배치 변경을 감지한다 (`CGDisplayRegisterReconfigurationCallback`).
///
/// 한 번 바뀔 때 콜백이 모니터마다, 시작/끝으로 여러 번 오므로 묶어서 처리한다.
/// - 변경이 시작되면 `onBegin`을 바로 부른다 → 옛 배치로 엉뚱한 곳을 막지 않게 막기를 잠시 멈춘다.
/// - 마지막 콜백 뒤 `settleDelay`만큼 조용하면 `onSettled`를 한 번 부른다 → 새 배치로 다시 계산한다.
final class DisplayWatcher {
    static let settleDelay: TimeInterval = 0.5

    private let onBegin: () -> Void
    private let onSettled: () -> Void
    private var pending: DispatchWorkItem?
    private var inTransition = false

    init(onBegin: @escaping () -> Void, onSettled: @escaping () -> Void) {
        self.onBegin = onBegin
        self.onSettled = onSettled
        CGDisplayRegisterReconfigurationCallback(displayReconfigurationCallback, Unmanaged.passUnretained(self).toOpaque())
    }

    /// 등록할 때와 같은 함수·포인터로 해제해야 한다. 해제하지 않으면 사라진 객체를 콜백이 가리키게 된다.
    deinit {
        CGDisplayRemoveReconfigurationCallback(displayReconfigurationCallback, Unmanaged.passUnretained(self).toOpaque())
        // 대기 중인 pending 작업은 self를 약하게 잡고 있어서, 남아 있어도 아무것도 하지 않는다.
    }

    fileprivate func handle(isBegin: Bool) {
        if !inTransition {
            inTransition = true
            Log.app.notice("모니터 변경 감지 → 막기 잠시 멈춤")
            onBegin()
        }
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.inTransition = false
                self.onSettled()
            }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settleDelay, execute: work)
    }
}

/// 모니터 재구성 콜백. 등록·해제에 같은 함수 포인터를 써야 하므로 전역 상수로 둔다.
/// userInfo는 DisplayWatcher의 포인터다 (deinit에서 해제하므로 살아 있는 동안만 불린다).
private nonisolated let displayReconfigurationCallback: CGDisplayReconfigurationCallBack = { _, flags, userInfo in
    guard let userInfo else { return }
    let watcher = Unmanaged<DisplayWatcher>.fromOpaque(userInfo).takeUnretainedValue()
    let isBegin = flags.contains(.beginConfigurationFlag)
    DispatchQueue.main.async {
        MainActor.assumeIsolated { watcher.handle(isBegin: isBegin) }
    }
}
