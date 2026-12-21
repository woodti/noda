import AppKit
import CoreGraphics
import Foundation
import ImageIO

/// Bounded, thread-safe in-memory render caches for 120Hz native CoreGraphics drawing:
/// - Decoded `CGImage` cache (avoids re-decoding PNG/JPEG bytes every frame)
/// - Local-origin `RoughEngine` stroke & hachure `CGPath` cache (survives pan, zoom, and even drag!)
/// - Configured SF Symbol `NSImage` cache
/// - Prebuilt `NSFont` & `NSParagraphStyle` caches
public final class CanvasRenderCache: @unchecked Sendable {
    public static let shared = CanvasRenderCache()

    private final class PathBox: NSObject {
        let path: CGPath
        init(_ path: CGPath) { self.path = path }
    }

    private final class CGImageBox: NSObject {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    private let imageCache = NSCache<NSString, CGImageBox>()
    private let thumbnailCache = NSCache<NSString, NSImage>()
    private let strokePathCache = NSCache<NSString, PathBox>()
    private let hachurePathCache = NSCache<NSString, PathBox>()
    private let symbolCache = NSCache<NSString, NSImage>()
    private let fontCache = NSCache<NSString, NSFont>()

    private let leftParagraph: NSParagraphStyle
    private let centerParagraph: NSParagraphStyle
    private let rightParagraph: NSParagraphStyle

    private init() {
        imageCache.countLimit = 128
        imageCache.totalCostLimit = 96 * 1024 * 1024 // 96 MB decoded bitmap cap
        thumbnailCache.countLimit = 128
        thumbnailCache.totalCostLimit = 32 * 1024 * 1024 // 32 MB gallery thumbnails cap
        strokePathCache.countLimit = 2048
        hachurePathCache.countLimit = 1024
        symbolCache.countLimit = 512
        fontCache.countLimit = 256

        func makeParagraph(_ align: NSTextAlignment) -> NSParagraphStyle {
            let p = NSMutableParagraphStyle()
            p.alignment = align
            p.lineBreakMode = .byWordWrapping
            p.lineSpacing = 3
            return p.copy() as! NSParagraphStyle
        }
        leftParagraph = makeParagraph(.left)
        centerParagraph = makeParagraph(.center)
        rightParagraph = makeParagraph(.right)
    }

    public func clearAll() {
        imageCache.removeAllObjects()
        thumbnailCache.removeAllObjects()
        strokePathCache.removeAllObjects()
        hachurePathCache.removeAllObjects()
        symbolCache.removeAllObjects()
        fontCache.removeAllObjects()
    }

    public func cachedThumbnail(forKey key: String) -> NSImage? {
        thumbnailCache.object(forKey: key as NSString)
    }

    public func storeThumbnail(_ image: NSImage, forKey key: String, byteCost: Int = 256 * 1024) {
        thumbnailCache.setObject(image, forKey: key as NSString, cost: max(byteCost, 1))
    }

    public func paragraphStyle(for alignment: NSTextAlignment) -> NSParagraphStyle {
        switch alignment {
        case .left: return leftParagraph
        case .center: return centerParagraph
        case .right: return rightParagraph
        default: return leftParagraph
        }
    }

    /// Returns a cached `NSFont` for the given family, style, size, and weight.
    public func font(
        size: Double,
        family: TextFontFamily,
        style: RenderStyle,
        bold: Bool
    ) -> NSFont {
        let effectiveFamily: TextFontFamily = family == .auto ? (style == .sketchy ? .handDrawn : .sans) : family
        let qSize = Int((size * 2.0).rounded()) // 0.5pt precision
        let key = "\(effectiveFamily.rawValue):\(qSize):\(bold ? 1 : 0)" as NSString
        if let cached = fontCache.object(forKey: key) {
            return cached
        }

        let weight: NSFont.Weight = bold ? .bold : .medium
        let created: NSFont
        switch effectiveFamily {
        case .handDrawn:
            let base = NSFont.systemFont(ofSize: size, weight: weight)
            if let desc = base.fontDescriptor.withDesign(.rounded),
               let rounded = NSFont(descriptor: desc, size: size) {
                created = rounded
            } else {
                created = base
            }
        case .mono:
            created = NSFont.monospacedSystemFont(ofSize: size, weight: weight)
        case .sans, .auto:
            created = NSFont.systemFont(ofSize: size, weight: weight)
        }
        fontCache.setObject(created, forKey: key)
        return created
    }

