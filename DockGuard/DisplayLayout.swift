import AppKit
import CoreGraphics

/// 연결된 모니터 하나의 정보. 좌표는 CG 전역 좌표(왼쪽 위 원점, 단위 pt).
nonisolated struct DisplayInfo: Sendable, Equatable, Identifiable {
    let id: CGDirectDisplayID
    /// 재연결해도 유지되는 식별자 (설정 저장용)
    let uuid: String
    let name: String
    let bounds: CGRect
    let isMain: Bool
    let isBuiltin: Bool
}

nonisolated enum DisplayLayout {
    /// 위아래 모니터가 "붙어 있다"고 볼 오차 (pt)
    static let touchTolerance: Double = 1

    // MARK: - 현재 모니터 목록

    static func current() -> [DisplayInfo] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }

        // 미러링된 모니터는 같은 좌표로 여러 번 나오므로, 미러 묶음의 대표 하나만 남긴다.
        // (남겨 두면 대상 모니터와 좌표가 같은 미러의 아래 끝을 막아서 대상 모니터까지 막힌다.)
        let unique = ids.prefix(Int(count)).filter { CGDisplayMirrorsDisplay($0) == kCGNullDirectDisplay }

        let names = screenNames()
        return unique.map { id in
            DisplayInfo(
                id: id,
                uuid: uuidString(for: id) ?? "display-\(id)",
                name: names[id] ?? String(localized: "모니터 \(id)"),
                bounds: CGDisplayBounds(id),
                isMain: CGDisplayIsMain(id) != 0,
                isBuiltin: CGDisplayIsBuiltin(id) != 0
            )
        }
    }

    private static func uuidString(for id: CGDirectDisplayID) -> String? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String?
    }

    /// NSScreen에서 사람이 읽을 수 있는 모니터 이름을 가져온다.
    private static func screenNames() -> [CGDirectDisplayID: String] {
        let read = {
            var result: [CGDirectDisplayID: String] = [:]
            for screen in NSScreen.screens {
                if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
                    result[number.uint32Value] = screen.localizedName
                }
            }
            return result
        }
        if Thread.isMainThread {
            return MainActor.assumeIsolated { read() }
        }
        return DispatchQueue.main.sync { read() }
    }

    // MARK: - 대상 찾기 · 메뉴 이름 (순수 함수)

    /// 연결된 모니터 조합을 나타내는 키 (순서와 무관). 조합마다 대상 모니터를 따로 기억할 때 쓴다.
    static func configurationKey(_ displays: [DisplayInfo]) -> String {
        displays.map(\.uuid).sorted().joined(separator: ",")
    }

    /// 이 모니터 조합의 대상을 정한다.
    /// 1. 이 조합에서 고른 적 있는 모니터 → 2. 기본 대상(처음 고른 모니터)이 연결돼 있으면 그것 → 3. 주 모니터
    static func resolveTarget(saved: String?, fallback: String?, displays: [DisplayInfo]) -> String? {
        let connected = Set(displays.map(\.uuid))
        if let saved, connected.contains(saved) { return saved }
        if let fallback, connected.contains(fallback) { return fallback }
        return displays.first(where: \.isMain)?.uuid ?? displays.first?.uuid
    }

    static func targetIndex(of uuid: String?, in displays: [DisplayInfo]) -> Int? {
        guard let uuid else { return nil }
        return displays.firstIndex { $0.uuid == uuid }
    }

    /// 같은 이름의 모니터가 여러 대면 왼쪽부터 위치를 붙여 구분한다.
    /// 2대면 "(왼쪽)"/"(오른쪽)", 3대 이상이면 "(왼쪽에서 1번째)" 식.
    static func menuNames(_ items: [(name: String, bounds: CGRect)]) -> [String] {
        let groups = Dictionary(grouping: items.indices, by: { items[$0].name })
        var result = items.map(\.name)
        for (name, indices) in groups where indices.count > 1 {
            let ordered = indices.sorted {
                (items[$0].bounds.minX, items[$0].bounds.minY) < (items[$1].bounds.minX, items[$1].bounds.minY)
            }
            for (rank, index) in ordered.enumerated() {
                let position = ordered.count == 2
                    ? (rank == 0 ? String(localized: "왼쪽") : String(localized: "오른쪽"))
                    : String(localized: "왼쪽에서 \(rank + 1)번째")
                result[index] = "\(name) (\(position))"
            }
        }
        return result
    }

    // MARK: - 막을 구간 계산 (순수 함수)

    /// 각 모니터의 아래쪽 변 중에서 바로 아래에 다른 모니터가 붙어 있지 않은 구간을 돌려준다.
    /// 대상 모니터(Dock을 둘 모니터)는 막지 않는다. 대상이 없으면(nil) 아무것도 막지 않는다.
    /// 결과는 모니터 순서, 같은 모니터 안에서는 x 오름차순.
    static func blockedEdges(bounds: [CGRect], targetIndex: Int?) -> [BlockedEdge] {
        guard let targetIndex, bounds.indices.contains(targetIndex) else { return [] }

        var result: [BlockedEdge] = []
        for (i, rect) in bounds.enumerated() where i != targetIndex {
            let edgeY = Double(rect.maxY)
            // 바로 아래에 붙은 모니터들이 덮는 x 구간
            let covered: [(Double, Double)] = bounds.enumerated().compactMap { j, other in
                guard j != i, abs(Double(other.minY) - edgeY) <= touchTolerance else { return nil }
                return (Double(other.minX), Double(other.maxX))
            }
            for (minX, maxX) in subtract(covered, from: (Double(rect.minX), Double(rect.maxX))) {
                result.append(BlockedEdge(edgeY: edgeY, minX: minX, maxX: maxX))
            }
        }
        return result
    }

    /// base 구간에서 cuts 구간들을 뺀 나머지를 x 오름차순으로 돌려준다.
    static func subtract(_ cuts: [(Double, Double)], from base: (Double, Double)) -> [(Double, Double)] {
        var pieces = [base]
        for (cutMin, cutMax) in cuts {
            pieces = pieces.flatMap { piece -> [(Double, Double)] in
                let (lo, hi) = piece
                guard cutMax > lo, cutMin < hi else { return [piece] }  // 겹치지 않음
                var rest: [(Double, Double)] = []
                if cutMin > lo { rest.append((lo, cutMin)) }
                if cutMax < hi { rest.append((cutMax, hi)) }
                return rest
            }
        }
        return pieces.sorted { $0.0 < $1.0 }
    }
}
