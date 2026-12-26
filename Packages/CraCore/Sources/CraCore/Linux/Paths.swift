#if !canImport(CoreGraphics)
import Foundation

public enum CGPathFillRule: Sendable { case winding, evenOdd }

/// `CGPath` and `CGMutablePath` for systems without CoreGraphics: the calls CraCore's layout code makes, kept as a list
/// of segments. Arcs become cubic curves, as CoreGraphics stores them. Stroking a path into an outline and combining
/// paths (`copy(strokingWithWidth:)`, `union`) aren't here: the two places that need them are Mac-only for now.
public class CGPath: Equatable, @unchecked Sendable {
    public enum Segment: Equatable, Sendable {
        case move(CGPoint)
        case line(CGPoint)
        case quad(to: CGPoint, control: CGPoint)
        case curve(to: CGPoint, control1: CGPoint, control2: CGPoint)
        case close
    }

    public fileprivate(set) var segments: [Segment]
    fileprivate var start = CGPoint.zero

    fileprivate init(segments: [Segment]) { self.segments = segments }

    public convenience init(rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) {
        let path = CGMutablePath()
        path.addRect(rect, transform: transform?.pointee ?? .identity)
        self.init(segments: path.segments)
    }

    public convenience init(roundedRect rect: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat,
                            transform: UnsafePointer<CGAffineTransform>?) {
        let path = CGMutablePath()
        path.addRoundedRect(in: rect, cornerWidth: cornerWidth, cornerHeight: cornerHeight,
                            transform: transform?.pointee ?? .identity)
        self.init(segments: path.segments)
    }

    public convenience init(ellipseIn rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) {
        let path = CGMutablePath()
        path.addEllipse(in: rect, transform: transform?.pointee ?? .identity)
        self.init(segments: path.segments)
    }

    public static func == (a: CGPath, b: CGPath) -> Bool { a.segments == b.segments }

    public var isEmpty: Bool { segments.isEmpty }

    public var currentPoint: CGPoint {
        var point = CGPoint.zero, first = CGPoint.zero
        for segment in segments {
            switch segment {
            case .move(let p): point = p; first = p
            case .line(let p): point = p
            case .quad(let p, _): point = p
            case .curve(let p, _, _): point = p
            case .close: point = first
            }
        }
        return point
    }

    /// CoreGraphics cuts one shape out of another here. Without it the two outlines go into one path: filled
    /// even-odd that draws the same picture when `other` lies wholly inside this path, which is how CraCore's icons
    /// use it. A caller that needs the true geometry (overlapping shapes, a nonzero fill) is open work on Linux.
    public func subtracting(_ other: CGPath) -> CGPath { CGPath(segments: segments + other.segments) }

    /// Both outlines in one path: filled nonzero, that draws their union when both run the same way round.
    public func union(_ other: CGPath) -> CGPath { CGPath(segments: segments + other.segments) }

    /// Whether `point` is inside the filled path, curves followed as short lines.
    public func contains(_ point: CGPoint, using rule: CGPathFillRule = .winding,
                         transform: CGAffineTransform = .identity) -> Bool {
        let target = point.applying(transform)
        var winding = 0, crossings = 0
        var current = CGPoint.zero, first = CGPoint.zero
        func edge(_ a: CGPoint, _ b: CGPoint) {
            guard (a.y <= target.y) != (b.y <= target.y) else { return }
            let x = a.x + (target.y - a.y) / (b.y - a.y) * (b.x - a.x)
            guard x > target.x else { return }
            crossings += 1
            winding += b.y > a.y ? 1 : -1
        }
        func curve(_ at: (CGFloat) -> CGPoint) {
            var from = current
            for i in 1...32 { let to = at(CGFloat(i) / 32); edge(from, to); from = to }
        }
        for segment in segments {
            switch segment {
            case .move(let p):
                edge(current, first); current = p; first = p
            case .line(let p):
                edge(current, p); current = p
            case .quad(let p, let c):
                let s = current
                curve { t in
                    let u = 1 - t
                    return CGPoint(x: u * u * s.x + 2 * u * t * c.x + t * t * p.x, y: u * u * s.y + 2 * u * t * c.y + t * t * p.y)
                }
                current = p
            case .curve(let p, let c1, let c2):
                let s = current
                curve { t in
                    let u = 1 - t, a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                    return CGPoint(x: a * s.x + b * c1.x + c * c2.x + d * p.x, y: a * s.y + b * c1.y + c * c2.y + d * p.y)
                }
                current = p
            case .close:
                edge(current, first); current = first
            }
        }
        edge(current, first)
        return rule == .winding ? winding != 0 : crossings % 2 == 1
    }

