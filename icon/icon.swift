// Draws the 1024 px app icon: swift icon/icon.swift icon/icon.png
import AppKit
let S = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
func C(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(colorSpace: cs, components: [CGFloat(h >> 16 & 255)/255, CGFloat(h >> 8 & 255)/255, CGFloat(h & 255)/255, a])! }
let g = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
g.translateBy(x: 0, y: CGFloat(S)); g.scaleBy(x: 1, y: -1)
g.interpolationQuality = .high
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func R(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) -> CGRect { CGRect(x: l, y: t, width: r-l, height: b-t) }
// superellipse-cornered rectangle
func sq(_ r: CGRect, _ rad: CGFloat, _ n: CGFloat = 2.5) -> CGPath {
    let p = CGMutablePath(); let k = 48; var first = true
    let cs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(r.maxX-rad, r.minY+rad, 0, 1), (r.minX+rad, r.minY+rad, 1, 2), (r.minX+rad, r.maxY-rad, 2, 3), (r.maxX-rad, r.maxY-rad, 3, 4)]
    for c in cs { for i in 0...k {
        let a = (c.2 + (c.3-c.2)*CGFloat(i)/CGFloat(k)) * .pi/2
        let x = cos(a), y = -sin(a)
        let q = P(c.0 + rad*(x < 0 ? -1 : 1)*pow(abs(x), 2/n), c.1 + rad*(y < 0 ? -1 : 1)*pow(abs(y), 2/n))
        if first { p.move(to: q); first = false } else { p.addLine(to: q) } } }
    p.closeSubpath(); return p
}
func grad(_ path: CGPath, _ stops: [(CGFloat, CGColor)], _ a: CGPoint, _ b: CGPoint) {
    g.saveGState(); g.addPath(path); g.clip()
    let gr = CGGradient(colorsSpace: cs, colors: stops.map { $0.1 } as CFArray, locations: stops.map { $0.0 })!
    g.drawLinearGradient(gr, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); g.restoreGState()
}
func radial(_ path: CGPath, _ stops: [(CGFloat, CGColor)], _ c: CGPoint, _ r: CGFloat, _ sx: CGFloat = 1, _ sy: CGFloat = 1) {
    g.saveGState(); g.addPath(path); g.clip(); g.translateBy(x: c.x, y: c.y); g.scaleBy(x: sx, y: sy)
    let gr = CGGradient(colorsSpace: cs, colors: stops.map { $0.1 } as CFArray, locations: stops.map { $0.0 })!
    g.drawRadialGradient(gr, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: r, options: [.drawsAfterEndLocation]); g.restoreGState()
}
// shadow offsets ignore the CTM: pass dy as "down is positive"
func shadowFill(_ path: CGPath, _ fill: CGColor, _ dx: CGFloat, _ dy: CGFloat, _ blur: CGFloat, _ c: CGColor) {
    g.saveGState(); g.setShadow(offset: CGSize(width: dx, height: -dy), blur: blur, color: c); g.setFillColor(fill); g.addPath(path); g.fillPath(); g.restoreGState()
}
func inner(_ path: CGPath, _ dx: CGFloat, _ dy: CGFloat, _ blur: CGFloat, _ c: CGColor) {
    g.saveGState(); g.addPath(path); g.clip()
    let o = CGMutablePath(); o.addRect(CGRect(x: -400, y: -400, width: 1824, height: 1824)); o.addPath(path)
    g.setShadow(offset: CGSize(width: dx, height: -dy), blur: blur, color: c)
    g.setFillColor(C(0x000000)); g.addPath(o); g.fillPath(using: .evenOdd); g.restoreGState()
}
func line(_ path: CGPath, _ c: CGColor, _ w: CGFloat) { g.setStrokeColor(c); g.setLineWidth(w); g.addPath(path); g.strokePath() }

