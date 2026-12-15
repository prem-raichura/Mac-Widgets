import MACWidgetsCore
import SceneKit
import simd

/// The Forms as blend shapes: each one is the body's own triangles moved by `PetForm.place`, built the first time
/// it is needed and kept per Shape. At most two are on the body at once (the one it leaves and the one it takes).
@MainActor enum NimbusForms {
    private static var targets: [PetShape: [PetForm: SCNGeometry]] = [:]
    /// Newest last. Kept to six Forms per Shape: a target still on a body lives on with it.
    private static var order: [PetShape: [PetForm]] = [:]
    static let kept = 6

    typealias Mesh = (vertices: [SIMD3<Float>], normals: [SIMD3<Float>], indices: [UInt32])

    /// How many Forms are kept for `shape`.
    static func cached(_ shape: PetShape) -> Int { targets[shape]?.count ?? 0 }

    /// The blend shape for `form` on `shape`'s body (`mesh` is that body: shared points and their triangles).
    static func target(_ form: PetForm, shape: PetShape, mesh: Mesh) -> SCNGeometry {
        if let made = targets[shape]?[form] {
            order[shape]?.removeAll { $0 == form }; order[shape, default: []].append(form)
            return made
        }
        let moved = place(form, shape: shape, mesh: mesh)
        let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: moved.vertices.map { SCNVector3($0) }),
                                             SCNGeometrySource(normals: moved.normals.map { SCNVector3($0) })],
                                   elements: [SCNGeometryElement(indices: mesh.indices, primitiveType: .triangles)])
        targets[shape, default: [:]][form] = geometry
        order[shape, default: []].append(form)
        while let oldest = order[shape]?.first, (order[shape]?.count ?? 0) > kept {
            order[shape]?.removeFirst(); targets[shape]?[oldest] = nil
        }
        return geometry
    }

    /// The moved points, with smooth normals from the moved triangles around each shared point.
    nonisolated static func place(_ form: PetForm, shape: PetShape, mesh: Mesh) -> (vertices: [SIMD3<Float>], normals: [SIMD3<Float>]) {
        let frame = PetFormFrame(shape)
        let vertices = zip(mesh.vertices, mesh.normals).map { form.place($0, normal: $1, in: frame) }
        var sums = [SIMD3<Float>](repeating: .zero, count: vertices.count)
        for t in stride(from: 0, to: mesh.indices.count - 2, by: 3) {
            let a = Int(mesh.indices[t]), b = Int(mesh.indices[t + 1]), c = Int(mesh.indices[t + 2])
            let n = simd_cross(vertices[b] - vertices[a], vertices[c] - vertices[a])
            sums[a] += n; sums[b] += n; sums[c] += n
        }
        let normals = sums.enumerated().map { i, n in simd_length(n) > 1e-9 ? simd_normalize(n) : mesh.normals[i] }
        return (vertices, normals)
    }

    /// The Forms shown in `rig` and how much of each (the body is what is left).
    static func weights(_ rig: PetRig) -> [(form: PetForm, weight: Float)] {
        var out: [(PetForm, Float)] = []
        let p = Float(rig.formProgress)
        if rig.form != .body { out.append((rig.form, rig.formFrom == rig.form ? 1 : p)) }
        if rig.formFrom != .body && rig.formFrom != rig.form { out.append((rig.formFrom, 1 - p)) }
        return out.filter { abs($0.1) > 1e-4 }
    }

    /// Where the body point `v` is with these Forms showing.
    static func shift(_ v: SIMD3<Float>, _ weights: [(form: PetForm, weight: Float)], shape: PetShape) -> SIMD3<Float> {
        let frame = PetFormFrame(shape)
        return weights.reduce(v) { at, w in at + (w.form.place(v, normal: [0, 0, 1], in: frame) - v) * w.weight }
    }

    /// Where the face's point `v` is with these Forms showing.
    static func face(_ v: SIMD3<Float>, _ weights: [(form: PetForm, weight: Float)], shape: PetShape) -> SIMD3<Float> {
        let frame = PetFormFrame(shape)
        return weights.reduce(v) { at, w in at + (w.form.faceAt(v, in: frame) - v) * w.weight }
    }

    /// 1 on the body; each Form pulls it toward its own value.
    static func blend(_ weights: [(form: PetForm, weight: Float)], _ value: (PetForm) -> Float) -> Float {
        weights.reduce(1) { $0 + (value($1.form) - 1) * $1.weight }
    }
}
