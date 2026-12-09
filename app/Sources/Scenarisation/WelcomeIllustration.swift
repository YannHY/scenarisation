import SwiftUI

/// Carnet de conception illustré, dessiné dans un même repère pour garder une perspective cohérente.
struct WelcomeIllustration: View {
    @Environment(\.colorScheme) private var colorScheme

    private var dark: Bool { colorScheme == .dark }
    private var paper: Color { Color(hex: dark ? 0x424956 : 0xfffdf6) }
    private var pageEdge: Color { Color(hex: dark ? 0x606775 : 0xe3dfd3) }
    private var ink: Color { Color(hex: dark ? 0xd6dee6 : 0x596b79) }
    private var cover: Color { Color(hex: dark ? 0x263c49 : 0x477282) }

    /// Tracés déformés précalculés une seule fois : les coordonnées sont fixes (360 × 260),
    /// seules les couleurs suivent le thème clair ou sombre.
    private struct Geometry: Sendable {
        let leftLeaf: Path
        let rightLeaf: Path
        let silhouette: Path
        let leftBottomEdge: Path
        let rightBottomEdge: Path
        let fold: Path
        let foldHighlight: Path
        let leftLines: [(path: Path, opacity: Double)]
        let pieSectors: [(type: String, fill: Path, stroke: Path)]
        let rightHeaderLines: [(path: Path, opacity: Double)]
        let rightRows: [(type: String, disc: Path, check: Path, primary: Path, secondary: Path)]
        let rightAccentLine: Path

        init() {
            let left = Self.page(left: true)
            let right = Self.page(left: false)
            leftLeaf = left
            rightLeaf = right
            silhouette = left.union(right)
            leftBottomEdge = Self.bottomEdge(left: true)
            rightBottomEdge = Self.bottomEdge(left: false)

            var foldPath = Path()
            foldPath.move(to: Self.foldCurve.start)
            foldPath.addCurve(to: Self.foldCurve.end, control1: Self.foldCurve.firstControl, control2: Self.foldCurve.secondControl)
            fold = foldPath
            foldHighlight = foldPath.offsetBy(dx: 1.2, dy: 0)

            leftLines = [
                (Self.printedLinePath(x: 25, y: 35, width: 49, weight: 3), 0.72),
                (Self.printedLinePath(x: 25, y: 46, width: 83, weight: 1.6), 0.24),
                (Self.printedLinePath(x: 27, y: 140, width: 93, weight: 1.5), 0.25),
                (Self.printedLinePath(x: 27, y: 148, width: 66, weight: 1.5), 0.19)
            ]

            let center = CGPoint(x: 77, y: 93)
            let segments: [(String, Double)] = [("read", 100), ("investigate", 30), ("practice", 70),
                                                ("produce", 35), ("discuss", 75), ("collaborate", 50)]
            var start = -90.0
            var sectors: [(String, Path, Path)] = []
            for (type, angle) in segments {
                var sector = Path()
                sector.move(to: center)
                sector.addArc(center: center, radius: 30, startAngle: .degrees(start), endAngle: .degrees(start + angle), clockwise: false)
                sector.closeSubpath()
                sectors.append((type, Self.printedPath(sector), Self.printedStrokePath(sector, weight: 0.65)))
                start += angle
            }
            pieSectors = sectors

            rightHeaderLines = [
                (Self.printedLinePath(x: 176, y: 35, width: 60, weight: 3), 0.72),
                (Self.printedLinePath(x: 176, y: 46, width: 83, weight: 1.6), 0.24)
            ]

            let types = ["read", "investigate", "practice"]
            var rows: [(String, Path, Path, Path, Path)] = []
            for (index, type) in types.enumerated() {
                let y = 69.0 + CGFloat(index) * 29
                let rowCenter = CGPoint(x: 183, y: y + 5)
                let disc = Self.printedPath(Path(ellipseIn: CGRect(x: rowCenter.x - 7, y: rowCenter.y - 7, width: 14, height: 14)))
                var check = Path()
                check.move(to: CGPoint(x: rowCenter.x - 2.7, y: rowCenter.y))
                check.addLine(to: CGPoint(x: rowCenter.x - 0.6, y: rowCenter.y + 2))
                check.addLine(to: CGPoint(x: rowCenter.x + 3.1, y: rowCenter.y - 2.4))
                let checkPath = Self.printedStrokePath(check, weight: 1.4)
                let primary = Self.printedLinePath(x: 199, y: y + 1, width: index == 1 ? 58 : 67, weight: 2.1)
                let secondary = Self.printedLinePath(x: 199, y: y + 9, width: index == 2 ? 42 : 52, weight: 1.5)
                rows.append((type, disc, checkPath, primary, secondary))
            }
            rightRows = rows
            rightAccentLine = Self.printedLinePath(x: 199, y: 143, width: 46, weight: 4)
        }

