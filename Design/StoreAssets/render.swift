import Foundation
import AppKit
import CoreText
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import CryptoKit

// Reproducible native vector artwork. Run from the repository root:
// xcrun swift -module-cache-path /tmp/baqyat-store-art-module-cache Design/StoreAssets/render.swift
// Only Design/StoreAssets/Compositions and analysis/store-screenshots/creative are written.

struct Placement: Decodable {
    let width: Int
    let height: Int
    let safeArea: [Double]
    let markScale: Double
    let markCenterY: Double
    let textCenterY: Double
    let maximumTextWidth: Double
    let arabicFontSize: Double
    let englishFontSize: Double
}
struct Identity: Decodable {
    let names: [String: String]
    let palette: [String: String]
    let placements: [String: Placement]
}
struct Shape {
    let path: CGPath
    let color: String
    let layer: String
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let source = root.appendingPathComponent("Design/StoreAssets")
let destination = root.appendingPathComponent("analysis/store-screenshots/creative")
let identity = try JSONDecoder().decode(Identity.self, from: Data(contentsOf: source.appendingPathComponent("identity.json")))
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func cgColor(_ hex: String, alpha: CGFloat = 1) -> CGColor {
    let value = UInt32(hex.dropFirst(), radix: 16)!
    return CGColor(colorSpace: space, components: [CGFloat((value >> 16) & 255) / 255,
                                                 CGFloat((value >> 8) & 255) / 255,
                                                 CGFloat(value & 255) / 255, alpha])!
}
func hash(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
func numbers(_ text: String) -> [Double] {
    let regex = try! NSRegularExpression(pattern: "[-+]?(?:[0-9]*\\.)?[0-9]+(?:[eE][-+]?[0-9]+)?")
    let ns = text as NSString
    return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { Double(ns.substring(with: $0.range))! }
}
func pathFromSVG(_ text: String) -> CGPath {
    let regex = try! NSRegularExpression(pattern: "[MLCZ]|[-+]?(?:[0-9]*\\.)?[0-9]+")
    let ns = text as NSString
    let tokens = regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    let path = CGMutablePath()
    var index = 0
    func number() -> CGFloat { defer { index += 1 }; return CGFloat(Double(tokens[index])!) }
    while index < tokens.count {
        let command = tokens[index]; index += 1
        switch command {
        case "M": path.move(to: CGPoint(x: number(), y: number()))
        case "L": path.addLine(to: CGPoint(x: number(), y: number()))
        case "C":
            let c1 = CGPoint(x: number(), y: number()), c2 = CGPoint(x: number(), y: number())
            path.addCurve(to: CGPoint(x: number(), y: number()), control1: c1, control2: c2)
        case "Z": path.closeSubpath()
        default: fatalError("Unsupported command in original source: \(command)")
        }
    }
    return path
}
final class LayerParser: NSObject, XMLParserDelegate {
    var shapes: [Shape] = []
    let layer: String
    init(layer: String) { self.layer = layer }
    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
        guard name == "path" || name == "ellipse" else { return }
        var path: CGPath
        if name == "path" {
            path = pathFromSVG(a["d"]!)
        } else {
            let cx = Double(a["cx"]!)!, cy = Double(a["cy"]!)!, rx = Double(a["rx"]!)!, ry = Double(a["ry"]!)!
            path = CGPath(ellipseIn: CGRect(x: cx-rx, y: cy-ry, width: rx*2, height: ry*2), transform: nil)
            if let rotation = a["transform"] {
                let values = numbers(rotation)
                var t = CGAffineTransform(translationX: values[1], y: values[2])
                    .rotated(by: values[0] * .pi / 180).translatedBy(x: -values[1], y: -values[2])
                path = path.copy(using: &t)!
            }
        }
        shapes.append(Shape(path: path, color: a["fill"]!, layer: layer))
    }
}
let layerNames = ["01-Remembrance", "02-Growth", "03-Continuity"]
var originalShapes: [Shape] = []
var sourceHashes: [String: String] = [:]
for name in layerNames {
    let url = source.appendingPathComponent("Layers/\(name).svg")
    let data = try Data(contentsOf: url)
    let delegate = LayerParser(layer: name), parser = XMLParser(data: data)
    parser.delegate = delegate
    precondition(parser.parse(), "Original SVG must parse")
    originalShapes += delegate.shapes
    sourceHashes["Layers/\(name).svg"] = hash(data)
}
let originalBounds = originalShapes.reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) }

