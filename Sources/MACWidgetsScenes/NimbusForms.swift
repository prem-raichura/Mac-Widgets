import MACWidgetsCore
import SceneKit
import simd

/// The Forms as blend shapes: each one is the body's own triangles moved by `PetForm.place`, built the first time
/// it is needed and kept per Shape. At most two are on the body at once (the one it leaves and the one it takes).
@MainActor enum NimbusForms {
    private static var targets: [PetShape: [PetForm: SCNGeometry]] = [:]

    /// The blend shape for `form` on `shape`'s body (`mesh` is that body's triangles, three points each).
    static func target(_ form: PetForm, shape: PetShape, mesh: (vertices: [SIMD3<Float>], normals: [SIMD3<Float>])) -> SCNGeometry {
        if let made = targets[shape]?[form] { return made }
        let moved = place(form, shape: shape, mesh: mesh)
        let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: moved.vertices.map { SCNVector3($0) }),
                                             SCNGeometrySource(normals: moved.normals.map { SCNVector3($0) })],
                                   elements: [SCNGeometryElement(indices: Array(0..<UInt32(moved.vertices.count)), primitiveType: .triangles)])
        targets[shape, default: [:]][form] = geometry
        return geometry
    }

    /// The moved points, with smooth normals: points that were one point on the body share one normal.
    nonisolated static func place(_ form: PetForm, shape: PetShape, mesh: (vertices: [SIMD3<Float>], normals: [SIMD3<Float>]))
        -> (vertices: [SIMD3<Float>], normals: [SIMD3<Float>]) {
        let frame = PetFormFrame(shape)
        let vertices = zip(mesh.vertices, mesh.normals).map { form.place($0, normal: $1, in: frame) }
        func key(_ v: SIMD3<Float>) -> SIMD3<Int32> { SIMD3<Int32>((v * 8000).rounded(.toNearestOrEven)) }
        var sums: [SIMD3<Int32>: SIMD3<Float>] = [:]
        sums.reserveCapacity(vertices.count / 3)
        var faces: [SIMD3<Float>] = []
        faces.reserveCapacity(vertices.count / 3)
        for t in stride(from: 0, to: vertices.count - 2, by: 3) {
            let n = simd_cross(vertices[t + 1] - vertices[t], vertices[t + 2] - vertices[t])
            faces.append(n)
            for i in t..<(t + 3) { sums[key(mesh.vertices[i]), default: .zero] += n }
        }
        let normals = mesh.vertices.enumerated().map { i, v -> SIMD3<Float> in
            let n = sums[key(v)] ?? faces[i / 3]
            let length = simd_length(n)
            return length > 1e-9 ? n / length : mesh.normals[i]
        }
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
