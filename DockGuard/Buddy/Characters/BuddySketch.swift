import SwiftUI

/// 손그림 펫(치와와 정택ver.·JHver.)이 함께 쓰는 펜·연필 선 도구.
/// 선을 잘게 나눠 조금씩 흔들고, 살짝 어긋난 연한 선을 한 번 더 그어 정갈하지 않은 손그림처럼 보이게 한다.
nonisolated enum BuddySketch {
    /// 늘 같은 모양이 나오게 고정된 흔들림
    struct Jitter {
        var state: UInt64
        mutating func next() -> CGFloat {   // -1 ~ 1
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((state >> 33) % 10_000) / 5_000 - 1
        }
    }

    static func stroke(_ p: Path, _ ctx: inout GraphicsContext, _ w: CGFloat, color: Color, opacity: Double = 1) {
        let b = p.boundingRect
        let seed = UInt64(abs(b.minX * 31 + b.minY * 17 + b.width * 7 + b.height * 3).rounded()) &+ 99
        let style = StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)
        ctx.stroke(rough(p, amp: w * 0.55, seed: seed), with: .color(color.opacity(opacity)), style: style)
        var thin = style; thin.lineWidth = w * 0.55
        ctx.stroke(rough(p, amp: w * 0.9, seed: seed &+ 7), with: .color(color.opacity(opacity * 0.55)), style: thin)
    }

    static func rough(_ p: Path, amp: CGFloat, seed: UInt64) -> Path {
        var j = Jitter(state: seed)
        var out = Path()
        var last = CGPoint.zero
        var off = CGPoint.zero
        func wob(_ q: CGPoint) -> CGPoint {
            off = CGPoint(x: off.x * 0.6 + j.next() * amp * 0.7, y: off.y * 0.6 + j.next() * amp * 0.7)
            return CGPoint(x: q.x + off.x, y: q.y + off.y)
        }
        Path(p.cgPath.flattened(threshold: max(amp * 0.5, 0.1))).forEach { el in
            switch el {
            case .move(let to):
                off = .zero; out.move(to: wob(to)); last = to
            case .line(let to):
                let n = max(1, Int(hypot(to.x - last.x, to.y - last.y) / max(amp * 5, 0.5)))
                for i in 1...n {
                    let t = CGFloat(i) / CGFloat(n)
                    out.addLine(to: wob(CGPoint(x: last.x + (to.x - last.x) * t, y: last.y + (to.y - last.y) * t)))
                }
                last = to
            case .closeSubpath:
                out.closeSubpath()
            default: break
            }
        }
        return out
    }
}