func xml(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
}
func svgPath(_ path: CGPath) -> String {
    var parts: [String] = []
    func point(_ p: CGPoint) -> String { String(format: "%.4f %.4f", p.x, p.y) }
    path.applyWithBlock { pointer in
        let e = pointer.pointee
        switch e.type {
        case .moveToPoint: parts.append("M" + point(e.points[0]))
        case .addLineToPoint: parts.append("L" + point(e.points[0]))
        case .addQuadCurveToPoint: parts.append("Q" + point(e.points[0]) + " " + point(e.points[1]))
        case .addCurveToPoint: parts.append("C" + point(e.points[0]) + " " + point(e.points[1]) + " " + point(e.points[2]))
        case .closeSubpath: parts.append("Z")
        @unknown default: fatalError("Unknown path segment")
        }
    }
    return parts.joined(separator: " ")
}

// Core Text performs Arabic shaping and font fallback. Outlined glyphs make
// exported SVGs independent of fonts while identity.json keeps names editable.
func wordmark(_ text: String, fontSize: Double, maximumWidth: Double, center: CGPoint) -> (path: CGPath, fonts: [String]) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.baseWritingDirection = text.contains("الباقيات") ? .rightToLeft : .leftToRight
    let attributed = NSAttributedString(string: text, attributes: [
        .font: NSFont.systemFont(ofSize: fontSize, weight: .semibold),
        .paragraphStyle: paragraph
    ])
    let line = CTLineCreateWithAttributedString(attributed)
    let outline = CGMutablePath()
    var fonts: Set<String> = []
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let attributes = CTRunGetAttributes(run) as NSDictionary
        let font = attributes[kCTFontAttributeName] as! CTFont
        fonts.insert(CTFontCopyPostScriptName(font) as String)
        let count = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: count)
        var positions = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
        CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
        for i in 0..<count {
            if let glyph = CTFontCreatePathForGlyph(font, glyphs[i], nil) {
                outline.addPath(glyph, transform: CGAffineTransform(translationX: positions[i].x, y: positions[i].y))
            }
        }
    }
    let bounds = outline.boundingBoxOfPath
    let scale = min(1, maximumWidth / bounds.width)
    var transform = CGAffineTransform(a: scale, b: 0, c: 0, d: -scale,
                                     tx: center.x - bounds.midX * scale,
                                     ty: center.y + bounds.midY * scale)
    return (outline.copy(using: &transform)!, fonts.sorted())
}

