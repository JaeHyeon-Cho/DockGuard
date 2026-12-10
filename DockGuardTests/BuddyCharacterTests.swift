import SwiftUI
import Testing
@testable import DockGuard

/// 등록된 모든 펫이 갖춰야 할 것을 검사한다. 새 펫을 추가하면 여기서 빠진 게 드러난다.
@MainActor
struct BuddyCharacterTests {
    @Test func 펫_ID는_겹치지_않고_비어_있지_않음() {
        let ids = BuddyCharacters.all.map(\.id)
        #expect(!ids.isEmpty)
        #expect(Set(ids).count == ids.count)
        #expect(ids.allSatisfy { !$0.isEmpty && $0 == $0.lowercased() && !$0.contains(" ") })
    }

    @Test func 없는_ID면_기본_펫() {
        #expect(BuddyCharacters.character(id: nil).id == BuddyCharacters.defaultCharacter.id)
        #expect(BuddyCharacters.character(id: "없는-펫").id == BuddyCharacters.defaultCharacter.id)
        for c in BuddyCharacters.all { #expect(BuddyCharacters.character(id: c.id).id == c.id) }
    }

    @Test func 종류_메뉴는_펫이_둘_이상일_때만() {
        #expect(BuddyCharacters.isSelectable == (BuddyCharacters.all.count > 1))
    }

    @Test(arguments: BuddyCharacters.all.map(\.id))
    func 모든_펫은_이름과_모든_기분의_말이_있음(id: String) {
        let c = BuddyCharacters.character(id: id)
        #expect(!c.name.isEmpty)
        for mood in BuddyMood.allCases {
            for heat in [BuddyHeat.normal, .fast, .blazing] {
                #expect(!c.lines(mood: mood, heat: heat).isEmpty, "\(id): \(mood) \(heat) 말이 없음")
            }
        }
    }

    @Test(arguments: BuddyCharacters.all.map(\.id))
    func 모든_펫은_모든_표정과_앞발을_그림(id: String) {
        let c = BuddyCharacters.character(id: id)
        let parts: [BuddyPart] = BuddyFace.allCases.map { .head($0) } + [.paw(left: true), .paw(left: false)]
        for part in parts {
            let r = ImageRenderer(content: BuddyArtwork(part: part, character: c).frame(width: 96, height: 96))
            let image = r.cgImage
            #expect(image != nil, "\(id): \(part) 그림 없음")
            if let image { #expect(Self.hasInk(image), "\(id): \(part)가 비어 있음") }
        }
    }

    @Test(arguments: BuddyCharacters.all.map(\.id))
    func 모든_펫은_키우기_말이_있음(id: String) {
        let c = BuddyCharacters.character(id: id)
        for e in BuddyNurtureEvent.allCases {
            #expect(!c.nurtureLines(e).isEmpty, "\(id): \(e) 말이 없음")
        }
    }

    @Test(arguments: BuddyCharacters.all.map(\.id))
    func 치수는_캔버스_안(id: String) {
        let g = BuddyCharacters.character(id: id).geometry
        #expect(g.pawX > 0 && g.pawX < 48)
        #expect(g.pawLift > 0 && g.pawLift < 40)
        #expect(g.sparkX > 0 && g.sparkX < 48)
        #expect(g.sparkY > 0 && g.sparkY < 96)
    }

    @Test func 말풍선은_차례로_돌아가며_같은_말_연달아_없음() {
        let c = BuddyCharacters.defaultCharacter
        let a = BuddyLines.line(for: c, mood: .idle, heat: .normal, index: 0)
        let b = BuddyLines.line(for: c, mood: .idle, heat: .normal, index: 1)
        #expect(a != b)
        #expect(BuddyLines.line(for: c, mood: .idle, heat: .normal, index: -1) == c.lines(mood: .idle, heat: .normal).last)
        #expect(c.lines(mood: .excited, heat: .blazing) != c.lines(mood: .excited, heat: .normal))
    }

    /// 투명하지 않은 픽셀이 하나라도 있는지
    private static func hasInk(_ image: CGImage) -> Bool {
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return false }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return stride(from: 3, to: pixels.count, by: 4).contains { pixels[$0] > 0 }
    }
}