    public func copy() -> CGPath? { CGPath(segments: segments) }
    public func mutableCopy() -> CGMutablePath? { CGMutablePath(segments: segments) }

    public func copy(using transform: UnsafePointer<CGAffineTransform>?) -> CGPath? {
        guard let t = transform?.pointee else { return copy() }
        return CGPath(segments: segments.map { $0.applying(t) })
    }

    /// The box around the path's own points, curves followed along their length (CoreGraphics' `boundingBoxOfPath`).
    public var boundingBoxOfPath: CGRect { box(controlPoints: false) }
    /// The box around every point, control points too (CoreGraphics' `boundingBox`).
    public var boundingBox: CGRect { box(controlPoints: true) }

    private func box(controlPoints: Bool) -> CGRect {
        var points: [CGPoint] = [], current = CGPoint.zero, first = CGPoint.zero
        for segment in segments {
            switch segment {
            case .move(let p): points.append(p); current = p; first = p
            case .line(let p): points.append(p); current = p
            case .quad(let p, let c):
                if controlPoints { points += [c, p] } else {
                    points += (1...24).map { i in
                        let t = CGFloat(i) / 24, u = 1 - t
                        return CGPoint(x: u * u * current.x + 2 * u * t * c.x + t * t * p.x,
                                       y: u * u * current.y + 2 * u * t * c.y + t * t * p.y)
                    }
                }
                current = p
            case .curve(let p, let c1, let c2):
                if controlPoints { points += [c1, c2, p] } else {
                    points += (1...24).map { i in
                        let t = CGFloat(i) / 24, u = 1 - t
                        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                        return CGPoint(x: a * current.x + b * c1.x + c * c2.x + d * p.x,
                                       y: a * current.y + b * c1.y + c * c2.y + d * p.y)
                    }
                }
                current = p
            case .close: current = first
            }
        }
        guard let one = points.first else { return .null }
        var minX = one.x, maxX = one.x, minY = one.y, maxY = one.y
        for p in points { minX = min(minX, p.x); maxX = max(maxX, p.x); minY = min(minY, p.y); maxY = max(maxY, p.y) }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

extension CGPath.Segment {
    fileprivate func applying(_ t: CGAffineTransform) -> CGPath.Segment {
        switch self {
        case .move(let p): .move(p.applying(t))
        case .line(let p): .line(p.applying(t))
        case .quad(let p, let c): .quad(to: p.applying(t), control: c.applying(t))
        case .curve(let p, let c1, let c2): .curve(to: p.applying(t), control1: c1.applying(t), control2: c2.applying(t))
        case .close: .close
        }
    }
}

public final class CGMutablePath: CGPath, @unchecked Sendable {
    public init() { super.init(segments: []) }
    fileprivate override init(segments: [Segment]) { super.init(segments: segments) }

    public func move(to point: CGPoint, transform: CGAffineTransform = .identity) {
        let p = point.applying(transform)
        segments.append(.move(p)); start = p
    }

    public func addLine(to point: CGPoint, transform: CGAffineTransform = .identity) {
        segments.append(.line(point.applying(transform)))
    }

    public func addLines(between points: [CGPoint], transform: CGAffineTransform = .identity) {
        guard let first = points.first else { return }
        move(to: first, transform: transform)
        for point in points.dropFirst() { addLine(to: point, transform: transform) }
    }

    public func addQuadCurve(to end: CGPoint, control: CGPoint, transform: CGAffineTransform = .identity) {
        segments.append(.quad(to: end.applying(transform), control: control.applying(transform)))
    }

    public func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint, transform: CGAffineTransform = .identity) {
        segments.append(.curve(to: end.applying(transform), control1: control1.applying(transform),
                               control2: control2.applying(transform)))
    }

    public func closeSubpath() { segments.append(.close) }

    public func addRect(_ rect: CGRect, transform: CGAffineTransform = .identity) {
        move(to: CGPoint(x: rect.minX, y: rect.minY), transform: transform)
        addLine(to: CGPoint(x: rect.maxX, y: rect.minY), transform: transform)
        addLine(to: CGPoint(x: rect.maxX, y: rect.maxY), transform: transform)
        addLine(to: CGPoint(x: rect.minX, y: rect.maxY), transform: transform)
        closeSubpath()
    }

    public func addEllipse(in rect: CGRect, transform: CGAffineTransform = .identity) {
        let unit = CGAffineTransform(a: rect.width / 2, b: 0, c: 0, d: rect.height / 2, tx: rect.midX, ty: rect.midY)
        let t = unit.concatenating(transform)
        move(to: CGPoint(x: 1, y: 0), transform: t)
        arc(center: .zero, radius: 1, from: 0, sweep: 2 * .pi, transform: t)
        closeSubpath()
    }

    public func addRoundedRect(in rect: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat,
                               transform: CGAffineTransform = .identity) {
        let w = min(cornerWidth, rect.width / 2), h = min(cornerHeight, rect.height / 2)
        guard w > 0, h > 0 else { addRect(rect, transform: transform); return }
        // A corner is a quarter of an ellipse: the unit quarter circle scaled to w by h.
        func corner(_ cx: CGFloat, _ cy: CGFloat, from angle: CGFloat) {
            let t = CGAffineTransform(a: w, b: 0, c: 0, d: h, tx: cx, ty: cy).concatenating(transform)
            arc(center: .zero, radius: 1, from: angle, sweep: .pi / 2, transform: t)
        }
        move(to: CGPoint(x: rect.maxX, y: rect.midY), transform: transform)
        addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - h), transform: transform)
        corner(rect.maxX - w, rect.maxY - h, from: 0)
        addLine(to: CGPoint(x: rect.minX + w, y: rect.maxY), transform: transform)
        corner(rect.minX + w, rect.maxY - h, from: .pi / 2)
        addLine(to: CGPoint(x: rect.minX, y: rect.minY + h), transform: transform)
        corner(rect.minX + w, rect.minY + h, from: .pi)
        addLine(to: CGPoint(x: rect.maxX - w, y: rect.minY), transform: transform)
        corner(rect.maxX - w, rect.minY + h, from: 3 * .pi / 2)
        closeSubpath()
    }

    public func addPath(_ path: CGPath, transform: CGAffineTransform = .identity) {
        segments += path.segments.map { $0.applying(transform) }
    }

    /// An arc of a circle, joined to the current point by a line as CoreGraphics does. `clockwise` is in a y-up
    /// space, as CoreGraphics' own.
    public func addArc(center: CGPoint, radius: CGFloat, startAngle: CGFloat, endAngle: CGFloat, clockwise: Bool,
                       transform: CGAffineTransform = .identity) {
        var sweep = endAngle - startAngle
        if clockwise {
            while sweep > 0 { sweep -= 2 * .pi }
            if sweep < -2 * .pi { sweep = -2 * .pi }
        } else {
            while sweep < 0 { sweep += 2 * .pi }
            if sweep > 2 * .pi { sweep = 2 * .pi }
        }
        let first = CGPoint(x: center.x + radius * CGFloat(cos(Double(startAngle))),
                            y: center.y + radius * CGFloat(sin(Double(startAngle))))
        if isEmpty { move(to: first, transform: transform) } else { addLine(to: first, transform: transform) }
        arc(center: center, radius: radius, from: startAngle, sweep: sweep, transform: transform)
    }

    /// The arc of `radius` that touches the line from the current point to `tangent1End` and the line from there to
    /// `tangent2End`, with a line up to where it starts.
    public func addArc(tangent1End: CGPoint, tangent2End: CGPoint, radius: CGFloat,
                       transform: CGAffineTransform = .identity) {
        guard !isEmpty else { move(to: tangent1End, transform: transform); return }
        // Work in the caller's space: the current point is stored transformed.
        let p0 = currentPoint.applying(transform.inverted()), p1 = tangent1End, p2 = tangent2End
        let v1 = CGPoint(x: p0.x - p1.x, y: p0.y - p1.y), v2 = CGPoint(x: p2.x - p1.x, y: p2.y - p1.y)
        let l1 = (v1.x * v1.x + v1.y * v1.y).squareRoot(), l2 = (v2.x * v2.x + v2.y * v2.y).squareRoot()
        let cross = v1.x * v2.y - v1.y * v2.x
        guard radius > 0, l1 > 0, l2 > 0, abs(cross) > 1e-9 * l1 * l2 else {
            addLine(to: p1, transform: transform)
            return
        }
        let u1 = CGPoint(x: v1.x / l1, y: v1.y / l1), u2 = CGPoint(x: v2.x / l2, y: v2.y / l2)
        let cosine = max(-1, min(1, u1.x * u2.x + u1.y * u2.y))
        let half = CGFloat(acos(Double(cosine))) / 2
        let reach = radius / CGFloat(tan(Double(half)))
        let t1 = CGPoint(x: p1.x + u1.x * reach, y: p1.y + u1.y * reach)
        let t2 = CGPoint(x: p1.x + u2.x * reach, y: p1.y + u2.y * reach)
        let bisector = CGPoint(x: u1.x + u2.x, y: u1.y + u2.y)
        let bl = (bisector.x * bisector.x + bisector.y * bisector.y).squareRoot()
        let distance = radius / CGFloat(sin(Double(half)))
        let center = CGPoint(x: p1.x + bisector.x / bl * distance, y: p1.y + bisector.y / bl * distance)
        let a1 = CGFloat(atan2(Double(t1.y - center.y), Double(t1.x - center.x)))
        let a2 = CGFloat(atan2(Double(t2.y - center.y), Double(t2.x - center.x)))
        var sweep = a2 - a1
        while sweep > .pi { sweep -= 2 * .pi }
        while sweep < -.pi { sweep += 2 * .pi }
        addLine(to: t1, transform: transform)
        arc(center: center, radius: radius, from: a1, sweep: sweep, transform: transform)
    }

    /// Cubic curves along a circle from `from`, `sweep` radians round (either sign), a quarter turn at most each.
    private func arc(center: CGPoint, radius: CGFloat, from: CGFloat, sweep: CGFloat, transform: CGAffineTransform) {
        guard sweep != 0 else { return }
        let pieces = max(1, Int((abs(sweep) / (.pi / 2)).rounded(.up)))
        let step = sweep / CGFloat(pieces)
        let k = 4 / 3 * CGFloat(tan(Double(step) / 4))
        func at(_ angle: CGFloat) -> (point: CGPoint, tangent: CGPoint) {
            let c = CGFloat(cos(Double(angle))), s = CGFloat(sin(Double(angle)))
            return (CGPoint(x: center.x + radius * c, y: center.y + radius * s), CGPoint(x: -radius * s, y: radius * c))
        }
        for i in 0..<pieces {
            let a = at(from + CGFloat(i) * step), b = at(from + CGFloat(i + 1) * step)
            addCurve(to: b.point,
                     control1: CGPoint(x: a.point.x + k * a.tangent.x, y: a.point.y + k * a.tangent.y),
                     control2: CGPoint(x: b.point.x - k * b.tangent.x, y: b.point.y - k * b.tangent.y),
                     transform: transform)
        }
    }
}
#endif