        private static let topCurve = PaperCurve(start: CGPoint(x: 7, y: 14), firstControl: CGPoint(x: 53, y: 1),
                                                 secondControl: CGPoint(x: 107, y: 0), end: CGPoint(x: 150, y: 20))
        private static let bottomCurve = PaperCurve(start: CGPoint(x: 8, y: 161), firstControl: CGPoint(x: 55, y: 148),
                                                    secondControl: CGPoint(x: 109, y: 150), end: CGPoint(x: 150, y: 169))
        private static let foldCurve = PaperCurve(start: topCurve.end, firstControl: CGPoint(x: 147.5, y: 67),
                                                  secondControl: CGPoint(x: 147.5, y: 123), end: bottomCurve.end)

        private static func page(left: Bool) -> Path {
            func mirrored(_ point: CGPoint) -> CGPoint { CGPoint(x: left ? point.x : 300 - point.x, y: point.y) }
            var path = Path()
            path.move(to: topCurve.end)
            path.addCurve(to: mirrored(topCurve.start), control1: mirrored(topCurve.secondControl), control2: mirrored(topCurve.firstControl))
            path.addQuadCurve(to: mirrored(CGPoint(x: 4, y: 18)), control: mirrored(CGPoint(x: 4, y: 14)))
            path.addLine(to: mirrored(CGPoint(x: 4, y: 157)))
            path.addQuadCurve(to: mirrored(bottomCurve.start), control: mirrored(CGPoint(x: 4, y: 162)))
            path.addCurve(to: bottomCurve.end, control1: mirrored(bottomCurve.firstControl), control2: mirrored(bottomCurve.secondControl))
            path.addCurve(to: foldCurve.start, control1: foldCurve.secondControl, control2: foldCurve.firstControl)
            path.closeSubpath()
            return path
        }

        private static func bottomEdge(left: Bool) -> Path {
            func mirrored(_ point: CGPoint) -> CGPoint { CGPoint(x: left ? point.x : 300 - point.x, y: point.y) }
            var path = Path()
            path.move(to: mirrored(bottomCurve.start))
            path.addCurve(to: bottomCurve.end, control1: mirrored(bottomCurve.firstControl), control2: mirrored(bottomCurve.secondControl))
            return path
        }

        private static func onPage(_ point: CGPoint) -> CGPoint {
            let left = point.x <= 150
            let u = (left ? point.x : 300 - point.x) / 150
            let v = point.y / 160
            let top = topCurve.point(at: u)
            let bottom = bottomCurve.point(at: u)
            let fold = foldCurve.point(at: v)
            let flatFold = CGPoint(x: 150, y: topCurve.end.y * (1 - v) + bottomCurve.end.y * v)
            let x = top.x * (1 - v) + bottom.x * v
            let y = top.y * (1 - v) + bottom.y * v
            return CGPoint(x: (left ? x : 300 - x) + (fold.x - flatFold.x) * u,
                           y: y + (fold.y - flatFold.y) * u)
        }

