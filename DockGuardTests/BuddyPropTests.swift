import Foundation
import Testing
@testable import DockGuard

/// 두드리는 물건 (키보드·피아노·드럼·다다미, PLAN.md 19)
@MainActor
struct BuddyPropTests {
    nonisolated static let sizes = [CGSize(width: 96, height: 96), CGSize(width: 72, height: 72), CGSize(width: 124.8, height: 124.8)]

    @Test func ID는_겹치지_않고_소문자_공백_없음() {
        let ids = BuddyProps.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        for id in ids { #expect(id == id.lowercased() && !id.contains(" ") && !id.isEmpty) }
        #expect(BuddyProps.defaultProp.id == "keyboard")
    }

    @Test func 모르는_ID면_키보드() {
        #expect(BuddyProps.prop(id: nil).id == "keyboard")
        #expect(BuddyProps.prop(id: "harp").id == "keyboard")
        #expect(BuddyProps.prop(id: "drum").id == "drum")
        #expect(BuddyProps.prop(id: "piano").id == "piano")
    }

    @Test(arguments: BuddyProps.all.map(\.id))
    func 이름과_튀는_글자가_있음(id: String) {
        let prop = BuddyProps.prop(id: id)
        #expect(!prop.name.isEmpty)
        for heat in [BuddyHeat.normal, .fast, .blazing] { #expect(!prop.sparks(heat).isEmpty) }
    }

    @Test(arguments: BuddyProps.all.map(\.id), sizes)
    func 자리_가운데를_누르면_그_자리(id: String, size: CGSize) {
        let prop = BuddyProps.prop(id: id), c = BuddyCanvas(size: size)
        let pads = prop.pads(canvas: c)
        #expect(pads.count == prop.padCount && pads.count >= 2)
        for (i, r) in pads.enumerated() {
            #expect(prop.pad(at: CGPoint(x: r.midX, y: r.midY), canvas: c) == i)
            #expect(CGRect(x: 0, y: 0, width: c.W, height: c.H).contains(r))   // 캔버스 안
        }
    }

    @Test(arguments: BuddyProps.all.map(\.id))
    func 머리_쪽과_캔버스_가장자리는_자리가_아님(id: String) {
        let prop = BuddyProps.prop(id: id), c = BuddyCanvas(size: CGSize(width: 96, height: 96))
        #expect(prop.pad(at: CGPoint(x: 48, y: 30), canvas: c) == nil)
        #expect(prop.pad(at: CGPoint(x: 48, y: 2), canvas: c) == nil)
    }

    @Test(arguments: BuddyProps.all.map(\.id))
    func 왼쪽_자리는_왼발_오른쪽_자리는_오른발(id: String) {
        let prop = BuddyProps.prop(id: id), c = BuddyCanvas(size: CGSize(width: 96, height: 96))
        #expect(prop.padIsLeft(0, canvas: c))
        #expect(!prop.padIsLeft(prop.padCount - 1, canvas: c))
    }

    @Test func 키보드_틈과_가장자리도_가까운_키() {
        let prop = KeyboardProp(), c = BuddyCanvas(size: CGSize(width: 96, height: 96))
        let kb = c.keyboardRect
        #expect(prop.pad(at: CGPoint(x: kb.minX + 0.5, y: kb.minY + 0.5), canvas: c) == 0)
        #expect(prop.pad(at: CGPoint(x: kb.maxX - 0.5, y: kb.maxY - 0.5), canvas: c) == KeyPad.rows * KeyPad.cols - 1)
        let a = c.keyRect(row: 1, col: 0), b = c.keyRect(row: 1, col: 1)
        #expect(prop.pad(at: CGPoint(x: (a.maxX + b.minX) / 2, y: a.midY), canvas: c) != nil)
        #expect(prop.pad(at: CGPoint(x: 2, y: kb.midY), canvas: c) == nil)
    }
}
