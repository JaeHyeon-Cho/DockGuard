// 앱 아이콘 원본(1024×1024 PNG)을 그린다.
// 실행: swift Config/icon/make-icon.swift <출력.png>
// 그 뒤 Config/icon/make-iconset.sh가 크기별 PNG를 만든다.
import AppKit

let size: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// macOS 아이콘 격자: 1024 캔버스 안에 824×824 둥근 사각형
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

// 그림자
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.35).cgColor)
NSColor.black.setFill()
bodyPath.fill()
ctx.restoreGState()

// 배경: 푸른 그라데이션
ctx.saveGState()
bodyPath.addClip()
NSGradient(colors: [NSColor(srgbRed: 0.33, green: 0.56, blue: 1.0, alpha: 1), NSColor(srgbRed: 0.20, green: 0.25, blue: 0.78, alpha: 1)])!
    .draw(in: body, angle: -90)

// 화면 테두리
let screen = NSRect(x: 210, y: 250, width: 604, height: 470)
let screenPath = NSBezierPath(roundedRect: screen, xRadius: 44, yRadius: 44)
NSColor.white.withAlphaComponent(0.16).setFill()
screenPath.fill()
NSColor.white.setStroke()
screenPath.lineWidth = 30
screenPath.stroke()

// Dock 막대와 앱 점
let dock = NSRect(x: 300, y: 300, width: 424, height: 84)
NSColor.white.setFill()
NSBezierPath(roundedRect: dock, xRadius: 42, yRadius: 42).fill()
let dotColor = NSColor(srgbRed: 0.24, green: 0.36, blue: 0.88, alpha: 1)
dotColor.setFill()
for i in 0..<4 {
    let d: CGFloat = 44
    let x = dock.minX + 46 + CGFloat(i) * 98
    NSBezierPath(ovalIn: NSRect(x: x, y: dock.midY - d / 2, width: d, height: d)).fill()
}

// 자물쇠 배지 (오른쪽 아래)
let badgeCenter = CGPoint(x: 760, y: 250)
let badgeR: CGFloat = 150
NSColor(srgbRed: 0.20, green: 0.25, blue: 0.78, alpha: 1).setFill()
NSBezierPath(ovalIn: NSRect(x: badgeCenter.x - badgeR - 18, y: badgeCenter.y - badgeR - 18, width: (badgeR + 18) * 2, height: (badgeR + 18) * 2)).fill()
NSColor.white.setFill()
NSBezierPath(ovalIn: NSRect(x: badgeCenter.x - badgeR, y: badgeCenter.y - badgeR, width: badgeR * 2, height: badgeR * 2)).fill()

// 자물쇠: 몸통 + 고리
let lockBody = NSRect(x: badgeCenter.x - 70, y: badgeCenter.y - 78, width: 140, height: 104)
dotColor.setFill()
NSBezierPath(roundedRect: lockBody, xRadius: 18, yRadius: 18).fill()
let shackle = NSBezierPath()
shackle.lineWidth = 24
shackle.lineCapStyle = .round
shackle.move(to: CGPoint(x: badgeCenter.x - 44, y: lockBody.maxY))
shackle.line(to: CGPoint(x: badgeCenter.x - 44, y: lockBody.maxY + 30))
shackle.appendArc(withCenter: CGPoint(x: badgeCenter.x, y: lockBody.maxY + 30), radius: 44, startAngle: 180, endAngle: 0, clockwise: true)
shackle.line(to: CGPoint(x: badgeCenter.x + 44, y: lockBody.maxY))
dotColor.setStroke()
shackle.stroke()
// 열쇠 구멍
NSColor.white.setFill()
NSBezierPath(ovalIn: NSRect(x: badgeCenter.x - 13, y: badgeCenter.y - 26, width: 26, height: 26)).fill()
NSBezierPath(roundedRect: NSRect(x: badgeCenter.x - 6, y: badgeCenter.y - 56, width: 12, height: 36), xRadius: 6, yRadius: 6).fill()

ctx.restoreGState()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