var manifest: [[String: Any]] = []
for placementName in ["header", "search"] {
    let placement = identity.placements[placementName]!
    let width = placement.width, height = placement.height
    let safe = placement.safeArea
    let safeRect = CGRect(x: safe[0], y: safe[1], width: safe[2]-safe[0], height: safe[3]-safe[1])
    for locale in ["ar", "en"] {
        let name = identity.names[locale]!
        let markCenterX = placementName == "search" ? 1920.0 : (locale == "ar" ? 2490.0 : 1350.0)
        let textCenterX = placementName == "search" ? 1920.0 : (locale == "ar" ? 1680.0 : 2160.0)
        let markScale = placement.markScale
        var markTransform = CGAffineTransform(a: markScale, b: 0, c: 0, d: markScale,
            tx: markCenterX - originalBounds.midX * markScale,
            ty: placement.markCenterY - originalBounds.midY * markScale)
        let mark = originalShapes.map { Shape(path: $0.path.copy(using: &markTransform)!, color: $0.color, layer: $0.layer) }
        let word = wordmark(name, fontSize: locale == "ar" ? placement.arabicFontSize : placement.englishFontSize,
                            maximumWidth: placement.maximumTextWidth,
                            center: CGPoint(x: textCenterX, y: placement.textCenterY))
        let critical = mark.reduce(word.path.boundingBoxOfPath) { $0.union($1.path.boundingBoxOfPath) }
        precondition(safeRect.contains(critical), "Critical logo/text must remain inside Apple's template Art Safe Area")

        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width*4, space: space, bitmapInfo: bitmapInfo)!
        context.translateBy(x: 0, y: CGFloat(height)); context.scaleBy(x: 1, y: -1)
        context.setAllowsAntialiasing(true); context.setShouldAntialias(true)
        let gradient = CGGradient(colorsSpace: space,
            colors: [cgColor(identity.palette["tealDeep"]!), cgColor(identity.palette["teal"]!), cgColor(identity.palette["tealBright"]!)] as CFArray,
            locations: [0, 0.54, 1])!
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: height), end: CGPoint(x: width, y: 0), options: [])
        var svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="\(width)" height="\(height)" viewBox="0 0 \(width) \(height)">
        <title>\(xml(name)) — \(placementName)</title>
        <desc>Original app branding, no promotional claims. Critical artwork stays inside the official template Art Safe Area.</desc>
        <defs><linearGradient id="teal" x1="0" y1="1" x2="1" y2="0"><stop stop-color="\(identity.palette["tealDeep"]!)"/><stop offset=".54" stop-color="\(identity.palette["teal"]!)"/><stop offset="1" stop-color="\(identity.palette["tealBright"]!)"/></linearGradient></defs>
        <rect width="\(width)" height="\(height)" fill="url(#teal)"/>
        """

        // Oversized linework from the original growth layer, pushed to the
        // edges. Decoration may crop; no words or logo depend on that area.
        let ornamentTransforms: [CGAffineTransform] = [
            CGAffineTransform(a: 5.1, b: 0, c: 0, d: 5.1, tx: -2350, ty: Double(height)-2200),
            CGAffineTransform(a: -5.1, b: 0, c: 0, d: -5.1, tx: Double(width)+2360, ty: 2200)
        ]
        for (index, rawTransform) in ornamentTransforms.enumerated() {
            var transform = rawTransform
            svg += "<g id=\"edge-growth-\(index)\" fill=\"none\" stroke=\"\(identity.palette["sage"]!)\" stroke-opacity=\".085\" stroke-width=\"3\">"
            context.setStrokeColor(cgColor(identity.palette["sage"]!, alpha: 0.085))
            context.setLineWidth(3)
            for shape in originalShapes where shape.layer == "02-Growth" {
                let path = shape.path.copy(using: &transform)!
                context.addPath(path); context.strokePath()
                svg += "<path d=\"\(svgPath(path))\"/>"
            }
            svg += "</g>"
        }
        for shape in mark {
            context.setFillColor(cgColor(shape.color)); context.addPath(shape.path); context.fillPath()
            svg += "<path data-layer=\"\(shape.layer)\" fill=\"\(shape.color)\" d=\"\(svgPath(shape.path))\"/>"
        }
        context.setFillColor(cgColor(identity.palette["ivory"]!)); context.addPath(word.path); context.fillPath()
        svg += "<g id=\"localized-wordmark\" data-text=\"\(xml(name))\"><path fill=\"\(identity.palette["ivory"]!)\" d=\"\(svgPath(word.path))\"/></g></svg>"

        let base = "AlBaqyat-\(placementName == "header" ? "Header" : "Search")-\(locale)-\(width)x\(height)"
        let png = destination.appendingPathComponent("\(locale)/\(base).png")
        let vector = source.appendingPathComponent("Compositions/\(base).svg")
        try FileManager.default.createDirectory(at: png.deletingLastPathComponent(), withIntermediateDirectories: true)
        try svg.write(to: vector, atomically: true, encoding: .utf8)
        let image = context.makeImage()!
        let encoder = CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(encoder, image, [kCGImageDestinationEmbedThumbnail: false] as CFDictionary)
        precondition(CGImageDestinationFinalize(encoder), "PNG export must complete")
        let rgba = [critical.minX, critical.minY, critical.maxX, critical.maxY].map { Double($0) }
        manifest.append([
            "locale": locale, "placement": placementName, "name": name,
            "width": width, "height": height, "safeAreaXYXY": safe,
            "criticalArtworkBoundsXYXY": rgba, "criticalArtworkInsideTemplateSafeArea": true,
            "wordmarkBoundsXYXY": [word.path.boundingBoxOfPath.minX, word.path.boundingBoxOfPath.minY, word.path.boundingBoxOfPath.maxX, word.path.boundingBoxOfPath.maxY].map { Double($0) },
            "fontPostScriptNames": word.fonts, "pngPath": png.path, "pngSHA256": hash(try Data(contentsOf: png)),
            "editableSVGPath": vector.path, "editableSVGSHA256": hash(try Data(contentsOf: vector))
        ])
        print("Rendered \(base): critical bounds \(rgba)")
    }
}
let report: [String: Any] = [
    "sourceLayerSHA256": sourceHashes,
    "source": "Original Baqyat Icon Composer vector layers, extended locally; no external artwork, photographs, fabricated UI or generated religious text.",
    "safeAreaSource": "Official Apple PSD Art Safe Area layers, inspected by adaptive_plan; see analysis/store-screenshots/apple-specs.md.",
    "colorSpace": "sRGB", "appearancePolicy": "One teal/ivory composition per locale and slot; no separate appearance upload slots were observed.",
    "assets": manifest
]
let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
try data.write(to: destination.appendingPathComponent("manifest.json"), options: .atomic)
