import SceneKit
import UIKit

/// Math and procedural geometry helpers for building accurate, zero-dependency 3D virus structures.
enum ProceduralGeometry {

    /// Generates evenly distributed unit vectors on a sphere using the Fibonacci lattice.
    static func fibonacciSpherePoints(count: Int) -> [SCNVector3] {
        guard count > 0 else { return [] }
        let goldenAngle = Float.pi * (3.0 - sqrt(5.0))
        var result: [SCNVector3] = []
        result.reserveCapacity(count)

        for i in 0..<count {
            let y = 1.0 - (Float(i) / Float(max(1, count - 1))) * 2.0
            let radius = sqrt(max(0.0, 1.0 - y * y))
            let theta = goldenAngle * Float(i)
            let x = cos(theta) * radius
            let z = sin(theta) * radius
            result.append(normalize(SCNVector3(x, y, z)))
        }
        return result
    }

    /// Returns the 12 normalized vertices of a regular icosahedron.
    static func icosahedronVertices() -> [SCNVector3] {
        let phi: Float = (1.0 + sqrt(5.0)) / 2.0
        let raw: [SCNVector3] = [
            SCNVector3(-1,  phi, 0), SCNVector3( 1,  phi, 0), SCNVector3(-1, -phi, 0), SCNVector3( 1, -phi, 0),
            SCNVector3( 0, -1,  phi), SCNVector3( 0,  1,  phi), SCNVector3( 0, -1, -phi), SCNVector3( 0,  1, -phi),
            SCNVector3( phi, 0, -1), SCNVector3( phi, 0,  1), SCNVector3(-phi, 0, -1), SCNVector3(-phi, 0,  1)
        ]
        return raw.map { normalize($0) }
    }

    /// Builds a crisp flat-shaded regular icosahedron geometry (optionally elongated along Y for T4 phage head).
    static func makeIcosahedron(radius: Float, yStretch: Float = 1.0, material: SCNMaterial) -> SCNGeometry {
        let verts = icosahedronVertices().map {
            SCNVector3($0.x * radius, $0.y * radius * yStretch, $0.z * radius)
        }
        let faces: [(Int, Int, Int)] = [
            (0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11),
            (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
            (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9),
            (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)
        ]

        // Duplicate vertices per face so flat shading reveals crisp geometric facets.
        var expandedPositions: [SCNVector3] = []
        var expandedNormals: [SCNVector3] = []
        var indices: [UInt16] = []

        for (i0, i1, i2) in faces {
            let v0 = verts[i0]
            let v1 = verts[i1]
            let v2 = verts[i2]
            let e1 = subtract(v1, v0)
            let e2 = subtract(v2, v0)
            let n = normalize(cross(e1, e2))

            let base = UInt16(expandedPositions.count)
            expandedPositions.append(contentsOf: [v0, v1, v2])
            expandedNormals.append(contentsOf: [n, n, n])
            indices.append(contentsOf: [base, base + 1, base + 2])
        }

        let posSource = SCNGeometrySource(vertices: expandedPositions)
        let normSource = SCNGeometrySource(normals: expandedNormals)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geom = SCNGeometry(sources: [posSource, normSource], elements: [element])
        geom.materials = [material]
        return geom
    }

    /// Builds a smooth tubular helix node (used for RNA/DNA coils and helical nucleocapsids).
    static func makeHelixNode(
        turns: Float,
        radius: Float,
        height: Float,
        tubeRadius: CGFloat,
        segments: Int,
        material: SCNMaterial,
        partTag: String
    ) -> SCNNode {
        let container = SCNNode()
        container.name = partTag
        var prevPoint: SCNVector3?

        for i in 0...segments {
            let t = Float(i) / Float(segments)
            let angle = t * turns * 2.0 * Float.pi
            let x = cos(angle) * radius
            let z = sin(angle) * radius
            let y = (t - 0.5) * height
            let current = SCNVector3(x, y, z)

            if let prev = prevPoint {
                let segNode = makeSegmentCylinder(from: prev, to: current, radius: tubeRadius, material: material)
                segNode.name = partTag
                container.addChildNode(segNode)
            }
            prevPoint = current
        }
        return container
    }

    /// Builds a cylinder segment connecting two 3D points.
    static func makeSegmentCylinder(from a: SCNVector3, to b: SCNVector3, radius: CGFloat, material: SCNMaterial) -> SCNNode {
        let diff = subtract(b, a)
        let len = length(diff)
        let cyl = SCNCylinder(radius: radius, height: CGFloat(max(len, 0.001)))
        cyl.radialSegmentCount = 10
        cyl.materials = [material]
        let node = SCNNode(geometry: cyl)
        node.position = SCNVector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5)
        node.orientation = quaternion(fromYAxisTo: normalize(diff))
        return node
    }

