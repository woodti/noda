import AppKit
import CoreGraphics
import Foundation

public struct CanvasRenderOverlay: Sendable {
    public var selectedIDs: Set<UUID>
    public var highlightedSearchIDs: Set<UUID>
    public var activeSearchID: UUID?
    public var hoveredID: UUID?
    public var hoveredPort: (elementID: UUID, side: AnchorSide)?
    public var snapTargetBinding: ElementBinding?
    public var editingElementID: UUID?
    public var editingTableCell: (row: Int, col: Int)?
    public var selectedTableCell: (elementID: UUID, row: Int, col: Int)?
    public var liveDimensionBadge: String?
    public var marqueeRect: Rect2D?
    public var alignmentGuides: [AlignmentGuide]
    public var draftElement: CanvasElement?
    public var darkMode: Bool

    public init(
        selectedIDs: Set<UUID> = [],
        highlightedSearchIDs: Set<UUID> = [],
        activeSearchID: UUID? = nil,
        hoveredID: UUID? = nil,
        hoveredPort: (elementID: UUID, side: AnchorSide)? = nil,
        snapTargetBinding: ElementBinding? = nil,
        editingElementID: UUID? = nil,
        editingTableCell: (row: Int, col: Int)? = nil,
        selectedTableCell: (elementID: UUID, row: Int, col: Int)? = nil,
        liveDimensionBadge: String? = nil,
        marqueeRect: Rect2D? = nil,
        alignmentGuides: [AlignmentGuide] = [],
        draftElement: CanvasElement? = nil,
        darkMode: Bool = false
    ) {
        self.selectedIDs = selectedIDs
        self.highlightedSearchIDs = highlightedSearchIDs
        self.activeSearchID = activeSearchID
        self.hoveredID = hoveredID
        self.hoveredPort = hoveredPort
        self.snapTargetBinding = snapTargetBinding
        self.editingElementID = editingElementID
        self.editingTableCell = editingTableCell
        self.selectedTableCell = selectedTableCell
        self.liveDimensionBadge = liveDimensionBadge
        self.marqueeRect = marqueeRect
        self.alignmentGuides = alignmentGuides
        self.draftElement = draftElement
        self.darkMode = darkMode
    }
}