        private static func printedPath(_ source: Path) -> Path {
            var result = Path()
            var current = CGPoint.zero
            var origin = CGPoint.zero
            func appendLine(to end: CGPoint) {
                let start = current
                let steps = max(1, Int(ceil(hypot(end.x - start.x, end.y - start.y) / 2)))
                for step in 1...steps {
                    let t = CGFloat(step) / CGFloat(steps)
                    result.addLine(to: onPage(CGPoint(x: start.x * (1 - t) + end.x * t, y: start.y * (1 - t) + end.y * t)))
                }
                current = end
            }
            source.forEach { element in
                switch element {
                case .move(let point):
                    result.move(to: onPage(point)); current = point; origin = point
                case .line(let point):
                    appendLine(to: point)
                case .quadCurve(let end, let control):
                    let start = current
                    for step in 1...32 {
                        let t = CGFloat(step) / 32
                        let s = 1 - t
                        result.addLine(to: onPage(CGPoint(x: s * s * start.x + 2 * s * t * control.x + t * t * end.x,
                                                          y: s * s * start.y + 2 * s * t * control.y + t * t * end.y)))
                    }
                    current = end
                case .curve(let end, let first, let second):
                    let curve = PaperCurve(start: current, firstControl: first, secondControl: second, end: end)
                    for step in 1...32 { result.addLine(to: onPage(curve.point(at: CGFloat(step) / 32))) }
                    current = end
                case .closeSubpath:
                    appendLine(to: origin); result.closeSubpath()
                }
            }
            return result
        }

        private static func printedStrokePath(_ source: Path, weight: CGFloat) -> Path {
            printedPath(source.strokedPath(StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round)))
        }

