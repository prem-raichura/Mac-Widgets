import Foundation
import simd

/// One smooth surface from overlapping balls (a smooth union), cut into triangles once and kept.
public enum CloudMesh {
    public static let smoothness: Float = 0.16

    /// The distance from a point to the surface: negative inside.
    public static func distance(puffs: [(SIMD3<Float>, Float)], to p: SIMD3<Float>, smoothness k: Float = smoothness) -> Float {
        var d: Float = 1e9
        for (c, r) in puffs {
            let e = simd_length(p - c) - r, h = max(k - abs(d - e), 0) / k
            d = min(d, e) - h * h * k * 0.25
        }
        return d
    }

    /// The same surface with each point stored once: triangles index shared points (about six times fewer points).
    /// Points closer than 1/8000 are one point; triangles that collapse are dropped.
    public static func weld(_ mesh: (vertices: [SIMD3<Float>], normals: [SIMD3<Float>]))
        -> (vertices: [SIMD3<Float>], normals: [SIMD3<Float>], indices: [UInt32]) {
        var index: [SIMD3<Int32>: UInt32] = [:]
        index.reserveCapacity(mesh.vertices.count / 4)
        var vertices: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = []
        indices.reserveCapacity(mesh.vertices.count)
        func id(_ i: Int) -> UInt32 {
            let key = SIMD3<Int32>((mesh.vertices[i] * 8000).rounded(.toNearestOrEven))
            if let known = index[key] { normals[Int(known)] += mesh.normals[i]; return known }
            let new = UInt32(vertices.count)
            index[key] = new; vertices.append(mesh.vertices[i]); normals.append(mesh.normals[i])
            return new
        }
        for t in stride(from: 0, to: mesh.vertices.count - 2, by: 3) {
            let a = id(t), b = id(t + 1), c = id(t + 2)
            if a != b && b != c && a != c { indices += [a, b, c] }
        }
        normals = normals.map { simd_length($0) > 1e-9 ? simd_normalize($0) : SIMD3<Float>(0, 1, 0) }
        return (vertices, normals, indices)
    }

    /// Triangles (three vertices each) with outward normals, from marching tetrahedra on a grid.
    public static func make(puffs: [(SIMD3<Float>, Float)], smoothness k: Float = smoothness, cell: Float = 0.035)
        -> (vertices: [SIMD3<Float>], normals: [SIMD3<Float>]) {
        func sdf(_ p: SIMD3<Float>) -> Float { distance(puffs: puffs, to: p, smoothness: k) }
        func grad(_ p: SIMD3<Float>) -> SIMD3<Float> {
            let e: Float = 0.004
            return simd_normalize([sdf(p + [e, 0, 0]) - sdf(p - [e, 0, 0]), sdf(p + [0, e, 0]) - sdf(p - [0, e, 0]), sdf(p + [0, 0, e]) - sdf(p - [0, 0, e])])
        }
        var lo = SIMD3<Float>(repeating: 1e9), hi = SIMD3<Float>(repeating: -1e9)
        for (c, r) in puffs { lo = simd_min(lo, c - r - 0.15); hi = simd_max(hi, c + r + 0.15) }
        let n = SIMD3<Int>(Int((hi.x - lo.x) / cell) + 1, Int((hi.y - lo.y) / cell) + 1, Int((hi.z - lo.z) / cell) + 1)
        func at(_ i: Int, _ j: Int, _ l: Int) -> SIMD3<Float> { lo + SIMD3<Float>(Float(i), Float(j), Float(l)) * cell }
        var field = [Float](repeating: 0, count: n.x * n.y * n.z)
        for l in 0..<n.z { for j in 0..<n.y { for i in 0..<n.x { field[(l * n.y + j) * n.x + i] = sdf(at(i, j, l)) } } }
        let corners: [SIMD3<Int>] = [[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], [0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]]
        let tets = [[0, 5, 1, 6], [0, 1, 2, 6], [0, 2, 3, 6], [0, 3, 7, 6], [0, 7, 4, 6], [0, 4, 5, 6]]
        var vertices: [SIMD3<Float>] = []
        for l in 0..<(n.z - 1) { for j in 0..<(n.y - 1) { for i in 0..<(n.x - 1) {
            let values = corners.map { field[((l + $0.z) * n.y + j + $0.y) * n.x + i + $0.x] }
            if values.allSatisfy({ $0 < 0 }) || values.allSatisfy({ $0 >= 0 }) { continue }
            let points = corners.map { at(i + $0.x, j + $0.y, l + $0.z) }
            for t in tets {
                let inside = t.filter { values[$0] < 0 }, outside = t.filter { values[$0] >= 0 }
                func cut(_ a: Int, _ b: Int) -> SIMD3<Float> { points[a] + (points[b] - points[a]) * (values[a] / (values[a] - values[b])) }
                var triangles: [[SIMD3<Float>]] = []
                if inside.count == 1 { triangles.append(outside.map { cut(inside[0], $0) }) }
                else if outside.count == 1 { triangles.append(inside.map { cut($0, outside[0]) }) }
                else if inside.count == 2 {
                    let a = cut(inside[0], outside[0]), b = cut(inside[0], outside[1]), c = cut(inside[1], outside[0]), d = cut(inside[1], outside[1])
                    triangles += [[a, b, c], [b, d, c]]
                }
                for var tri in triangles {
                    if simd_dot(simd_cross(tri[1] - tri[0], tri[2] - tri[0]), grad((tri[0] + tri[1] + tri[2]) / 3)) < 0 { tri.swapAt(1, 2) }
                    vertices += tri
                }
            }
        } } }
        return (vertices, vertices.map(grad))
    }

    /// Where the surface is at (x, y), coming from the front.
    public static func frontZ(puffs: [(SIMD3<Float>, Float)], x: Float, y: Float, smoothness k: Float = smoothness) -> Float {
        var z: Float = 3
        while z > -1 {
            if distance(puffs: puffs, to: [x, y, z], smoothness: k) < 0 {
                // Refine between this step and the last.
                var outside = z + 0.004, inside = z
                for _ in 0..<20 { let mid = (outside + inside) / 2; if distance(puffs: puffs, to: [x, y, mid], smoothness: k) < 0 { inside = mid } else { outside = mid } }
                return (outside + inside) / 2
            }
            z -= 0.004
        }
        return 0
    }
}
