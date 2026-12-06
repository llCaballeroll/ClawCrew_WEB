// Regenera los íconos y las imágenes para compartir del sitio de ClawCrew.
//
// Fuente única: assets/img/source/icon.png (cuadrado; el cangrejo azul de 1254 px).
// Para cambiar el ícono: reemplaza ese archivo y corre, desde la raíz del sitio:
//
//     swift tools/make_assets.swift
//
// No necesita Python ni PIL: usa CoreGraphics/CoreText de macOS.
//
// Genera:
//     assets/img/icon-32.png, icon-180.png, icon-192.png, icon-512.png
//     assets/img/crab-960.png     (cangrejo con fondo transparente para la portada)
//     assets/img/og-image.jpg     (1200x630, lema en inglés)
//     assets/img/og-image-es.jpg  (1200x630, lema en español)

import AppKit
import CoreGraphics
import CoreText
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let img = root.appendingPathComponent("assets/img")
let sourceURL = img.appendingPathComponent("source/icon.png")

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

let BG = rgb(11, 13, 18)          // #0B0D12
let ORANGE = rgb(31, 200, 232)    // #1FC8E8 (acento turquesa)
let EMBER = rgb(139, 92, 255)      // #8B5CFF (violeta)
let PEACH = rgb(158, 235, 250)    // #9EEBFA
let WHITE = rgb(245, 246, 248)
let MUTED = rgb(161, 166, 179)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write((msg + "\n").data(using: .utf8)!)
    exit(1)
}

guard let srcData = try? Data(contentsOf: sourceURL),
      let provider = CGDataProvider(data: srcData as CFData),
      let src = CGImage(pngDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
else { fail("Falta \(sourceURL.path)") }
if src.width != src.height { fail("El ícono debe ser cuadrado.") }

func context(_ w: Int, _ h: Int) -> CGContext {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    c.setShouldAntialias(true)
    return c
}

func save(_ image: CGImage, _ name: String, jpeg: Bool = false) {
    let rep = NSBitmapImageRep(cgImage: image)
    let data = jpeg
        ? rep.representation(using: .jpeg, properties: [.compressionFactor: 0.86, .progressive: true])!
        : rep.representation(using: .png, properties: [:])!
    try! data.write(to: img.appendingPathComponent(name))
    print("  \(name)")
}

// ---------- Íconos ----------
func makeIcons() {
    for px in [32, 180, 192, 512] {
        let c = context(px, px)
        c.setFillColor(rgb(0, 0, 0))   // el original es fondo negro: sin transparencia
        c.fill(CGRect(x: 0, y: 0, width: px, height: px))
        c.draw(src, in: CGRect(x: 0, y: 0, width: px, height: px))
        save(c.makeImage()!, "icon-\(px).png")
    }
    save(transparentCrab(960), "crab-960.png")
}

// Cangrejo con fondo transparente para la portada: se borra solo el negro conectado
// con los bordes (relleno por inundación), así el negro del iPhone y del reloj se conserva.
func transparentCrab(_ px: Int) -> CGImage {
    let c = context(px, px)
    c.draw(src, in: CGRect(x: 0, y: 0, width: px, height: px))
    let data = c.data!.bindMemory(to: UInt8.self, capacity: c.bytesPerRow * px)
    let row = c.bytesPerRow
    func level(_ i: Int) -> Int { max(Int(data[i]), Int(data[i + 1]), Int(data[i + 2])) }
    let LIMIT = 48
    var seen = [Bool](repeating: false, count: px * px)
    var stack: [Int] = []
    for k in 0..<px { stack += [k, (px - 1) * px + k, k * px, k * px + px - 1] }
    while let p = stack.popLast() {
        if seen[p] { continue }
        let x = p % px, y = p / px, i = y * row + x * 4
        let m = level(i)
        if m > LIMIT { continue }
        seen[p] = true
        // Alfa suave en el borde: negro puro → transparente, gris oscuro → semitransparente
        let a = max(0, min(255, (m - 12) * 255 / (LIMIT - 12)))
        let f = Double(a) / 255
        for ch in 0..<3 { data[i + ch] = UInt8(Double(data[i + ch]) * f) }   // premultiplicado
        data[i + 3] = UInt8(a)
        if x > 0 { stack.append(p - 1) }
        if x < px - 1 { stack.append(p + 1) }
        if y > 0 { stack.append(p - px) }
        if y < px - 1 { stack.append(p + px) }
    }
    return c.makeImage()!
}

// ---------- Texto ----------
func font(_ size: CGFloat, _ weight: NSFont.Weight) -> CTFont {
    NSFont.systemFont(ofSize: size, weight: weight) as CTFont
}

func line(_ text: String, _ f: CTFont, _ color: CGColor, kern: CGFloat = 0) -> CTLine {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): f,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTKernAttributeName as String): kern,
    ]
    return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
}

func width(_ l: CTLine) -> CGFloat { CGFloat(CTLineGetTypographicBounds(l, nil, nil, nil)) }