// 1. aluminium / acrylic tray
let tray = sq(R(100, 100, 924, 924), 230)
shadowFill(tray, C(0x808488), 0, 12, 22, C(0x000000, 0.42))
grad(tray, [(0, C(0xDCEBF1)), (0.45, C(0xAEB9BE)), (1, C(0x74787B))], P(0, 100), P(0, 924))
inner(tray, 0, 5, 5, C(0xFFFFFF, 0.9)); inner(tray, 0, -4, 5, C(0x000000, 0.35))
let well = sq(R(124, 124, 900, 900), 210)
grad(well, [(0, C(0x3C4043)), (1, C(0x5D6265))], P(0, 124), P(0, 900))

// 2. key skirt
let skirt = sq(R(132, 130, 892, 890), 204)
grad(skirt, [(0, C(0xF7F8FA)), (0.5, C(0xE3E5E8)), (0.8, C(0xC3C6CA)), (1, C(0x9FA3A8))], P(0, 130), P(0, 890))
inner(skirt, 0, 4, 4, C(0xFFFFFF)); inner(skirt, 0, -10, 22, C(0x000000, 0.28))
inner(skirt, 12, 0, 18, C(0x6A7078, 0.25)); inner(skirt, -12, 0, 18, C(0x6A7078, 0.25))

// 3. dished key top
let top = sq(R(184, 156, 840, 804), 168)
shadowFill(top, C(0xF4F5F7), 0, 10, 20, C(0x30363D, 0.36))
grad(top, [(0, C(0xE4E6EA)), (0.35, C(0xF1F2F5)), (1, C(0xFFFFFF))], P(0, 156), P(0, 804))
radial(top, [(0, C(0xBFC4CB, 0.42)), (0.6, C(0xD5D9DE, 0.2)), (1, C(0xFFFFFF, 0))], P(512, 400), 400, 1, 0.8)
inner(top, 0, 5, 9, C(0x5F6670, 0.30)); inner(top, 0, -6, 5, C(0xFFFFFF))
line(top, C(0xFFFFFF, 0.85), 3)

// 4. engraved command sign
func cmd(_ c: CGPoint, _ a: CGFloat, _ r: CGFloat, _ w: CGFloat) -> CGPath {
    let p = CGMutablePath(); let k = a + r; let n = 60; var first = true
    func add(_ x: CGFloat, _ y: CGFloat) { let q = P(c.x+x, c.y+y); if first { p.move(to: q); first = false } else { p.addLine(to: q) } }
    func arc(_ cx: CGFloat, _ cy: CGFloat, _ s: CGFloat, _ e: CGFloat) { for i in 0...n { let t = (s+(e-s)*CGFloat(i)/CGFloat(n)) * .pi/180; add(cx+r*cos(t), cy+r*sin(t)) } }
    arc(k, -k, 180, 450)     // top right: left -> top -> right -> bottom
    arc(-k, -k, 90, 360)     // top left: bottom -> left -> top -> right
    arc(-k, k, 0, 270)       // bottom left: right -> bottom -> left -> top
    arc(k, k, 270, 540)      // bottom right: top -> right -> bottom -> left
    p.closeSubpath()
    return p.copy(strokingWithWidth: w, lineCap: .round, lineJoin: .round, miterLimit: 4)
}
func engrave(_ p: CGPath, _ y0: CGFloat, _ y1: CGFloat, _ d: CGFloat) {
    g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: -d), blur: 1.5, color: C(0xFFFFFF)); g.setFillColor(C(0x7C8085)); g.addPath(p); g.fillPath(); g.restoreGState()
    grad(p, [(0, C(0x696D72)), (1, C(0x92969B))], P(0, y0), P(0, y1))
    inner(p, 0, d, d + 1, C(0x1B1E22, 0.6))
}
engrave(cmd(P(376, 364), 38, 45, 29).normalized(using: .winding), 220, 507, 5)