public enum CanvasRenderer {
    public static func draw(
        document: BoardDocument,
        in context: CGContext,
        viewSize: CGSize,
        overlay: CanvasRenderOverlay
    ) {
        context.saveGState()

        let resolvedBG = document.resolvedBackgroundColor(systemDarkMode: overlay.darkMode)
        let darkCanvas = resolvedBG.isDarkColor

        // 1. Background fill
        context.setFillColor(resolvedBG.cgColor(darkCanvas: false))
        context.fill(CGRect(origin: .zero, size: viewSize))

        // 2. Infinite background pattern in screen space
        drawBackgroundPattern(
            document: document,
            viewSize: viewSize,
            darkCanvas: darkCanvas,
            in: context
        )

        // 3. Transform into world space
        context.saveGState()
        context.translateBy(x: document.viewport.offset.x, y: document.viewport.offset.y)
        context.scaleBy(x: document.viewport.zoom, y: document.viewport.zoom)

        let visibleWorld = CGRect(
            x: -document.viewport.offset.x / document.viewport.zoom - 160,
            y: -document.viewport.offset.y / document.viewport.zoom - 160,
            width: viewSize.width / document.viewport.zoom + 320,
            height: viewSize.height / document.viewport.zoom + 320
        )

        // Pre-sort and pre-index elements ONCE per frame (avoids O(N log N) twice + O(N*E) connector lookups)
        let sortedElements = document.sortedElements
        let elementsByID = Dictionary(uniqueKeysWithValues: sortedElements.map { ($0.id, $0) })
        let hasMindMap = sortedElements.contains { $0.kind == .mindMapNode }
        let hasCollapsedMindMap = hasMindMap && sortedElements.contains { $0.kind == .mindMapNode && $0.isMindMapCollapsed }
        let hiddenMindMap: Set<UUID> = hasCollapsedMindMap ? MindMapLayoutEngine.hiddenNodeIDs(in: sortedElements) : []

        // 4a. Draw Mind Map organic Bezier branches behind nodes
        if hasMindMap {
            drawMindMapBranches(
                sortedElements: sortedElements,
                byID: elementsByID,
                documentStyle: document.renderStyle,
                hiddenIDs: hiddenMindMap,
                visibleWorld: visibleWorld,
                context: context,
                darkCanvas: darkCanvas
            )
        }

        // 4b. Render elements in z-order (frames naturally stay lowest by zIndex)
        for element in sortedElements {
            if !hiddenMindMap.isEmpty && hiddenMindMap.contains(element.id) { continue }
            if !element.kind.isConnector {
                let box = element.boundingBox.cgRect
                if !box.intersects(visibleWorld) {
                    continue
                }
            }
            drawElement(
                element,
                in: document,
                elementsByID: elementsByID,
                visibleWorld: visibleWorld,
                context: context,
                darkCanvas: darkCanvas,
                overlay: overlay
            )

            if element.kind == .mindMapNode {
                let hiddenCount = element.isMindMapCollapsed
                    ? MindMapLayoutEngine.descendantIDs(of: element.id, in: sortedElements).count
                    : 0
                if hiddenCount > 0 {
                    drawCollapsedBadge(count: hiddenCount, for: element, in: document, context: context, darkCanvas: darkCanvas)
                } else if overlay.selectedIDs.contains(element.id) || overlay.hoveredID == element.id {
                    drawMindMapQuickAddButton(for: element, in: document, zoom: document.viewport.zoom, context: context)
                }
            }

            if !overlay.highlightedSearchIDs.isEmpty && overlay.highlightedSearchIDs.contains(element.id) {
                let isCurrent = overlay.activeSearchID == element.id
                drawSearchHighlight(for: element, isCurrent: isCurrent, zoom: document.viewport.zoom, context: context)
            }
        }

        // 5. Draft element being drawn interactively
        if let draft = overlay.draftElement {
            if draft.kind == .text {
                context.saveGState()
                let r = draft.frame.standardized.cgRect
                let p = CGPath(roundedRect: r, cornerWidth: 6 / document.viewport.zoom, cornerHeight: 6 / document.viewport.zoom, transform: nil)
                context.setFillColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.06))
                context.addPath(p)
                context.fillPath()
                context.setStrokeColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.78))
                context.setLineWidth(1.2 / document.viewport.zoom)
                context.setLineDash(phase: 0, lengths: [5 / document.viewport.zoom, 4 / document.viewport.zoom])
                context.addPath(p)
                context.strokePath()
                context.restoreGState()
            } else {
                drawElement(
                    draft,
                    in: document,
                    elementsByID: elementsByID,
                    visibleWorld: visibleWorld,
                    context: context,
                    darkCanvas: darkCanvas,
                    overlay: overlay
                )
            }
        }

        // 6. Alignment guides
        for guide in overlay.alignmentGuides {
            drawAlignmentGuide(guide, zoom: document.viewport.zoom, context: context)
        }

        // 7. Selection outline, resize handles, rotation handle, connector handles & table edge '+' bars
        if !overlay.selectedIDs.isEmpty {
            let selectedElements = sortedElements.filter { overlay.selectedIDs.contains($0.id) }
            if !selectedElements.isEmpty {
                drawSelectionOverlay(
                    for: selectedElements,
                    in: document,
                    elementsByID: elementsByID,
                    zoom: document.viewport.zoom,
                    overlay: overlay,
                    context: context
                )
            }
        }

        // 8. Interactive anchor port dots on hovered/selected/snap-target shapes
        drawAnchorPorts(elementsByID: elementsByID, overlay: overlay, zoom: document.viewport.zoom, context: context)

        // 9. Hovered element subtle highlight
        if let hoveredID = overlay.hoveredID,
           !overlay.selectedIDs.contains(hoveredID),
           let hovered = elementsByID[hoveredID] {
            let pad = 3.0 / document.viewport.zoom
            let rect = hovered.boundingBox.cgRect.insetBy(dx: -pad, dy: -pad)
            context.saveGState()
            context.setStrokeColor(CGColor(srgbRed: 0.28, green: 0.50, blue: 0.98, alpha: 0.42))
            context.setLineWidth(1.5 / document.viewport.zoom)
            let p = CGPath(roundedRect: rect, cornerWidth: 6 / document.viewport.zoom, cornerHeight: 6 / document.viewport.zoom, transform: nil)
            context.addPath(p)
            context.strokePath()
            context.restoreGState()
        }

        // 10. Marquee selection box
        if let marquee = overlay.marqueeRect {
            context.saveGState()
            context.setFillColor(CGColor(srgbRed: 0.25, green: 0.52, blue: 0.98, alpha: 0.12))
            context.setStrokeColor(CGColor(srgbRed: 0.25, green: 0.52, blue: 0.98, alpha: 0.85))
            context.setLineWidth(1.2 / document.viewport.zoom)
            context.fill(marquee.cgRect)
            context.stroke(marquee.cgRect)
            context.restoreGState()
        }

        context.restoreGState()
        context.restoreGState()
    }

    public static func renderPNGData(
        for document: BoardDocument,
        scale: CGFloat = 2.0,
        darkMode: Bool = false,
        systemDarkMode: Bool? = nil
    ) -> Data? {
        let effectiveDark = systemDarkMode ?? darkMode
        let bounds = (document.contentBounds ?? Rect2D(x: 0, y: 0, width: 800, height: 500)).insetBy(dx: -56, dy: -56)
        let width = max(Int(bounds.width * scale), 320)
        let height = max(Int(bounds.height * scale), 240)

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }

        guard let bitmapCtx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        // Match the flipped on-screen canvas (InfiniteCanvasView.isFlipped == true);
        // otherwise AppKit text drawing renders upside down under the y-flip below.
        let nsCtx = NSGraphicsContext(cgContext: bitmapCtx.cgContext, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        let ctx = nsCtx.cgContext
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: scale, y: -scale)

        var exportDoc = document
        exportDoc.viewport = ViewportState(
            offset: Point2D(x: -bounds.x, y: -bounds.y),
            zoom: 1.0
        )
        draw(
            document: exportDoc,
            in: ctx,
            viewSize: CGSize(width: bounds.width, height: bounds.height),
            overlay: CanvasRenderOverlay(darkMode: effectiveDark)
        )
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }

    // MARK: - Element Rendering

    private static func drawElement(
        _ element: CanvasElement,
        in document: BoardDocument,
        elementsByID: [UUID: CanvasElement],
        visibleWorld: CGRect,
        context: CGContext,
        darkCanvas: Bool,
        overlay: CanvasRenderOverlay
    ) {
        context.saveGState()
        context.setAlpha(element.opacity)

        if abs(element.rotation) > 0.001 && !element.kind.isConnector && element.kind != .freehand {
            let c = element.frame.center
            context.translateBy(x: c.x, y: c.y)
            context.rotate(by: element.rotation)
            context.translateBy(x: -c.x, y: -c.y)
        }

        let isInlineEditingText = (overlay.editingElementID == element.id && overlay.editingTableCell == nil)
        let strokeCG = element.strokeColor.cgColor(darkCanvas: darkCanvas)
        let roughness = RoughEngine.effectiveRoughness(for: element, documentStyle: document.renderStyle)

        if element.kind.isConnector {
            drawConnector(
                element,
                in: document,
                elementsByID: elementsByID,
                visibleWorld: visibleWorld,
                roughness: roughness,
                strokeColor: strokeCG,
                hideText: isInlineEditingText,
                context: context,
                darkCanvas: darkCanvas
            )
            context.restoreGState()
            return
        }

        if element.kind == .freehand {
            let path = RoughEngine.smoothFreehandPath(points: element.points)
            context.setStrokeColor(strokeCG)
            context.setLineWidth(element.strokeWidth)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            applyDash(element.strokeStyle, lineWidth: element.strokeWidth, in: context)
            context.addPath(path)
            context.strokePath()
            context.restoreGState()
            return
        }

        if element.kind == .image {
            drawImageElement(element, in: document, context: context, strokeColor: strokeCG)
            context.restoreGState()
            return
        }

        if element.kind == .table {
            drawTableElement(element, in: document, roughness: roughness, strokeColor: strokeCG, overlay: overlay, context: context, darkCanvas: darkCanvas)
            context.restoreGState()
            return
        }

        if element.kind == .card {
            drawCardElement(element, in: document, strokeColor: strokeCG, overlay: overlay, context: context, darkCanvas: darkCanvas)
            context.restoreGState()
            return
        }

        if element.kind == .codeBlock {
            drawCodeBlockElement(element, in: document, strokeColor: strokeCG, overlay: overlay, context: context, darkCanvas: darkCanvas)
            context.restoreGState()
            return
        }

        if element.kind == .text {
            if !isInlineEditingText {
                let effectiveTextColor = element.textColor.map {
                    darkCanvas ? $0.readableCGColor(darkCanvas: true) : $0.cgColor(darkCanvas: false)
                } ?? strokeCG
                drawText(
                    element.text,
                    in: element.frame.cgRect,
                    fontSize: element.fontSize,
                    fontFamily: element.fontFamily,
                    color: effectiveTextColor,
                    style: document.renderStyle,
                    alignment: nsAlignment(element.textAlignment),
                    verticalAlignment: element.textVerticalAlignment,
                    bold: element.isBold
                )
            }
            context.restoreGState()
            return
        }

        // Subtle elevation shadow for sticky notes & architectural cards
        if element.kind == .stickyNote || (document.renderStyle == .architectural && element.kind != .frame) {
            context.saveGState()
            let shadowColor = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: darkCanvas ? 0.42 : 0.11)
            context.setShadow(
                offset: CGSize(width: 0, height: element.kind == .stickyNote ? 6 : 4),
                blur: element.kind == .stickyNote ? 14 : 9,
                color: shadowColor
            )
            let fillClip = RoughEngine.shapeFillClipPath(for: element)
            if !element.fillColor.isClear && element.fillStyle != .none {
                context.setFillColor(element.fillColor.cgColor(darkCanvas: false))
                context.addPath(fillClip)
                context.fillPath()
            }
            context.restoreGState()
        }

        // Shape fill (solid / hachure / cross-hatch)
        if !element.fillColor.isClear && element.fillStyle != .none {
            let clipPath = RoughEngine.shapeFillClipPath(for: element)
            context.saveGState()
            context.addPath(clipPath)
            context.clip()

            if element.fillStyle == .solid || document.renderStyle == .architectural || element.kind == .stickyNote {
                let fillCG: CGColor
                if darkCanvas && element.kind == .frame {
                    fillCG = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.06)
                } else {
                    fillCG = element.fillColor.cgColor(darkCanvas: false)
                }
                context.setFillColor(fillCG)
                context.fill(element.frame.cgRect)
            } else {
                let tint = element.fillColor.rgba
                context.setFillColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: darkCanvas ? 0.16 : 0.44))
                context.fill(element.frame.cgRect)

                let box = element.frame.standardized
                let hachure = CanvasRenderCache.shared.localHachureFillPath(
                    width: box.width,
                    height: box.height,
                    crossHatch: element.fillStyle == .crossHatch,
                    roughness: roughness,
                    seed: element.seed
                )
                if darkCanvas {
                    context.setStrokeColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: 0.28))
                } else {
                    context.setStrokeColor(element.fillColor.cgColor(darkCanvas: false))
                }
                context.setLineWidth(max(element.strokeWidth * 0.8, 1.3))
                context.setLineCap(.round)
                context.saveGState()
                context.translateBy(x: box.x, y: box.y)
                context.addPath(hachure)
                context.strokePath()
                context.restoreGState()
            }

            // Sticky note folded bottom-right dog-ear detail
            if element.kind == .stickyNote {
                let r = element.frame.standardized
                let fold = min(18.0, min(r.width, r.height) * 0.22)
                let foldPath = CGMutablePath()
                foldPath.move(to: CGPoint(x: r.maxX - fold, y: r.maxY))
                foldPath.addLine(to: CGPoint(x: r.maxX - fold, y: r.maxY - fold))
                foldPath.addLine(to: CGPoint(x: r.maxX, y: r.maxY - fold))
                foldPath.closeSubpath()
                context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.09))
                context.addPath(foldPath)
                context.fillPath()
            }
            context.restoreGState()
        }

        // Shape stroke (cached local-origin RoughEngine path translated into world space)
        let stdBox = element.frame.standardized
        let localStrokePath = CanvasRenderCache.shared.localShapeStrokePath(for: element, documentStyle: document.renderStyle)
        context.saveGState()
        context.translateBy(x: stdBox.x, y: stdBox.y)
        context.setStrokeColor(strokeCG)
        context.setLineWidth(element.strokeWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        applyDash(element.kind == .frame ? .dashed : element.strokeStyle, lineWidth: element.strokeWidth, in: context)
        context.addPath(localStrokePath)
        context.strokePath()
        context.restoreGState()

        // Optional SF Symbol icon badge in top-left of shape
        let hasIcon = element.iconName != nil && element.kind != .diamond && element.kind != .frame && element.kind != .stickyNote
        if let iconName = element.iconName, hasIcon {
            drawIconBadge(iconName: iconName, in: element.frame.cgRect, color: strokeCG, context: context)
        }

        // Frame title pill badge (Figma / tldraw style)
        if element.kind == .frame && !element.text.isEmpty {
            let pillWidth = max(Double(element.text.count) * element.fontSize * 0.65 + 22, 76)
            let pillRect = CGRect(x: element.frame.minX + 12, y: element.frame.minY - 12, width: min(pillWidth, max(element.frame.width - 24, 76)), height: 24)
            let pillPath = CGPath(roundedRect: pillRect, cornerWidth: 7, cornerHeight: 7, transform: nil)
            context.setFillColor(darkCanvas ? CGColor(srgbRed: 0.16, green: 0.20, blue: 0.30, alpha: 0.96) : CGColor(srgbRed: 0.95, green: 0.96, blue: 0.99, alpha: 0.96))
            context.addPath(pillPath)
            context.fillPath()
            context.setStrokeColor(strokeCG.copy(alpha: 0.45) ?? strokeCG)
            context.setLineWidth(1.0)
            context.setLineDash(phase: 0, lengths: [])
            context.addPath(pillPath)
            context.strokePath()
            drawText(
                element.text,
                in: pillRect.insetBy(dx: 8, dy: 2),
                fontSize: max(11, element.fontSize - 1),
                fontFamily: element.fontFamily,
                color: strokeCG,
                style: document.renderStyle,
                alignment: .center
            )
        } else if !element.text.isEmpty && !isInlineEditingText {
            let insetRect: CGRect
            if element.kind == .database {
                insetRect = element.frame.cgRect.insetBy(dx: 10, dy: 20)
            } else if hasIcon {
                insetRect = CGRect(
                    x: element.frame.minX + 30,
                    y: element.frame.minY + 8,
                    width: max(element.frame.width - 38, 36),
                    height: max(element.frame.height - 16, 20)
                )
            } else {
                insetRect = element.frame.cgRect.insetBy(dx: 10, dy: 8)
            }

            let filledLightCard = !element.fillColor.isClear && !element.fillColor.isDarkColor && (element.fillStyle == .solid || document.renderStyle == .architectural || element.kind == .stickyNote)
            let baseTextColor = element.textColor ?? element.strokeColor
            let textColor: CGColor
            if darkCanvas && filledLightCard && baseTextColor.hex == CanvasColor.ink.hex {
                textColor = CanvasColor.ink.cgColor(darkCanvas: false)
            } else if darkCanvas && !filledLightCard {
                textColor = baseTextColor.readableCGColor(darkCanvas: true)
            } else {
                textColor = baseTextColor.cgColor(darkCanvas: darkCanvas)
            }

            drawText(
                element.text,
                in: insetRect,
                fontSize: element.fontSize,
                fontFamily: element.fontFamily,
                color: textColor,
                style: document.renderStyle,
                alignment: nsAlignment(element.textAlignment),
                verticalAlignment: element.textVerticalAlignment,
                bold: element.isBold
            )
        }

        // Small indicator badges in top-right (lock / rich notes / link)
        var badgeOffsetX = element.frame.maxX - 18
        if element.isLocked {
            drawIconBadge(iconName: "lock.fill", in: CGRect(x: badgeOffsetX - 6, y: element.frame.minY - 2, width: 24, height: 24), color: strokeCG.copy(alpha: 0.65) ?? strokeCG, context: context)
            badgeOffsetX -= 16
        }
        if !element.notes.isEmpty && element.kind != .frame {
            drawIconBadge(iconName: "doc.text.fill", in: CGRect(x: badgeOffsetX - 6, y: element.frame.minY - 2, width: 24, height: 24), color: CGColor(srgbRed: 0.36, green: 0.38, blue: 0.92, alpha: 0.78), context: context)
            badgeOffsetX -= 16
        }
        if let link = element.linkURL, !link.isEmpty, element.kind != .frame {
            drawIconBadge(iconName: "link", in: CGRect(x: badgeOffsetX - 6, y: element.frame.minY - 2, width: 24, height: 24), color: CGColor(srgbRed: 0.12, green: 0.52, blue: 0.92, alpha: 0.78), context: context)
        }

        context.restoreGState()
    }

    private static func drawImageElement(_ element: CanvasElement, in document: BoardDocument, context: CGContext, strokeColor: CGColor) {
        let rect = element.frame.cgRect
        let clip = CGPath(roundedRect: rect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        context.saveGState()
        context.addPath(clip)
        context.clip()

        if let cgImage = CanvasRenderCache.shared.decodedCGImage(for: element, in: document) {
            // Flip locally so CGContext.draw renders upright in flipped (y-down) canvas coordinates
            context.saveGState()
            context.translateBy(x: rect.minX, y: rect.maxY)
            context.scaleBy(x: 1, y: -1)
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(origin: .zero, size: rect.size))
            context.restoreGState()
        } else {
            context.setFillColor(CGColor(srgbRed: 0.9, green: 0.91, blue: 0.94, alpha: 1))
            context.fill(rect)
        }
        context.restoreGState()

        context.setStrokeColor(strokeColor.copy(alpha: 0.35) ?? strokeColor)
        context.setLineWidth(1.2)
        context.addPath(clip)
        context.strokePath()
    }

    private static func drawTableElement(
        _ element: CanvasElement,
        in document: BoardDocument,
        roughness: Double,
        strokeColor: CGColor,
        overlay: CanvasRenderOverlay,
        context: CGContext,
        darkCanvas: Bool
    ) {
        let table = element.tableData ?? TableData()
        let rows = max(table.rowCount, 1)
        let cols = max(table.colCount, 1)
        let box = element.frame.standardized
        let colXs = CanvasGeometryEngine.tableColumnXs(for: element)
        let cellH = box.height / Double(rows)
        let corner = min(element.cornerRadius, 12)
        let clipPath = CGPath(roundedRect: box.cgRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        // Subtle card shadow
        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: 4),
            blur: 12,
            color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: darkCanvas ? 0.38 : 0.09)
        )
        let cardBG = darkCanvas
            ? CGColor(srgbRed: 0.14, green: 0.16, blue: 0.22, alpha: 0.96)
            : CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.97)
        context.setFillColor(cardBG)
        context.addPath(clipPath)
        context.fillPath()
        context.restoreGState()

        // Cell fills (header row, header column, zebra stripes)
        context.saveGState()
        context.addPath(clipPath)
        context.clip()

        for r in 0..<rows {
            let rowRect = CGRect(x: box.x, y: box.y + Double(r) * cellH, width: box.width, height: cellH)
            if r == 0 && table.hasHeaderRow {
                let hc = table.headerColor.rgba
                context.setFillColor(CGColor(srgbRed: hc.r, green: hc.g, blue: hc.b, alpha: darkCanvas ? 0.32 : 0.82))
                context.fill(rowRect)
            } else if table.stripedRows && r % 2 == 1 {
                context.setFillColor(
                    darkCanvas
                        ? CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.035)
                        : CGColor(srgbRed: 0.12, green: 0.16, blue: 0.28, alpha: 0.035)
                )
                context.fill(rowRect)
            }
        }

        if table.hasHeaderColumn && colXs.count >= 2 {
            let colRect = CGRect(x: colXs[0], y: box.y, width: colXs[1] - colXs[0], height: box.height)
            let hc = table.headerColor.rgba
            context.setFillColor(CGColor(srgbRed: hc.r, green: hc.g, blue: hc.b, alpha: darkCanvas ? 0.18 : 0.35))
            context.fill(colRect)
        }

        // Highlight focused table cell
        if let selCell = overlay.selectedTableCell, selCell.elementID == element.id {
            let cRect = CanvasGeometryEngine.tableCellRect(for: element, row: selCell.row, col: selCell.col).cgRect
            context.setFillColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.10))
            context.fill(cRect)
            context.setStrokeColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.85))
            context.setLineWidth(1.5)
            context.stroke(cRect.insetBy(dx: 1, dy: 1))
        }

        // Internal grid dividers (sketchy or crisp!)
        let dividerColor = strokeColor.copy(alpha: darkCanvas ? 0.32 : 0.22) ?? strokeColor
        context.setStrokeColor(dividerColor)
        context.setLineWidth(max(element.strokeWidth * 0.52, 1.0))
        context.setLineCap(.round)

        for r in 1..<rows {
            let y = box.y + Double(r) * cellH
            let line = RoughEngine.linePath(
                from: Point2D(x: box.minX, y: y),
                to: Point2D(x: box.maxX, y: y),
                roughness: roughness * 0.45,
                seed: element.seed ^ UInt64(r * 131),
                doubleStroke: false
            )
            context.addPath(line)
        }
        for c in 1..<cols where colXs.indices.contains(c) {
            let x = colXs[c]
            let line = RoughEngine.linePath(
                from: Point2D(x: x, y: box.minY),
                to: Point2D(x: x, y: box.maxY),
                roughness: roughness * 0.45,
                seed: element.seed ^ UInt64(c * 977),
                doubleStroke: false
            )
            context.addPath(line)
        }
        context.strokePath()

        // Cell text (skip currently inline-edited cell to avoid ghosting)
        for r in 0..<rows {
            for c in 0..<cols {
                if overlay.editingElementID == element.id,
                   let editCell = overlay.editingTableCell,
                   editCell.row == r && editCell.col == c {
                    continue
                }
                let text = table.cell(row: r, col: c)
                guard !text.isEmpty else { continue }
                let rawCell = CanvasGeometryEngine.tableCellRect(for: element, row: r, col: c).cgRect
                let cellRect = rawCell.insetBy(dx: 8, dy: 4)
                let isHeader = (r == 0 && table.hasHeaderRow) || (c == 0 && table.hasHeaderColumn)
                let textColor = darkCanvas ? CGColor(srgbRed: 0.94, green: 0.96, blue: 0.99, alpha: 1) : strokeColor
                drawText(
                    text,
                    in: cellRect,
                    fontSize: isHeader ? element.fontSize : max(11, element.fontSize - 1),
                    fontFamily: element.fontFamily,
                    color: textColor,
                    style: document.renderStyle,
                    alignment: isHeader ? .center : .left,
                    bold: isHeader
                )
            }
        }
        context.restoreGState()

        // Outer table border (cached local-origin stroke path)
        let localOuterPath = CanvasRenderCache.shared.localShapeStrokePath(for: element, documentStyle: document.renderStyle)
        context.saveGState()
        context.translateBy(x: box.x, y: box.y)
        context.setStrokeColor(strokeColor.copy(alpha: 0.72) ?? strokeColor)
        context.setLineWidth(element.strokeWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.addPath(localOuterPath)
        context.strokePath()
        context.restoreGState()
    }

    private static func drawMindMapBranches(
        sortedElements: [CanvasElement],
        byID: [UUID: CanvasElement],
        documentStyle: RenderStyle,
        hiddenIDs: Set<UUID>,
        visibleWorld: CGRect,
        context: CGContext,
        darkCanvas: Bool
    ) {
        for child in sortedElements where child.kind == .mindMapNode {
            guard (hiddenIDs.isEmpty || !hiddenIDs.contains(child.id)),
                  let pid = child.mindMapParentID,
                  (hiddenIDs.isEmpty || !hiddenIDs.contains(pid)),
                  let parent = byID[pid] else { continue }

            let pBox = parent.frame.standardized
            let cBox = child.frame.standardized
            if !pBox.cgRect.union(cBox.cgRect).intersects(visibleWorld) { continue }
            let layout = child.mindMapLayout ?? parent.mindMapLayout ?? .balanced

            let start: Point2D
            let end: Point2D
            let ctrl1: Point2D
            let ctrl2: Point2D

            if layout == .downTree {
                start = Point2D(x: pBox.midX, y: pBox.maxY)
                end = Point2D(x: cBox.midX, y: cBox.minY)
                let dy = max(abs(end.y - start.y) * 0.52, 24)
                ctrl1 = Point2D(x: start.x, y: start.y + dy)
                ctrl2 = Point2D(x: end.x, y: end.y - dy)
            } else {
                let goingRight = cBox.midX >= pBox.midX
                start = Point2D(x: goingRight ? pBox.maxX : pBox.minX, y: pBox.midY)
                end = Point2D(x: goingRight ? cBox.minX : cBox.maxX, y: cBox.midY)
                let dx = max(abs(end.x - start.x) * 0.55, 32) * (goingRight ? 1 : -1)
                ctrl1 = Point2D(x: start.x + dx, y: start.y)
                ctrl2 = Point2D(x: end.x - dx, y: end.y)
            }

            let branchColor = child.strokeColor.cgColor(darkCanvas: darkCanvas)
            let width = child.mindMapLevel <= 1 ? 2.6 : 1.8
            let roughness = RoughEngine.effectiveRoughness(for: child, documentStyle: documentStyle)

            context.saveGState()
            context.setStrokeColor(branchColor.copy(alpha: 0.85) ?? branchColor)
            context.setLineWidth(width)
            context.setLineCap(.round)

            let path = CGMutablePath()
            if roughness > 0.05 {
                var rng = SeededGenerator(seed: child.seed ^ 0x55AA_55AA)
                for pass in 0..<2 {
                    let j = roughness * (pass == 0 ? 1.5 : 1.0)
                    path.move(to: start.cgPoint)
                    path.addCurve(
                        to: end.cgPoint,
                        control1: CGPoint(x: ctrl1.x + rng.nextSignedUnit() * j * 2, y: ctrl1.y + rng.nextSignedUnit() * j * 2),
                        control2: CGPoint(x: ctrl2.x + rng.nextSignedUnit() * j * 2, y: ctrl2.y + rng.nextSignedUnit() * j * 2)
                    )
                }
            } else {
                path.move(to: start.cgPoint)
                path.addCurve(to: end.cgPoint, control1: ctrl1.cgPoint, control2: ctrl2.cgPoint)
            }
            context.addPath(path)
            context.strokePath()
            context.restoreGState()
        }
    }

    // MARK: - Collapsible Card & Syntax-Highlighted Code Block Rendering

    private static let codeCommentRegex = try! NSRegularExpression(pattern: #"(//[^\n]*|#[^\n]*|--[^\n]*)"#)
    private static let codeStringRegex = try! NSRegularExpression(pattern: #"("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')"#)
    private static let codeKeywordRegex = try! NSRegularExpression(
        pattern: #"\b(let|var|func|struct|class|enum|protocol|extension|import|return|if|else|guard|switch|case|default|for|while|in|async|await|try|catch|throw|throws|public|private|internal|final|static|self|true|false|nil|def|from|SELECT|FROM|WHERE|INSERT|UPDATE|DELETE|JOIN|ON|GROUP|BY|ORDER|LIMIT|CREATE|TABLE|INDEX|AND|OR|NOT|NULL|const|function|export|interface|type|fn|pub|impl|match|use)\b"#
    )
    private static let codeNumberRegex = try! NSRegularExpression(pattern: #"\b\d+(?:\.\d+)?\b"#)

    private static func drawCardElement(
        _ element: CanvasElement,
        in document: BoardDocument,
        strokeColor: CGColor,
        overlay: CanvasRenderOverlay,
        context: CGContext,
        darkCanvas: Bool
    ) {
        let box = element.frame.standardized
        let rect = box.cgRect
        let corner = max(element.cornerRadius, 12.0)
        let headerH = min(CanvasGeometryEngine.headerHeight(for: .card), box.height)
        let outerPath = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        // Shadow + surface
        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: 5),
            blur: 14,
            color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: darkCanvas ? 0.45 : 0.10)
        )
        let surfaceCG = darkCanvas
            ? CGColor(srgbRed: 0.118, green: 0.133, blue: 0.176, alpha: 1.0)
            : CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
        context.setFillColor(surfaceCG)
        context.addPath(outerPath)
        context.fillPath()
        context.restoreGState()

        // Clip inside rounded card
        context.saveGState()
        context.addPath(outerPath)
        context.clip()

        // Header tint bar
        let headerRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: headerH)
        let tint = element.strokeColor.rgba
        context.setFillColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: darkCanvas ? 0.22 : 0.11))
        context.fill(headerRect)

        // Header icon
        var titleX = rect.minX + 12.0
        if let iconName = element.iconName, !iconName.isEmpty {
            let iconRect = CGRect(x: titleX, y: rect.minY + (headerH - 18) / 2, width: 18, height: 18)
            drawIconBadge(iconName: iconName, in: iconRect, color: strokeColor, context: context)
            titleX += 24.0
        }

        // Header title (skip only when editing header directly — checked via editingElementID + empty sentinel handled in NSView)
        let titleText = (element.title?.isEmpty == false) ? element.title! : L10n.t("折叠卡片")
        let titleRect = CGRect(x: titleX, y: rect.minY, width: max(rect.maxX - titleX - 38, 20), height: headerH)
        drawText(
            titleText,
            in: titleRect,
            fontSize: 14.0,
            fontFamily: .sans,
            color: darkCanvas ? CGColor(srgbRed: 0.94, green: 0.96, blue: 1.0, alpha: 1.0) : strokeColor,
            style: .architectural,
            alignment: .left,
            verticalAlignment: .middle,
            bold: true
        )

        // Right collapse chevron pill
        if let btn = CanvasGeometryEngine.collapseButtonRect(for: element) {
            let btnRect = btn.cgRect
            let pillPath = CGPath(roundedRect: btnRect.insetBy(dx: 2, dy: 2), cornerWidth: 6, cornerHeight: 6, transform: nil)
            context.setFillColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: darkCanvas ? 0.24 : 0.14))
            context.addPath(pillPath)
            context.fillPath()
            let chevron = element.isCollapsed ? "▸" : "▾"
            drawText(
                chevron,
                in: btnRect,
                fontSize: 12,
                fontFamily: .sans,
                color: darkCanvas ? CGColor(srgbRed: 0.92, green: 0.94, blue: 0.98, alpha: 0.92) : strokeColor,
                style: .architectural,
                alignment: .center,
                verticalAlignment: .middle,
                bold: true
            )
        }

        // Expanded body content
        if !element.isCollapsed && box.height > headerH + 6 {
            context.setStrokeColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: darkCanvas ? 0.26 : 0.18))
            context.setLineWidth(1.0)
            context.move(to: CGPoint(x: rect.minX, y: rect.minY + headerH))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + headerH))
            context.strokePath()

            if overlay.editingElementID != element.id {
                let bodyLines = element.text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
                let startY = rect.minY + headerH + 10.0
                let step = max(element.fontSize * 1.55, 22.0)
                let normalColor = darkCanvas
                    ? NSColor(srgbRed: 0.88, green: 0.91, blue: 0.96, alpha: 1.0)
                    : NSColor(srgbRed: 0.14, green: 0.16, blue: 0.21, alpha: 1.0)
                let mutedColor = darkCanvas
                    ? NSColor(srgbRed: 0.56, green: 0.62, blue: 0.72, alpha: 1.0)
                    : NSColor(srgbRed: 0.50, green: 0.55, blue: 0.62, alpha: 1.0)
                let font = CanvasRenderCache.shared.font(size: element.fontSize, family: element.fontFamily, style: .architectural, bold: element.isBold)

                for (idx, line) in bodyLines.enumerated() {
                    let y = startY + Double(idx) * step
                    if y > rect.maxY - 10 { break }

                    if line.trimmingCharacters(in: .whitespaces) == "---" {
                        context.setStrokeColor(CGColor(srgbRed: 0.5, green: 0.55, blue: 0.65, alpha: 0.25))
                        context.setLineWidth(1.0)
                        let midY = y + step * 0.45
                        context.move(to: CGPoint(x: rect.minX + 12, y: midY))
                        context.addLine(to: CGPoint(x: rect.maxX - 12, y: midY))
                        context.strokePath()
                        continue
                    }

                    let isChecked = line.hasPrefix("- [x] ") || line.hasPrefix("- [X] ")
                    let isUnchecked = line.hasPrefix("- [ ] ")
                    if isChecked || isUnchecked {
                        let cbSize = 14.0
                        let cbRect = CGRect(x: rect.minX + 13, y: y + (step - cbSize) / 2 - 1, width: cbSize, height: cbSize)
                        let cbPath = CGPath(roundedRect: cbRect, cornerWidth: 4, cornerHeight: 4, transform: nil)
                        if isChecked {
                            context.setFillColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: 0.92))
                            context.addPath(cbPath)
                            context.fillPath()
                            context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
                            context.setLineWidth(1.8)
                            context.setLineCap(.round)
                            context.setLineJoin(.round)
                            context.move(to: CGPoint(x: cbRect.minX + 3.2, y: cbRect.midY + 0.2))
                            context.addLine(to: CGPoint(x: cbRect.minX + 5.8, y: cbRect.maxY - 3.6))
                            context.addLine(to: CGPoint(x: cbRect.maxX - 3.0, y: cbRect.minY + 3.8))
                            context.strokePath()
                        } else {
                            context.setStrokeColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: 0.72))
                            context.setLineWidth(1.4)
                            context.addPath(cbPath)
                            context.strokePath()
                        }

                        let label = String(line.dropFirst(6))
                        var attrs: [NSAttributedString.Key: Any] = [
                            .font: font,
                            .foregroundColor: isChecked ? mutedColor : normalColor,
                            .paragraphStyle: CanvasRenderCache.shared.paragraphStyle(for: .left)
                        ]
                        if isChecked {
                            attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                        }
                        let textRect = CGRect(x: rect.minX + 34, y: y + 1, width: max(rect.width - 46, 20), height: step)
                        (label as NSString).draw(in: textRect, withAttributes: attrs)
                    } else {
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: font,
                            .foregroundColor: normalColor,
                            .paragraphStyle: CanvasRenderCache.shared.paragraphStyle(for: .left)
                        ]
                        let textRect = CGRect(x: rect.minX + 13, y: y + 1, width: max(rect.width - 26, 20), height: step)
                        (line as NSString).draw(in: textRect, withAttributes: attrs)
                    }
                }
            }
        }
        context.restoreGState()

        // Outer border
        context.setStrokeColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: darkCanvas ? 0.65 : 0.45))
        context.setLineWidth(1.3)
        context.addPath(outerPath)
        context.strokePath()
    }

    private static func drawCodeBlockElement(
        _ element: CanvasElement,
        in document: BoardDocument,
        strokeColor: CGColor,
        overlay: CanvasRenderOverlay,
        context: CGContext,
        darkCanvas: Bool
    ) {
        let box = element.frame.standardized
        let rect = box.cgRect
        let corner = max(element.cornerRadius, 12.0)
        let headerH = min(CanvasGeometryEngine.headerHeight(for: .codeBlock), box.height)
        let outerPath = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        // Dark IDE surface with subtle elevation
        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: 6),
            blur: 16,
            color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: darkCanvas ? 0.55 : 0.18)
        )
        let bgCG = darkCanvas
            ? CGColor(srgbRed: 0.067, green: 0.078, blue: 0.110, alpha: 1.0)
            : CGColor(srgbRed: 0.102, green: 0.114, blue: 0.149, alpha: 1.0)
        context.setFillColor(bgCG)
        context.addPath(outerPath)
        context.fillPath()
        context.restoreGState()

        context.saveGState()
        context.addPath(outerPath)
        context.clip()

        // Header strip
        let headerRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: headerH)
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.055))
        context.fill(headerRect)

        // 3 macOS window dots
        let dots: [(Double, CGColor)] = [
            (0, CGColor(srgbRed: 1.0, green: 0.373, blue: 0.337, alpha: 0.92)),
            (14, CGColor(srgbRed: 1.0, green: 0.741, blue: 0.180, alpha: 0.92)),
            (28, CGColor(srgbRed: 0.153, green: 0.788, blue: 0.247, alpha: 0.92)),
        ]
        for (dx, color) in dots {
            context.setFillColor(color)
            context.fillEllipse(in: CGRect(x: rect.minX + 13 + dx, y: rect.minY + (headerH - 9) / 2, width: 9, height: 9))
        }

        // Optional filename title
        let titleText = element.title ?? ""
        let lang = (element.codeLanguage?.isEmpty == false ? element.codeLanguage! : "swift").uppercased()
        if !titleText.isEmpty {
            let titleRect = CGRect(x: rect.minX + 64, y: rect.minY, width: max(rect.width - 170, 40), height: headerH)
            drawText(
                titleText,
                in: titleRect,
                fontSize: 12,
                fontFamily: .mono,
                color: CGColor(srgbRed: 0.85, green: 0.89, blue: 0.95, alpha: 0.92),
                style: .architectural,
                alignment: .left,
                verticalAlignment: .middle,
                bold: false
            )
        }

        // Language pill badge
        let badgeW = max(Double(lang.count) * 7.2 + 16, 44)
        let badgeRect = CGRect(x: rect.maxX - 38 - badgeW, y: rect.minY + (headerH - 20) / 2, width: badgeW, height: 20)
        let badgePath = CGPath(roundedRect: badgeRect, cornerWidth: 6, cornerHeight: 6, transform: nil)
        let tint = element.strokeColor.rgba
        context.setFillColor(CGColor(srgbRed: max(tint.r, 0.35), green: max(tint.g, 0.45), blue: max(tint.b, 0.85), alpha: 0.22))
        context.addPath(badgePath)
        context.fillPath()
        drawText(
            lang,
            in: badgeRect,
            fontSize: 10.5,
            fontFamily: .mono,
            color: CGColor(srgbRed: 0.78, green: 0.86, blue: 1.0, alpha: 0.95),
            style: .architectural,
            alignment: .center,
            verticalAlignment: .middle,
            bold: true
        )

        // Collapse chevron button
        if let btn = CanvasGeometryEngine.collapseButtonRect(for: element) {
            let btnRect = btn.cgRect
            drawText(
                element.isCollapsed ? "▸" : "▾",
                in: btnRect,
                fontSize: 12,
                fontFamily: .sans,
                color: CGColor(srgbRed: 0.72, green: 0.77, blue: 0.86, alpha: 0.92),
                style: .architectural,
                alignment: .center,
                verticalAlignment: .middle,
                bold: true
            )
        }

        // Expanded code body with line numbers & lightweight syntax highlighting
        if !element.isCollapsed && box.height > headerH + 6 {
            context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.08))
            context.setLineWidth(1.0)
            context.move(to: CGPoint(x: rect.minX, y: rect.minY + headerH))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + headerH))
            context.strokePath()

            // Line-number gutter background
            let gutterW = 34.0
            context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.025))
            context.fill(CGRect(x: rect.minX, y: rect.minY + headerH, width: gutterW, height: rect.height - headerH))

            if overlay.editingElementID != element.id {
                let codeFontSize = max(11.0, element.fontSize - 1.0)
                let codeFont = CanvasRenderCache.shared.font(size: codeFontSize, family: .mono, style: .architectural, bold: false)
                let numFont = CanvasRenderCache.shared.font(size: max(10.0, codeFontSize - 1.5), family: .mono, style: .architectural, bold: false)
                let step = max(codeFontSize * 1.48, 19.0)
                let startY = rect.minY + headerH + 10.0
                let lines = element.text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
                let numColor = NSColor(srgbRed: 0.42, green: 0.48, blue: 0.58, alpha: 1.0)

                for (idx, line) in lines.enumerated() {
                    let y = startY + Double(idx) * step
                    if y > rect.maxY - 8 { break }

                    let numRect = CGRect(x: rect.minX + 2, y: y + 1, width: gutterW - 8, height: step)
                    ("\(idx + 1)" as NSString).draw(
                        in: numRect,
                        withAttributes: [
                            .font: numFont,
                            .foregroundColor: numColor,
                            .paragraphStyle: CanvasRenderCache.shared.paragraphStyle(for: .right)
                        ]
                    )

                    let attr = highlightedCodeLine(line, font: codeFont)
                    let codeRect = CGRect(x: rect.minX + gutterW + 10, y: y, width: max(rect.width - gutterW - 22, 20), height: step)
                    attr.draw(in: codeRect)
                }
            }
        }
        context.restoreGState()

        // Outer border
        context.setStrokeColor(CGColor(srgbRed: tint.r, green: tint.g, blue: tint.b, alpha: 0.40))
        context.setLineWidth(1.2)
        context.addPath(outerPath)
        context.strokePath()
    }

    private static func highlightedCodeLine(_ line: String, font: NSFont) -> NSAttributedString {
        let baseColor = NSColor(srgbRed: 0.89, green: 0.92, blue: 0.96, alpha: 1.0)
        let keywordColor = NSColor(srgbRed: 0.78, green: 0.57, blue: 0.98, alpha: 1.0)
        let stringColor = NSColor(srgbRed: 0.53, green: 0.85, blue: 0.60, alpha: 1.0)
        let commentColor = NSColor(srgbRed: 0.48, green: 0.54, blue: 0.64, alpha: 1.0)
        let numberColor = NSColor(srgbRed: 0.96, green: 0.72, blue: 0.44, alpha: 1.0)

        let attr = NSMutableAttributedString(
            string: line,
            attributes: [.font: font, .foregroundColor: baseColor]
        )
        let range = NSRange(location: 0, length: (line as NSString).length)
        if range.length == 0 { return attr }

        for m in codeKeywordRegex.matches(in: line, range: range) {
            attr.addAttribute(.foregroundColor, value: keywordColor, range: m.range)
        }
        for m in codeNumberRegex.matches(in: line, range: range) {
            attr.addAttribute(.foregroundColor, value: numberColor, range: m.range)
        }
        for m in codeStringRegex.matches(in: line, range: range) {
            attr.addAttribute(.foregroundColor, value: stringColor, range: m.range)
        }
        for m in codeCommentRegex.matches(in: line, range: range) {
            attr.addAttribute(.foregroundColor, value: commentColor, range: m.range)
        }
        return attr
    }

    private static func drawCollapsedBadge(count: Int, for element: CanvasElement, in document: BoardDocument, context: CGContext, darkCanvas: Bool) {
        let pt = CanvasGeometryEngine.mindMapQuickAddPosition(for: element, in: document.elements)
        let badge = CGRect(x: pt.x - 13, y: pt.y - 10, width: 26, height: 20)
        let path = CGPath(roundedRect: badge, cornerWidth: 10, cornerHeight: 10, transform: nil)
        let stroke = element.strokeColor.cgColor(darkCanvas: darkCanvas)
        context.saveGState()
        context.setFillColor(stroke)
        context.addPath(path)
        context.fillPath()
        drawText(
            "+\(count)",
            in: badge,
            fontSize: 10.5,
            fontFamily: .sans,
            color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
            style: .architectural,
            alignment: .center,
            bold: true
        )
        context.restoreGState()
    }

    private static func drawMindMapQuickAddButton(for element: CanvasElement, in document: BoardDocument, zoom: Double, context: CGContext) {
        let pt = CanvasGeometryEngine.mindMapQuickAddPosition(for: element, in: document.elements)
        let r = 9.0 / max(zoom, 0.65)
        let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
        context.saveGState()
        context.setFillColor(CGColor(srgbRed: 0.30, green: 0.42, blue: 0.96, alpha: 0.95))
        context.fillEllipse(in: rect)
        context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.setLineWidth(1.6 / max(zoom, 0.65))
        let arm = r * 0.46
        context.move(to: CGPoint(x: pt.x - arm, y: pt.y))
        context.addLine(to: CGPoint(x: pt.x + arm, y: pt.y))
        context.move(to: CGPoint(x: pt.x, y: pt.y - arm))
        context.addLine(to: CGPoint(x: pt.x, y: pt.y + arm))
        context.strokePath()
        context.restoreGState()
    }

    private static func drawAnchorPorts(
        elementsByID: [UUID: CanvasElement],
        overlay: CanvasRenderOverlay,
        zoom: Double,
        context: CGContext
    ) {
        var portElements: [CanvasElement] = []
        if let hoveredID = overlay.hoveredID, let el = elementsByID[hoveredID] {
            portElements.append(el)
        }
        if overlay.selectedIDs.count == 1, let sid = overlay.selectedIDs.first,
           !portElements.contains(where: { $0.id == sid }),
           let el = elementsByID[sid] {
            portElements.append(el)
        }
        if let snapID = overlay.snapTargetBinding?.elementID,
           !portElements.contains(where: { $0.id == snapID }),
           let el = elementsByID[snapID] {
            portElements.append(el)
        }

        let r = 4.6 / max(zoom, 0.4)
        for el in portElements where el.kind.isClosedShape && el.kind != .frame && el.kind != .table && el.kind != .mindMapNode {
            for side in [AnchorSide.top, .right, .bottom, .left] {
                let pt = el.anchorPoint(for: side)
                let isSnapped = overlay.snapTargetBinding?.elementID == el.id && overlay.snapTargetBinding?.anchor == side
                let isHovered = overlay.hoveredPort?.elementID == el.id && overlay.hoveredPort?.side == side
                let radius = (isSnapped || isHovered) ? r * 1.4 : r
                let rect = CGRect(x: pt.x - radius, y: pt.y - radius, width: radius * 2, height: radius * 2)
                context.saveGState()
                if isSnapped {
                    context.setFillColor(CGColor(srgbRed: 0.14, green: 0.74, blue: 0.42, alpha: 1))
                } else if isHovered {
                    context.setFillColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 1))
                } else {
                    context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.95))
                }
                context.fillEllipse(in: rect)
                context.setStrokeColor(isSnapped ? CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1) : CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.85))
                context.setLineWidth(1.5 / max(zoom, 0.4))
                context.strokeEllipse(in: rect)
                context.restoreGState()
            }
        }
    }

    private static func drawIconBadge(iconName: String, in rect: CGRect, color: CGColor, context: CGContext) {
        guard let img = CanvasRenderCache.shared.symbolImage(named: iconName, color: color) else {
            return
        }
        let iconRect = CGRect(x: rect.minX + 10, y: rect.midY - 8, width: 16, height: 16)
        img.draw(in: iconRect)
    }

    private static func drawConnector(
        _ element: CanvasElement,
        in document: BoardDocument,
        elementsByID: [UUID: CanvasElement],
        visibleWorld: CGRect,
        roughness: Double,
        strokeColor: CGColor,
        hideText: Bool = false,
        context: CGContext,
        darkCanvas: Bool
    ) {
        let pts = CanvasGeometryEngine.resolvedConnectorPoints(for: element, in: document, elementsByID: elementsByID)
        guard pts.count >= 2 else { return }

        // Viewport culling for off-screen connectors
        var minX = pts[0].x, maxX = pts[0].x, minY = pts[0].y, maxY = pts[0].y
        for p in pts.dropFirst() {
            if p.x < minX { minX = p.x }
            if p.x > maxX { maxX = p.x }
            if p.y < minY { minY = p.y }
            if p.y > maxY { maxY = p.y }
        }
        let connBounds = CGRect(x: minX - 24, y: minY - 24, width: (maxX - minX) + 48, height: (maxY - minY) + 48)
        if !connBounds.intersects(visibleWorld) { return }

        let (path, startAngle, endAngle) = RoughEngine.connectorPath(
            points: pts,
            routing: element.routing,
            roughness: roughness,
            seed: element.seed
        )

        context.setStrokeColor(strokeColor)
        context.setFillColor(strokeColor)
        context.setLineWidth(element.strokeWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        applyDash(element.strokeStyle, lineWidth: element.strokeWidth, in: context)
        context.addPath(path)
        context.strokePath()

        context.setLineDash(phase: 0, lengths: [])
        if element.startArrowHead != .none, let start = pts.first {
            let head = RoughEngine.arrowHeadPath(at: start, angle: startAngle + .pi, style: element.startArrowHead)
            context.addPath(head.path)
            if head.filled { context.fillPath() } else { context.strokePath() }
        }
        if element.endArrowHead != .none, let end = pts.last {
            let head = RoughEngine.arrowHeadPath(at: end, angle: endAngle, style: element.endArrowHead)
            context.addPath(head.path)
            if head.filled { context.fillPath() } else { context.strokePath() }
        }

        if !element.text.isEmpty && !hideText {
            let mid: Point2D
            if pts.count == 2 {
                mid = Point2D(x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2)
            } else {
                let m = pts[pts.count / 2]
                let p = pts[pts.count / 2 - 1]
                mid = Point2D(x: (m.x + p.x) / 2, y: (m.y + p.y) / 2)
            }
            let pillWidth = max(Double(element.text.count) * element.fontSize * 0.65 + 18, 46)
            let pillHeight = element.fontSize + 10
            let pillRect = CGRect(x: mid.x - pillWidth / 2, y: mid.y - pillHeight / 2, width: pillWidth, height: pillHeight)
            let pillPath = CGPath(roundedRect: pillRect, cornerWidth: 7, cornerHeight: 7, transform: nil)
            let bg = document.resolvedBackgroundColor(systemDarkMode: darkCanvas)
            context.setFillColor(bg.cgColor(darkCanvas: false).copy(alpha: 0.94) ?? bg.cgColor(darkCanvas: false))
            context.addPath(pillPath)
            context.fillPath()
            context.setStrokeColor(strokeColor.copy(alpha: 0.25) ?? strokeColor)
            context.setLineWidth(1.0)
            context.addPath(pillPath)
            context.strokePath()
            drawText(
                element.text,
                in: pillRect,
                fontSize: element.fontSize,
                fontFamily: element.fontFamily,
                color: strokeColor,
                style: document.renderStyle,
                alignment: .center
            )
        }
    }

    private static func drawText(
        _ text: String,
        in rect: CGRect,
        fontSize: Double,
        fontFamily: TextFontFamily,
        color: CGColor,
        style: RenderStyle,
        alignment: NSTextAlignment,
        verticalAlignment: TextVerticalAlignment = .middle,
        bold: Bool = false
    ) {
        let paragraph = CanvasRenderCache.shared.paragraphStyle(for: alignment)
        let font = CanvasRenderCache.shared.font(size: fontSize, family: fontFamily, style: style, bold: bold)

        let nsColor = NSColor(cgColor: color) ?? .labelColor
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: nsColor,
            .paragraphStyle: paragraph,
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let measured = attrStr.boundingRect(
            with: CGSize(width: max(rect.width, 20), height: 2000),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        let yOffset: CGFloat
        switch verticalAlignment {
        case .top:
            yOffset = 0
        case .middle:
            yOffset = max((rect.height - measured.height) / 2, 0)
        case .bottom:
            yOffset = max(rect.height - measured.height, 0)
        }
        let drawRect = CGRect(x: rect.minX, y: rect.minY + yOffset, width: rect.width, height: max(rect.height - yOffset, measured.height))
        attrStr.draw(in: drawRect)
    }

    private static func nsAlignment(_ a: TextHorizontalAlignment) -> NSTextAlignment {
        switch a {
        case .left: return .left
        case .center: return .center
        case .right: return .right
        }
    }

    // MARK: - Rich Background Patterns

    private static func drawBackgroundPattern(
        document: BoardDocument,
        viewSize: CGSize,
        darkCanvas: Bool,
        in context: CGContext
    ) {
        guard document.background != .plain else { return }
        let viewport = document.viewport
        let step = document.gridSize * viewport.zoom
        guard step >= 7 else { return }

        let baseAlpha = max(0.03, min(document.gridOpacity, 0.65))
        let baseTint: (r: Double, g: Double, b: Double)
        if let hex = document.themePreset.gridTintHex {
            let c = CanvasColor(hex: hex).rgba
            baseTint = (c.r, c.g, c.b)
        } else if darkCanvas {
            baseTint = (0.85, 0.90, 1.0)
        } else {
            baseTint = (0.14, 0.18, 0.30)
        }

        let startX = viewport.offset.x.truncatingRemainder(dividingBy: step)
        let startY = viewport.offset.y.truncatingRemainder(dividingBy: step)

        context.saveGState()
        switch document.background {
        case .dots:
            // Auto-double dot spacing when zoomed far out & batch all dots into ONE CoreGraphics fillPath
            var dotStep = step
            while dotStep < 14 { dotStep *= 2 }
            let dStartX = viewport.offset.x.truncatingRemainder(dividingBy: dotStep)
            let dStartY = viewport.offset.y.truncatingRemainder(dividingBy: dotStep)
            context.setFillColor(CGColor(srgbRed: baseTint.r, green: baseTint.g, blue: baseTint.b, alpha: baseAlpha))
            let radius = min(max(1.3 * sqrt(viewport.zoom), 0.9), 2.3)
            let diam = radius * 2
            let dotsPath = CGMutablePath()
            var x = dStartX < 0 ? dStartX + dotStep : dStartX
            while x < viewSize.width {
                var y = dStartY < 0 ? dStartY + dotStep : dStartY
                while y < viewSize.height {
                    dotsPath.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: diam, height: diam))
                    y += dotStep
                }
                x += dotStep
            }
            context.addPath(dotsPath)
            context.fillPath()

        case .grid:
            let minorColor = CGColor(srgbRed: baseTint.r, green: baseTint.g, blue: baseTint.b, alpha: baseAlpha * 0.45)
            let majorColor = CGColor(srgbRed: baseTint.r, green: baseTint.g, blue: baseTint.b, alpha: baseAlpha * 0.95)
            let majorStep = step * 5
            let majorStartX = viewport.offset.x.truncatingRemainder(dividingBy: majorStep)
            let majorStartY = viewport.offset.y.truncatingRemainder(dividingBy: majorStep)

            context.setStrokeColor(minorColor)
            context.setLineWidth(1)
            var x = startX < 0 ? startX + step : startX
            while x < viewSize.width {
                context.move(to: CGPoint(x: x, y: 0))
                context.addLine(to: CGPoint(x: x, y: viewSize.height))
                x += step
            }
            var y = startY < 0 ? startY + step : startY
            while y < viewSize.height {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: viewSize.width, y: y))
                y += step
            }
            context.strokePath()

            // Major engineering grid lines every 5 cells
            context.setStrokeColor(majorColor)
            context.setLineWidth(1)
            var mx = majorStartX < 0 ? majorStartX + majorStep : majorStartX
            while mx < viewSize.width {
                context.move(to: CGPoint(x: mx, y: 0))
                context.addLine(to: CGPoint(x: mx, y: viewSize.height))
                mx += majorStep
            }
            var my = majorStartY < 0 ? majorStartY + majorStep : majorStartY
            while my < viewSize.height {
                context.move(to: CGPoint(x: 0, y: my))
                context.addLine(to: CGPoint(x: viewSize.width, y: my))
                my += majorStep
            }
            context.strokePath()

        case .isometric:
            context.setStrokeColor(CGColor(srgbRed: baseTint.r, green: baseTint.g, blue: baseTint.b, alpha: baseAlpha * 0.52))
            context.setLineWidth(1)
            let isoStep = step * 1.35
            let tan30 = tan(Double.pi / 6.0)
            let dy = viewSize.width * tan30
            var y = (startY < 0 ? startY + isoStep : startY) - dy
            while y < viewSize.height + dy {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: viewSize.width, y: y + dy))
                context.move(to: CGPoint(x: 0, y: y + dy))
                context.addLine(to: CGPoint(x: viewSize.width, y: y))
                y += isoStep
            }
            context.strokePath()

        case .lined:
            context.setStrokeColor(CGColor(srgbRed: baseTint.r, green: baseTint.g, blue: baseTint.b, alpha: baseAlpha * 0.55))
            context.setLineWidth(1)
            let lineStep = step * 1.25
            let ly0 = viewport.offset.y.truncatingRemainder(dividingBy: lineStep)
            var y = ly0 < 0 ? ly0 + lineStep : ly0
            while y < viewSize.height {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: viewSize.width, y: y))
                y += lineStep
            }
            context.strokePath()

        case .plain:
            break
        }
        context.restoreGState()
    }

    private static func drawSelectionOverlay(
        for elements: [CanvasElement],
        in document: BoardDocument,
        elementsByID: [UUID: CanvasElement],
        zoom: Double,
        overlay: CanvasRenderOverlay,
        context: CGContext
    ) {
        // Special interactive Start/End handles when a single connector is selected
        if elements.count == 1, let conn = elements.first, conn.kind.isConnector {
            let pts = CanvasGeometryEngine.resolvedConnectorPoints(for: conn, in: document, elementsByID: elementsByID)
            if let first = pts.first, let last = pts.last {
                context.saveGState()
                let r = 5.5 / zoom
                for (pt, isBound) in [(first, conn.startBinding != nil), (last, conn.endBinding != nil)] {
                    let hRect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                    context.setFillColor(isBound ? CGColor(srgbRed: 0.16, green: 0.72, blue: 0.42, alpha: 1) : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
                    context.fillEllipse(in: hRect)
                    context.setStrokeColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 1))
                    context.setLineWidth(1.8 / zoom)
                    context.strokeEllipse(in: hRect)
                }
                context.restoreGState()
                return
            }
        }

        let boxes = elements.map { element -> Rect2D in
            if element.kind.isConnector {
                let pts = CanvasGeometryEngine.resolvedConnectorPoints(for: element, in: document, elementsByID: elementsByID)
                if let first = pts.first {
                    return pts.dropFirst().reduce(Rect2D(origin: first, size: .zero)) { acc, pt in
                        acc.union(Rect2D(origin: pt, size: .zero))
                    }
                }
            }
            return element.boundingBox
        }
        guard let first = boxes.first else { return }
        let union = boxes.dropFirst().reduce(first) { $0.union($1) }
        let pad = 6.0 / zoom
        let rect = union.insetBy(dx: -pad, dy: -pad)

        context.saveGState()
        context.setStrokeColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.92))
        context.setLineWidth(1.5 / zoom)
        let selPath = CGPath(roundedRect: rect.cgRect, cornerWidth: 6 / zoom, cornerHeight: 6 / zoom, transform: nil)
        context.addPath(selPath)
        context.strokePath()

        let handleSize = 8.0 / zoom
        for (_, pos) in CanvasGeometryEngine.handlePositions(for: union) {
            let hRect = CGRect(x: pos.x - handleSize / 2, y: pos.y - handleSize / 2, width: handleSize, height: handleSize)
            let hPath = CGPath(roundedRect: hRect, cornerWidth: 2 / zoom, cornerHeight: 2 / zoom, transform: nil)
            context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            context.addPath(hPath)
            context.fillPath()
            context.setStrokeColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 1))
            context.setLineWidth(1.5 / zoom)
            context.addPath(hPath)
            context.strokePath()
        }

        // Top rotation handle for single rotatable shape
        if elements.count == 1, let only = elements.first,
           only.kind.isClosedShape && only.kind != .frame && only.kind != .table && only.kind != .mindMapNode && !only.isLocked {
            let rotPt = CanvasGeometryEngine.rotationHandlePosition(for: union, zoom: zoom)
            context.move(to: CGPoint(x: union.midX, y: rect.minY))
            context.addLine(to: rotPt.cgPoint)
            context.strokePath()

            let rr = 4.8 / zoom
            let rotRect = CGRect(x: rotPt.x - rr, y: rotPt.y - rr, width: rr * 2, height: rr * 2)
            context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            context.fillEllipse(in: rotRect)
            context.setStrokeColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 1))
            context.strokeEllipse(in: rotRect)
        }

        // Notion/FigJam-style '+' add-row & add-column bars on a selected Table!
        if elements.count == 1, let tbl = elements.first, tbl.kind == .table, !tbl.isLocked {
            let addRowRect = CanvasGeometryEngine.tableAddRowButtonRect(for: tbl, zoom: zoom).cgRect
            let addColRect = CanvasGeometryEngine.tableAddColButtonRect(for: tbl, zoom: zoom).cgRect
            for barRect in [addRowRect, addColRect] {
                let p = CGPath(roundedRect: barRect, cornerWidth: 5 / zoom, cornerHeight: 5 / zoom, transform: nil)
                context.setFillColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.14))
                context.addPath(p)
                context.fillPath()
                context.setStrokeColor(CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.45))
                context.setLineWidth(1.0 / zoom)
                context.addPath(p)
                context.strokePath()
                drawText(
                    "+",
                    in: barRect,
                    fontSize: 12 / max(zoom, 0.7),
                    fontFamily: .sans,
                    color: CGColor(srgbRed: 0.22, green: 0.48, blue: 0.98, alpha: 0.95),
                    style: .architectural,
                    alignment: .center,
                    bold: true
                )
            }
        }

        // Live Figma-style dimension / angle pill badge while resizing or rotating
        if let badgeText = overlay.liveDimensionBadge {
            let bw = max(Double(badgeText.count) * 7.5 + 16, 56) / zoom
            let bh = 22.0 / zoom
            let bRect = CGRect(x: union.midX - bw / 2, y: rect.maxY + 10 / zoom, width: bw, height: bh)
            let bPath = CGPath(roundedRect: bRect, cornerWidth: 6 / zoom, cornerHeight: 6 / zoom, transform: nil)
            context.setFillColor(CGColor(srgbRed: 0.12, green: 0.14, blue: 0.20, alpha: 0.92))
            context.addPath(bPath)
            context.fillPath()
            drawText(
                badgeText,
                in: bRect,
                fontSize: 11 / zoom,
                fontFamily: .mono,
                color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
                style: .architectural,
                alignment: .center,
                bold: true
            )
        }

        context.restoreGState()
    }

    private static func drawSearchHighlight(
        for element: CanvasElement,
        isCurrent: Bool,
        zoom: Double,
        context: CGContext
    ) {
        let box = element.boundingBox.insetBy(dx: -8 / zoom, dy: -8 / zoom)
        context.saveGState()
        let color = isCurrent
            ? CGColor(srgbRed: 0.98, green: 0.56, blue: 0.08, alpha: 0.95)
            : CGColor(srgbRed: 0.98, green: 0.78, blue: 0.14, alpha: 0.75)
        context.setStrokeColor(color)
        context.setFillColor(color.copy(alpha: isCurrent ? 0.18 : 0.10) ?? color)
        context.setLineWidth((isCurrent ? 3.0 : 2.0) / zoom)
        let path = CGPath(roundedRect: box.cgRect, cornerWidth: 10 / zoom, cornerHeight: 10 / zoom, transform: nil)
        context.addPath(path)
        context.drawPath(using: .fillStroke)
        context.restoreGState()
    }

    private static func drawAlignmentGuide(_ guide: AlignmentGuide, zoom: Double, context: CGContext) {
        context.saveGState()
        context.setStrokeColor(CGColor(srgbRed: 0.96, green: 0.25, blue: 0.45, alpha: 0.85))
        context.setLineWidth(1.0 / zoom)
        context.setLineDash(phase: 0, lengths: [4 / zoom, 4 / zoom])
        switch guide.axis {
        case .vertical:
            context.move(to: CGPoint(x: guide.position, y: guide.spanStart))
            context.addLine(to: CGPoint(x: guide.position, y: guide.spanEnd))
        case .horizontal:
            context.move(to: CGPoint(x: guide.spanStart, y: guide.position))
            context.addLine(to: CGPoint(x: guide.spanEnd, y: guide.position))
        }
        context.strokePath()
        context.restoreGState()
    }

    private static func applyDash(_ style: StrokeStyleKind, lineWidth: Double, in context: CGContext) {
        switch style {
        case .solid:
            context.setLineDash(phase: 0, lengths: [])
        case .dashed:
            context.setLineDash(phase: 0, lengths: [max(lineWidth * 4, 8), max(lineWidth * 3, 6)])
        case .dotted:
            context.setLineDash(phase: 0, lengths: [max(lineWidth, 2), max(lineWidth * 2.5, 5)])
        }
    }
}