// Dibuja la línea con la parte de arriba de las mayúsculas en `top` (coordenadas de arriba hacia abajo).
func draw(_ l: CTLine, _ c: CGContext, x: CGFloat, top: CGFloat, H: CGFloat, f: CTFont) {
    c.textPosition = CGPoint(x: x, y: H - top - CTFontGetCapHeight(f))
    CTLineDraw(l, c)
}

func radial(_ c: CGContext, center: CGPoint, radius: CGFloat, color: CGColor, alpha: CGFloat) {
    let comps = color.components!
    let inner = rgb(comps[0] * 255, comps[1] * 255, comps[2] * 255, alpha)
    let outer = rgb(comps[0] * 255, comps[1] * 255, comps[2] * 255, 0)
    let g = CGGradient(colorsSpace: space, colors: [inner, outer] as CFArray, locations: [0, 1])!
    c.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
}

func makeOG(_ name: String, lema: [String], sub: String) {
    let W: CGFloat = 1200, H: CGFloat = 630
    let c = context(Int(W), Int(H))
    c.setFillColor(BG)
    c.fill(CGRect(x: 0, y: 0, width: W, height: H))
    // Resplandores cálidos detrás del ícono (y hacia arriba en CG = H - y)
    radial(c, center: CGPoint(x: 260, y: H - 315), radius: 420, color: EMBER, alpha: 0.30)
    radial(c, center: CGPoint(x: 190, y: H - 240), radius: 300, color: ORANGE, alpha: 0.22)

    // Ícono redondeado con sombra
    let iconRect = CGRect(x: 100, y: H - 165 - 300, width: 300, height: 300)
    let path = CGPath(roundedRect: iconRect, cornerWidth: 68, cornerHeight: 68, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 10, height: -20), blur: 48, color: rgb(0, 0, 0, 0.6))
    c.addPath(path); c.setFillColor(rgb(0, 0, 0)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(path); c.clip()
    c.draw(src, in: iconRect)
    c.restoreGState()
    c.saveGState()
    c.addPath(path); c.setStrokeColor(rgb(255, 255, 255, 0.08)); c.setLineWidth(2); c.strokePath()
    c.restoreGState()

    let x: CGFloat = 480
    let fEyebrow = font(26, .semibold)
    draw(line("CLAWCREW", fEyebrow, PEACH, kern: 5), c, x: x, top: 168, H: H, f: fEyebrow)
    c.setStrokeColor(PEACH); c.setLineWidth(2)
    c.move(to: CGPoint(x: x, y: H - 214)); c.addLine(to: CGPoint(x: x + 56, y: H - 214)); c.strokePath()

    // Lema en dos líneas; la segunda con degradado naranja
    var size: CGFloat = 74
    var f = font(size, .bold)
    while lema.map({ width(line($0, f, WHITE, kern: -size * 0.03)) }).max()! > W - x - 60 && size > 40 {
        size -= 2
        f = font(size, .bold)
    }
    var y: CGFloat = 250
    for (i, text) in lema.enumerated() {
        let l = line(text, f, WHITE, kern: -size * 0.03)
        if i == lema.count - 1 {
            // Máscara con el texto, luego un degradado recortado por ella
            let m = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            m.setFillColor(gray: 0, alpha: 1); m.fill(CGRect(x: 0, y: 0, width: W, height: H))
            let white = line(text, f, CGColor(gray: 1, alpha: 1), kern: -size * 0.03)
            draw(white, m, x: x, top: y + 8, H: H, f: f)
            let mask = m.makeImage()!
            c.saveGState()
            c.clip(to: CGRect(x: 0, y: 0, width: W, height: H), mask: mask)
            let g = CGGradient(colorsSpace: space, colors: [rgb(92, 225, 245), rgb(178, 107, 255)] as CFArray, locations: [0, 1])!
            c.drawLinearGradient(g, start: CGPoint(x: x, y: 0), end: CGPoint(x: x + width(l), y: 0), options: [])
            c.restoreGState()
        } else {
            draw(l, c, x: x, top: y, H: H, f: f)
        }
        y += size * 1.12
    }

    var fs = font(26, .regular)
    while width(line(sub, fs, MUTED)) > W - x - 50 { fs = font(CTFontGetSize(fs) - 1, .regular) }
    draw(line(sub, fs, MUTED), c, x: x, top: y + 30, H: H, f: fs)
    save(c.makeImage()!, name, jpeg: true)
}

print("Generando desde assets/img/source/icon.png")
makeIcons()
makeOG("og-image.jpg", lema: ["Your coding crew.", "On your wrist."],
       sub: "Talk to your Claude Code agents from iPhone and Apple Watch")
makeOG("og-image-es.jpg", lema: ["Tu equipo de agentes.", "En tu muñeca."],
       sub: "Habla con tus agentes de Claude Code desde el iPhone y el Apple Watch")
print("Listo.")