    /// Returns a cached decoded `CGImage` for an image element, avoiding per-frame PNG/JPEG decoding.
    public func decodedCGImage(for element: CanvasElement, in document: BoardDocument) -> CGImage? {
        let cacheKey: NSString
        if let assetID = element.assetID {
            cacheKey = "asset:\(assetID)" as NSString
        } else if let inline = element.imageData {
            cacheKey = "inline:\(element.id.uuidString):\(inline.count)" as NSString
        } else {
            return nil
        }

        if let box = imageCache.object(forKey: cacheKey) {
            return box.image
        }

        guard let data = document.resolvedImageData(for: element),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return nil
        }

        let cost = cgImage.bytesPerRow * cgImage.height
        imageCache.setObject(CGImageBox(cgImage), forKey: cacheKey, cost: max(cost, 1))
        return cgImage
    }

    /// Returns a cached local-origin `(0, 0, w, h)` stroke path so dragging or panning never recomputes RoughEngine paths.
    public func localShapeStrokePath(for element: CanvasElement, documentStyle: RenderStyle) -> CGPath {
        let box = element.frame.standardized
        let qw = Int((box.width * 2.0).rounded())
        let qh = Int((box.height * 2.0).rounded())
        let qr = Int((RoughEngine.effectiveRoughness(for: element, documentStyle: documentStyle) * 100.0).rounded())
        let qc = Int((element.cornerRadius * 2.0).rounded())
        let key = "s:\(element.kind.rawValue):\(qw)x\(qh):c\(qc):r\(qr):\(documentStyle.rawValue):\(element.seed)" as NSString
        if let cached = strokePathCache.object(forKey: key) {
            return cached.path
        }

        var localEl = element
        localEl.frame = Rect2D(x: 0, y: 0, width: box.width, height: box.height)
        let built = RoughEngine.shapeStrokePath(for: localEl, documentStyle: documentStyle)
        strokePathCache.setObject(PathBox(built), forKey: key)
        return built
    }

    /// Returns a cached local-origin `(0, 0, w, h)` hachure / cross-hatch fill path.
    public func localHachureFillPath(
        width: Double,
        height: Double,
        crossHatch: Bool,
        roughness: Double,
        seed: UInt64
    ) -> CGPath {
        let qw = Int((width * 2.0).rounded())
        let qh = Int((height * 2.0).rounded())
        let qr = Int((roughness * 100.0).rounded())
        let key = "h:\(qw)x\(qh):\(crossHatch ? 1 : 0):r\(qr):\(seed)" as NSString
        if let cached = hachurePathCache.object(forKey: key) {
            return cached.path
        }

        let built = RoughEngine.hachureFillPath(
            in: Rect2D(x: 0, y: 0, width: width, height: height),
            crossHatch: crossHatch,
            roughness: roughness,
            seed: seed
        )
        hachurePathCache.setObject(PathBox(built), forKey: key)
        return built
    }

    /// Returns a cached palette-tinted SF Symbol image.
    public func symbolImage(named iconName: String, color: CGColor) -> NSImage? {
        let comps = color.components ?? [0, 0, 0, 1]
        let r: Int
        let g: Int
        let b: Int
        if comps.count == 2 {
            let gray = Int((comps[0] * 255).rounded())
            r = gray
            g = gray
            b = gray
        } else {
            r = Int(((comps.indices.contains(0) ? comps[0] : 0) * 255).rounded())
            g = Int(((comps.indices.contains(1) ? comps[1] : 0) * 255).rounded())
            b = Int(((comps.indices.contains(2) ? comps[2] : 0) * 255).rounded())
        }
        let a = Int((color.alpha * 100).rounded())
        let key = "\(iconName):\(r),\(g),\(b),\(a)" as NSString
        if let cached = symbolCache.object(forKey: key) {
            return cached
        }
        guard let nsColor = NSColor(cgColor: color) else { return nil }
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [nsColor]))
        guard let img = NSImage(systemSymbolName: iconName, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else {
            return nil
        }
        symbolCache.setObject(img, forKey: key)
        return img
    }
}