    /// Builds a circular or partial arc ring out of tubular segments (used for HBV partial dsDNA rcDNA).
    static func makeArcRingNode(
        radius: Float,
        startAngle: Float,
        endAngle: Float,
        tubeRadius: CGFloat,
        segments: Int,
        material: SCNMaterial,
        partTag: String
    ) -> SCNNode {
        let container = SCNNode()
        container.name = partTag
        var prev: SCNVector3?

        for i in 0...segments {
            let t = Float(i) / Float(segments)
            let a = startAngle + (endAngle - startAngle) * t
            let pt = SCNVector3(cos(a) * radius, 0, sin(a) * radius)
            if let p = prev {
                let seg = makeSegmentCylinder(from: p, to: pt, radius: tubeRadius, material: material)
                seg.name = partTag
                container.addChildNode(seg)
            }
            prev = pt
        }
        return container
    }

    /// Computes an orientation quaternion rotating the local +Y axis to align with a unit target vector.
    static func quaternion(fromYAxisTo target: SCNVector3) -> SCNQuaternion {
        let up = SCNVector3(0, 1, 0)
        let t = normalize(target)
        let dotVal = dot(up, t)

        if dotVal > 0.9999 {
            return SCNQuaternion(0, 0, 0, 1)
        }
        if dotVal < -0.9999 {
            return SCNQuaternion(1, 0, 0, 0)
        }

        let axis = normalize(cross(up, t))
        let angle = acos(max(-1.0, min(1.0, dotVal)))
        let half = angle * 0.5
        let s = sin(half)
        return SCNQuaternion(axis.x * s, axis.y * s, axis.z * s, cos(half))
    }

    /// Creates a bio-microscopy glowing PBR material.
    static func bioMaterial(
        hex: UInt32,
        opacity: CGFloat = 1.0,
        roughness: CGFloat = 0.35,
        metalness: CGFloat = 0.15,
        emissionIntensity: CGFloat = 0.22,
        doubleSided: Bool = false
    ) -> SCNMaterial {
        let mat = SCNMaterial()
        let baseColor = uiColor(hex: hex)
        mat.lightingModel = .physicallyBased
        mat.diffuse.contents = baseColor
        mat.roughness.contents = roughness
        mat.metalness.contents = metalness
        mat.emission.contents = baseColor
        mat.emission.intensity = emissionIntensity
        mat.transparency = opacity
        mat.isDoubleSided = doubleSided
        if opacity < 0.99 {
            mat.writesToDepthBuffer = false
        }
        return mat
    }

    static func uiColor(hex: UInt32, alpha: CGFloat = 1.0) -> UIColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: alpha)
    }

    // MARK: - Vector Math

    static func subtract(_ a: SCNVector3, _ b: SCNVector3) -> SCNVector3 {
        SCNVector3(a.x - b.x, a.y - b.y, a.z - b.z)
    }

    static func add(_ a: SCNVector3, _ b: SCNVector3) -> SCNVector3 {
        SCNVector3(a.x + b.x, a.y + b.y, a.z + b.z)
    }

    static func scale(_ v: SCNVector3, _ s: Float) -> SCNVector3 {
        SCNVector3(v.x * s, v.y * s, v.z * s)
    }

    static func dot(_ a: SCNVector3, _ b: SCNVector3) -> Float {
        a.x * b.x + a.y * b.y + a.z * b.z
    }

    static func cross(_ a: SCNVector3, _ b: SCNVector3) -> SCNVector3 {
        SCNVector3(
            a.y * b.z - a.z * b.y,
            a.z * b.x - a.x * b.z,
            a.x * b.y - a.y * b.x
        )
    }

    static func length(_ v: SCNVector3) -> Float {
        sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
    }

    static func normalize(_ v: SCNVector3) -> SCNVector3 {
        let l = length(v)
        guard l > 1e-6 else { return SCNVector3(0, 1, 0) }
        return SCNVector3(v.x / l, v.y / l, v.z / l)
    }
}