        private static func printedLinePath(x: CGFloat, y: CGFloat, width: CGFloat, weight: CGFloat) -> Path {
            var line = Path()
            line.move(to: CGPoint(x: x, y: y)); line.addLine(to: CGPoint(x: x + width, y: y))
            return printedStrokePath(line, weight: weight)
        }
    }

    private static let geometry = Geometry()

    var body: some View {
        Canvas { context, size in
            // Conserver les proportions, même si le conteneur est redimensionné.
            let scale = min(size.width / 360, size.height / 260)
            context.translateBy(x: (size.width - 360 * scale) / 2, y: (size.height - 260 * scale) / 2)
            context.scaleBy(x: scale, y: scale)

            var ground = context
            ground.addFilter(.blur(radius: 11))
            ground.fill(Path(ellipseIn: CGRect(x: 41, y: 216, width: 284, height: 18)),
                        with: .color(.black.opacity(dark ? 0.22 : 0.10)))

            planningNote(in: &context)

            var book = context
            book.translateBy(x: 177, y: 142)
            book.rotate(by: .degrees(-9))
            book.translateBy(x: -150, y: -86)
            notebook(in: &book)

            drawingPencil(in: &context)
        }
        .drawingGroup()
        .accessibilityHidden(true)
    }

    private func notebook(in context: inout GraphicsContext) {
        let g = Self.geometry

        // Une ombre commune, une couverture reliée et des tranches fines sous les pages.
        var binding = context
        binding.translateBy(x: 0, y: 7)
        var castShadow = binding
        castShadow.addFilter(.shadow(color: .black.opacity(dark ? 0.27 : 0.13), radius: 8, x: 2, y: 6))
        castShadow.fill(g.silhouette, with: .color(cover))
        binding.stroke(g.silhouette, with: .color(cover), style: StrokeStyle(lineWidth: 3, lineJoin: .round))

        for offset in [4.8, 2.8] {
            var edges = context
            edges.translateBy(x: 0, y: offset)
            edges.fill(g.silhouette, with: .color(pageEdge))
            edges.stroke(g.leftBottomEdge, with: .color(ink.opacity(0.16)), lineWidth: 0.65)
            edges.stroke(g.rightBottomEdge, with: .color(ink.opacity(0.16)), lineWidth: 0.65)
        }
        bookmark(in: &context)

        let crease = Color(hex: dark ? 0x343b46 : 0xeae5da)
        for (left, leaf) in [(true, g.leftLeaf), (false, g.rightLeaf)] {
            let colors = left ? [paper, paper, crease] : [crease, paper, paper]
            let start = CGPoint(x: left ? 0 : 150, y: 80)
            let end = CGPoint(x: left ? 150 : 300, y: 80)
            context.fill(leaf, with: .linearGradient(Gradient(stops: [
                .init(color: colors[0], location: 0),
                .init(color: colors[1], location: left ? 0.87 : 0.13),
                .init(color: colors[2], location: 1)
            ]), startPoint: start, endPoint: end))
            context.stroke(leaf, with: .color(ink.opacity(dark ? 0.18 : 0.12)), lineWidth: 0.65)
        }

        var left = context
        left.clip(to: g.leftLeaf)
        leftPage(in: &left)
        var right = context
        right.clip(to: g.rightLeaf)
        rightPage(in: &right)

        context.stroke(g.fold, with: .color(ink.opacity(dark ? 0.30 : 0.15)), lineWidth: 0.8)
        context.stroke(g.foldHighlight, with: .color(.white.opacity(dark ? 0.10 : 0.70)), lineWidth: 0.8)
    }

    private struct PaperCurve: Sendable {
        let start: CGPoint
        let firstControl: CGPoint
        let secondControl: CGPoint
        let end: CGPoint

        func point(at t: CGFloat) -> CGPoint {
            let s = 1 - t
            return CGPoint(
                x: s * s * s * start.x + 3 * s * s * t * firstControl.x + 3 * s * t * t * secondControl.x + t * t * t * end.x,
                y: s * s * s * start.y + 3 * s * s * t * firstControl.y + 3 * s * t * t * secondControl.y + t * t * t * end.y)
        }
    }

    private func leftPage(in context: inout GraphicsContext) {
        let g = Self.geometry
        for item in g.leftLines.prefix(2) {
            context.fill(item.path, with: .color(ink.opacity(item.opacity)))
        }
        // Les six couleurs apparaissent comme un schéma imprimé dans le carnet.
        for sector in g.pieSectors {
            context.fill(sector.fill, with: .color(StudioStyle.color(sector.type).opacity(dark ? 0.94 : 0.88)))
            context.fill(sector.stroke, with: .color(paper.opacity(0.9)))
        }
        for item in g.leftLines.dropFirst(2) {
            context.fill(item.path, with: .color(ink.opacity(item.opacity)))
        }
    }

    private func rightPage(in context: inout GraphicsContext) {
        let g = Self.geometry
        for item in g.rightHeaderLines {
            context.fill(item.path, with: .color(ink.opacity(item.opacity)))
        }
        for row in g.rightRows {
            let accent = StudioStyle.color(row.type)
            context.fill(row.disc, with: .color(accent.opacity(dark ? 0.28 : 0.17)))
            context.fill(row.check, with: .color(accent))
            context.fill(row.primary, with: .color(ink.opacity(0.42)))
            context.fill(row.secondary, with: .color(ink.opacity(0.20)))
        }
        context.fill(g.rightAccentLine, with: .color(StudioStyle.color("collaborate").opacity(0.45)))
    }

    private func planningNote(in context: inout GraphicsContext) {
        var note = context
        note.translateBy(x: 100, y: 19)
        note.rotate(by: .degrees(8))
        let shape = Path(roundedRect: CGRect(x: 0, y: 0, width: 88, height: 92), cornerRadius: 5)
        var castShadow = note
        castShadow.addFilter(.shadow(color: .black.opacity(dark ? 0.15 : 0.07), radius: 5, x: 0, y: 3))
        castShadow.fill(shape, with: .color(Color(hex: dark ? 0x594f48 : 0xf3e7cc)))
        var headline = Path()
        headline.move(to: CGPoint(x: 13, y: 17)); headline.addLine(to: CGPoint(x: 47, y: 17))
        note.stroke(headline, with: .color(Color(hex: dark ? 0xe2c38a : 0xa88d53).opacity(0.8)),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        for (row, width) in [59.0, 48, 55].enumerated() {
            var line = Path()
            let y = 29.0 + Double(row) * 9
            line.move(to: CGPoint(x: 13, y: y)); line.addLine(to: CGPoint(x: 13 + width, y: y))
            note.stroke(line, with: .color(ink.opacity(0.20)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
    }

    private func bookmark(in context: inout GraphicsContext) {
        let x: CGFloat = 190
        let y: CGFloat = 153
        var ribbon = Path()
        ribbon.move(to: CGPoint(x: x, y: y))
        ribbon.addLine(to: CGPoint(x: x + 9, y: y))
        ribbon.addLine(to: CGPoint(x: x + 9, y: y + 38))
        ribbon.addLine(to: CGPoint(x: x + 4.5, y: y + 34))
        ribbon.addLine(to: CGPoint(x: x, y: y + 38))
        ribbon.closeSubpath()
        context.fill(ribbon, with: .linearGradient(Gradient(colors: [StudioStyle.color("investigate"), Color(hex: 0xd66f74)]),
                     startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x + 9, y: y + 38)))
    }

    private func drawingPencil(in context: inout GraphicsContext) {
        var pencil = context
        pencil.translateBy(x: 321, y: 71)
        pencil.rotate(by: .degrees(12))
        var silhouette = Path(roundedRect: CGRect(x: 0, y: -8, width: 8.5, height: 115), cornerRadius: 3)
        var tip = Path()
        tip.move(to: CGPoint(x: 0, y: 107)); tip.addLine(to: CGPoint(x: 4.25, y: 121))
        tip.addLine(to: CGPoint(x: 8.5, y: 107)); tip.closeSubpath()
        silhouette.addPath(tip)
        var castShadow = pencil
        castShadow.addFilter(.shadow(color: .black.opacity(dark ? 0.30 : 0.18), radius: 2.5, x: 2.5, y: 3))
        castShadow.fill(silhouette, with: .color(Color(hex: 0xe5ae43)))
        pencil.fill(Path(CGRect(x: 0, y: 5, width: 8.5, height: 102)),
                    with: .linearGradient(Gradient(stops: [
                        .init(color: Color(hex: 0xe1a63e), location: 0),
                        .init(color: Color(hex: 0xf9ce70), location: 0.32),
                        .init(color: Color(hex: 0xf0b94f), location: 0.55),
                        .init(color: Color(hex: 0xd89a32), location: 1)
                    ]), startPoint: .zero, endPoint: CGPoint(x: 8.5, y: 0)))
        pencil.fill(Path(roundedRect: CGRect(x: 0, y: -8, width: 8.5, height: 13), cornerRadius: 3),
                    with: .linearGradient(Gradient(colors: [Color(hex: 0xeea69e), Color(hex: 0xd8827e)]),
                        startPoint: .zero, endPoint: CGPoint(x: 8.5, y: 0)))
        pencil.fill(Path(CGRect(x: 0, y: 2, width: 8.5, height: 6)),
                    with: .linearGradient(Gradient(colors: [Color(hex: 0xaebac3), Color(hex: 0xf5f6ef), Color(hex: 0xa8b5bc)]),
                        startPoint: .zero, endPoint: CGPoint(x: 8.5, y: 0)))
        pencil.fill(tip, with: .color(Color(hex: 0xe4c5a0)))
        var graphite = Path()
        graphite.move(to: CGPoint(x: 2.9, y: 116.5)); graphite.addLine(to: CGPoint(x: 4.25, y: 121))
        graphite.addLine(to: CGPoint(x: 5.6, y: 116.5)); graphite.closeSubpath()
        pencil.fill(graphite, with: .color(Color(hex: 0x475260)))
    }
}