// model number, left edge aligned with the command sign, scaled to a fixed width
func text(_ t: String, _ left: CGFloat, _ base: CGFloat, _ width: CGFloat) -> CGPath {
    let f0 = NSFont.systemFont(ofSize: 100, weight: .semibold)
    let f = f0.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 100) } ?? f0
    let l = CTLineCreateWithAttributedString(NSAttributedString(string: t, attributes: [.font: f, .kern: 2]))
    let p = CGMutablePath()
    for run in CTLineGetGlyphRuns(l) as! [CTRun] { for i in 0..<CTRunGetGlyphCount(run) {
        var gl = CGGlyph(), pos = CGPoint(); CTRunGetGlyphs(run, CFRange(location: i, length: 1), &gl); CTRunGetPositions(run, CFRange(location: i, length: 1), &pos)
        if let q = CTFontCreatePathForGlyph(f, gl, nil) { p.addPath(q, transform: CGAffineTransform(translationX: pos.x, y: pos.y)) } } }
    let b = p.boundingBoxOfPath, k = width / b.width
    var m = CGAffineTransform(a: k, b: 0, c: 0, d: -k, tx: left - b.minX*k, ty: base)
    return p.copy(using: &m)!.normalized(using: .winding)
}
engrave(text("A1016", 234, 736, 272), 660, 740, 4)

// 5. blue glass badge with radio waves
let br = R(540, 418, 868, 916)
let ir = br.insetBy(dx: 5, dy: 5)
let pill = sq(ir, 159, 2.15)
shadowFill(pill, C(0x1D6FE0), 0, 16, 32, C(0x06122A, 0.6))
grad(pill, [(0, C(0x0B45C0)), (0.4, C(0x1D6FE0)), (1, C(0x45A8F8))], P(0, ir.minY), P(0, ir.maxY))
radial(pill, [(0, C(0x86D3FF, 0.85)), (1, C(0x3C9BF5, 0))], P(ir.midX, ir.maxY - 30), 190, 1, 0.75)
inner(pill, 0, 6, 16, C(0x001E70, 0.75)); inner(pill, 0, -3, 6, C(0xBDE6FF, 0.7))
let m = P(ir.midX, ir.midY), h: CGFloat = 118
let waves = CGMutablePath()
for (r, span) in [(62, 46), (114, 48)] as [(CGFloat, CGFloat)] { for side in [0, 180] as [CGFloat] {
    let a = CGMutablePath(); a.addLines(between: (0...40).map { i in
        let t = (side - span + 2*span*CGFloat(i)/40) * .pi/180; return P(m.x + r*cos(t), m.y + r*sin(t)) })
    waves.addPath(a.copy(strokingWithWidth: 29, lineCap: .round, lineJoin: .round, miterLimit: 4)) } }
waves.addEllipse(in: CGRect(x: m.x-26, y: m.y-26, width: 52, height: 52))
let rune = waves
g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: -7), blur: 9, color: C(0x00184F, 0.7)); g.setFillColor(C(0xFFFFFF)); g.addPath(rune); g.fillPath(using: .winding); g.restoreGState()
g.saveGState(); g.addPath(rune); g.clip(using: .winding)
g.drawLinearGradient(CGGradient(colorsSpace: cs, colors: [C(0xFFFFFF), C(0xDCE7F3)] as CFArray, locations: [0.4, 1])!, start: P(0, m.y-h), end: P(0, m.y+h), options: [.drawsAfterEndLocation]); g.restoreGState()
// gloss
let gl = CGMutablePath(); let gr = ir.insetBy(dx: 13, dy: 11)
g.saveGState(); g.addPath(sq(gr, 146, 2.15)); g.clip()
gl.move(to: P(gr.minX, gr.minY)); gl.addLine(to: P(gr.maxX, gr.minY)); gl.addLine(to: P(gr.maxX, gr.minY+165)); gl.addQuadCurve(to: P(gr.minX, gr.minY+165), control: P(gr.midX, gr.minY+235)); gl.closeSubpath()
grad(gl, [(0, C(0xFFFFFF, 0.72)), (1, C(0xFFFFFF, 0.08))], P(0, gr.minY), P(0, gr.minY+205)); g.restoreGState()

let rep = NSBitmapImageRep(cgImage: g.makeImage()!)
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
