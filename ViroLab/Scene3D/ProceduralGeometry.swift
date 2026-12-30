import CoreGraphics
import Foundation
import SceneKit
import UIKit

/// Organic surface micro-texture presets for Cryo-EM PBR materials.
enum OrganicTextureStyle {
    case none
    case cellular   // Lipid bilayer dimpled cellular pores
    case protein    // Tighter granular protein subunit bump
}

/// Math, procedural textures, Cryo-EM shaders, and geometry builders for zero-dependency 3D viruses.
enum ProceduralGeometry {

    // MARK: - Cached Procedural Organic Normal / Roughness & Studio Environment Maps

    private static let textureLock = NSLock()
    private static var _cellularNormalMap: UIImage?
    private static var _cellularRoughnessMap: UIImage?
    private static var _proteinNormalMap: UIImage?
    private static var _proteinRoughnessMap: UIImage?
    private static var _studioEnvironmentMap: UIImage?

    static var cellularNormalMap: UIImage {
        textureLock.lock()
        defer { textureLock.unlock() }
        if let cached = _cellularNormalMap { return cached }
        let (normal, rough) = generateOrganicMaps(size: 256, cellGrid: 9, normalStrength: 3.4, seed: 1337, baseRoughness: 0.34, roughVariance: 0.32)
        _cellularNormalMap = normal
        _cellularRoughnessMap = rough
        return normal
    }

    static var cellularRoughnessMap: UIImage {
        textureLock.lock()
        defer { textureLock.unlock() }
        if let cached = _cellularRoughnessMap { return cached }
        let (normal, rough) = generateOrganicMaps(size: 256, cellGrid: 9, normalStrength: 3.4, seed: 1337, baseRoughness: 0.34, roughVariance: 0.32)
        _cellularNormalMap = normal
        _cellularRoughnessMap = rough
        return rough
    }

    static var proteinNormalMap: UIImage {
        textureLock.lock()
        defer { textureLock.unlock() }
        if let cached = _proteinNormalMap { return cached }
        let (normal, rough) = generateOrganicMaps(size: 256, cellGrid: 15, normalStrength: 2.6, seed: 7919, baseRoughness: 0.24, roughVariance: 0.26)
        _proteinNormalMap = normal
        _proteinRoughnessMap = rough
        return normal
    }

    static var proteinRoughnessMap: UIImage {
        textureLock.lock()
        defer { textureLock.unlock() }
        if let cached = _proteinRoughnessMap { return cached }
        let (normal, rough) = generateOrganicMaps(size: 256, cellGrid: 15, normalStrength: 2.6, seed: 7919, baseRoughness: 0.24, roughVariance: 0.26)
        _proteinNormalMap = normal
        _proteinRoughnessMap = rough
        return rough
    }

    /// Procedural dark Cryo-EM studio environment map providing soft specular softboxes on dark void.
    static var studioEnvironmentMap: UIImage {
        textureLock.lock()
        defer { textureLock.unlock() }
        if let cached = _studioEnvironmentMap { return cached }
        let img = generateStudioEnvironmentMap(width: 256, height: 128)
        _studioEnvironmentMap = img
        return img
    }

    /// Generates tileable 2D Worley/Voronoi cellular dimple heightfield -> tangent-space normal & roughness maps.
    private static func generateOrganicMaps(
        size: Int,
        cellGrid: Int,
        normalStrength: Float,
        seed: UInt32,
        baseRoughness: Float,
        roughVariance: Float
    ) -> (normal: UIImage, roughness: UIImage) {
        // Deterministic feature point per Voronoi grid cell
        var pointsX = [Float](repeating: 0, count: cellGrid * cellGrid)
        var pointsY = [Float](repeating: 0, count: cellGrid * cellGrid)
        for cy in 0..<cellGrid {
            for cx in 0..<cellGrid {
                let idx = cy * cellGrid + cx
                let h1 = hash2D(x: cx, y: cy, seed: seed)
                let h2 = hash2D(x: cx + 31, y: cy + 57, seed: seed ^ 0x9E3779B9)
                pointsX[idx] = 0.14 + h1 * 0.72
                pointsY[idx] = 0.14 + h2 * 0.72
            }
        }

        // Compute seamless cellular heightfield
        var height = [Float](repeating: 0, count: size * size)
        let invSize = Float(cellGrid) / Float(size)
        for y in 0..<size {
            let fy = Float(y) * invSize
            let gy = Int(floorf(fy))
            for x in 0..<size {
                let fx = Float(x) * invSize
                let gx = Int(floorf(fx))

                var d1: Float = 10.0
                var d2: Float = 10.0

                for oy in -1...1 {
                    let ny = ((gy + oy) % cellGrid + cellGrid) % cellGrid
                    for ox in -1...1 {
                        let nx = ((gx + ox) % cellGrid + cellGrid) % cellGrid
                        let cIdx = ny * cellGrid + nx
                        let px = Float(gx + ox) + pointsX[cIdx]
                        let py = Float(gy + oy) + pointsY[cIdx]
                        let dx = fx - px
                        let dy = fy - py
                        let distSq = dx * dx + dy * dy
                        if distSq < d1 {
                            d2 = d1
                            d1 = distSq
                        } else if distSq < d2 {
                            d2 = distSq
                        }
                    }
                }

                let f1 = sqrtf(d1)
                let f2 = sqrtf(d2)
                // Smooth organic dimple + cellular ridge blend
                let edge = min(1.0, max(0.0, (f2 - f1) * 1.35))
                let dimple = max(0.0, 1.0 - f1 * 1.25)
                let ripple = 0.08 * sinf(fx * 6.283185 * 2.0) * cosf(fy * 6.283185 * 2.0)
                height[y * size + x] = min(1.0, max(0.0, dimple * 0.62 + edge * 0.38 + ripple))
            }
        }

        // Build RGBA buffers for normal & roughness maps
        var normalBytes = [UInt8](repeating: 255, count: size * size * 4)
        var roughBytes = [UInt8](repeating: 255, count: size * size * 4)

        for y in 0..<size {
            let ym = (y - 1 + size) % size
            let yp = (y + 1) % size
            for x in 0..<size {
                let xm = (x - 1 + size) % size
                let xp = (x + 1) % size

                let hL = height[y * size + xm]
                let hR = height[y * size + xp]
                let hD = height[ym * size + x]
                let hU = height[yp * size + x]
                let hC = height[y * size + x]

                let dx = (hR - hL) * normalStrength
                let dy = (hU - hD) * normalStrength
                let invLen = 1.0 / sqrtf(dx * dx + dy * dy + 1.0)
                let nx = -dx * invLen
                let ny = -dy * invLen
                let nz = invLen

                let p = (y * size + x) * 4
                normalBytes[p + 0] = UInt8(min(255, max(0, Int((nx * 0.5 + 0.5) * 255.0))))
                normalBytes[p + 1] = UInt8(min(255, max(0, Int((ny * 0.5 + 0.5) * 255.0))))
                normalBytes[p + 2] = UInt8(min(255, max(0, Int((nz * 0.5 + 0.5) * 255.0))))
                normalBytes[p + 3] = 255

                // Crevices are rougher, cellular crowns are slightly glossier/waxy
                let roughVal = min(0.95, max(0.08, baseRoughness + (1.0 - hC) * roughVariance))
                let rv = UInt8(min(255, max(0, Int(roughVal * 255.0))))
                roughBytes[p + 0] = rv
                roughBytes[p + 1] = rv
                roughBytes[p + 2] = rv
                roughBytes[p + 3] = 255
            }
        }

        return (
            makeUIImage(rgbaBytes: normalBytes, width: size, height: size),
            makeUIImage(rgbaBytes: roughBytes, width: size, height: size)
        )
    }

    private static func generateStudioEnvironmentMap(width: Int, height: Int) -> UIImage {
        var bytes = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            let v = Float(y) / Float(max(1, height - 1)) // 0 = top, 1 = bottom
            let elev = (0.5 - v) * Float.pi
            for x in 0..<width {
                let u = Float(x) / Float(max(1, width - 1))
                let azim = u * Float.pi * 2.0

                // Base deep dark microscopy void gradient
                var r: Float = 0.03 + (1.0 - v) * 0.05
                var g: Float = 0.05 + (1.0 - v) * 0.09
                var b: Float = 0.10 + (1.0 - v) * 0.16

                // Overhead cool-white Cryo-EM studio softbox
                let topDot = max(0.0, sinf(elev))
                let softbox = powf(topDot, 6.0) * 0.72
                r += softbox * 0.85
                g += softbox * 0.94
                b += softbox * 1.0

                // Side bioluminescent cyan rim strip
                let side1 = max(0.0, cosf(azim - 1.1) * cosf(elev - 0.18))
                let rim1 = powf(side1, 10.0) * 0.65
                r += rim1 * 0.20
                g += rim1 * 0.85
                b += rim1 * 1.0

                // Opposite subtle warm/violet specular kicker
                let side2 = max(0.0, cosf(azim - 4.3) * cosf(elev + 0.12))
                let rim2 = powf(side2, 12.0) * 0.50
                r += rim2 * 0.75
                g += rim2 * 0.45
                b += rim2 * 0.95

                let idx = (y * width + x) * 4
                bytes[idx + 0] = UInt8(min(255, max(0, Int(r * 255.0))))
                bytes[idx + 1] = UInt8(min(255, max(0, Int(g * 255.0))))
                bytes[idx + 2] = UInt8(min(255, max(0, Int(b * 255.0))))
                bytes[idx + 3] = 255
            }
        }
        return makeUIImage(rgbaBytes: bytes, width: width, height: height)
    }

    private static func hash2D(x: Int, y: Int, seed: UInt32) -> Float {
        var n = UInt32(bitPattern: Int32(x &* 374761393)) ^ UInt32(bitPattern: Int32(y &* 668265263)) ^ seed
        n = (n ^ (n >> 13)) &* 1274126177
        n = n ^ (n >> 16)
        return Float(n & 0x00FFFFFF) / Float(0x01000000)
    }

    private static func makeUIImage(rgbaBytes: [UInt8], width: Int, height: Int) -> UIImage {
        let data = Data(rgbaBytes)
        guard let provider = CGDataProvider(data: data as CFData),
              let cgImage = CGImage(
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: width * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: true,
                  intent: .defaultIntent
              ) else {
            return UIImage()
        }
        return UIImage(cgImage: cgImage)
    }

    // MARK: - Point Distributions & Splines

    /// Generates evenly distributed unit vectors on a sphere using the Fibonacci lattice.
    static func fibonacciSpherePoints(count: Int) -> [SCNVector3] {
        guard count > 0 else { return [] }
        let goldenAngle = Float.pi * (3.0 - sqrtf(5.0))
        var result: [SCNVector3] = []
        result.reserveCapacity(count)

        for i in 0..<count {
            let y = 1.0 - (Float(i) / Float(max(1, count - 1))) * 2.0
            let radius = sqrtf(max(0.0, 1.0 - y * y))
            let theta = goldenAngle * Float(i)
            let x = cosf(theta) * radius
            let z = sinf(theta) * radius
            result.append(normalize(SCNVector3(x, y, z)))
        }
        return result
    }

    /// Returns the 12 normalized vertices of a regular icosahedron.
    static func icosahedronVertices() -> [SCNVector3] {
        let phi: Float = (1.0 + sqrtf(5.0)) / 2.0
        let raw: [SCNVector3] = [
            SCNVector3(-1,  phi, 0), SCNVector3( 1,  phi, 0), SCNVector3(-1, -phi, 0), SCNVector3( 1, -phi, 0),
            SCNVector3( 0, -1,  phi), SCNVector3( 0,  1,  phi), SCNVector3( 0, -1, -phi), SCNVector3( 0,  1, -phi),
            SCNVector3( phi, 0, -1), SCNVector3( phi, 0,  1), SCNVector3(-phi, 0, -1), SCNVector3(-phi, 0,  1)
        ]
        return raw.map { normalize($0) }
    }

    /// The 20 triangular face index triplets of a regular icosahedron.
    static let icosahedronFaces: [(Int, Int, Int)] = [
        (0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11),
        (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
        (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9),
        (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)
    ]

    /// Evaluates a smooth Catmull-Rom 3D spline through control points.
    static func catmullRomSpline(controlPoints: [SCNVector3], samplesPerSegment: Int) -> [SCNVector3] {
        guard controlPoints.count >= 2 else { return controlPoints }
        let n = controlPoints.count
        var result: [SCNVector3] = []
        result.reserveCapacity((n - 1) * samplesPerSegment + 1)

        for i in 0..<(n - 1) {
            let p0 = controlPoints[max(0, i - 1)]
            let p1 = controlPoints[i]
            let p2 = controlPoints[i + 1]
            let p3 = controlPoints[min(n - 1, i + 2)]

            let steps = (i == n - 2) ? samplesPerSegment : (samplesPerSegment - 1)
            for s in 0...steps {
                let t = Float(s) / Float(samplesPerSegment)
                let t2 = t * t
                let t3 = t2 * t
                let x = 0.5 * ((2 * p1.x) + (-p0.x + p2.x) * t + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2 + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3)
                let y = 0.5 * ((2 * p1.y) + (-p0.y + p2.y) * t + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2 + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3)
                let z = 0.5 * ((2 * p1.z) + (-p0.z + p2.z) * t + (2 * p0.z - 5 * p1.z + 4 * p2.z - p3.z) * t2 + (-p0.z + 3 * p1.z - 3 * p2.z + p3.z) * t3)
                result.append(SCNVector3(x, y, z))
            }
        }
        return result
    }

    // MARK: - Procedural 3D Geometries

    /// Builds a crisp flat-shaded regular icosahedron with UVs (optionally elongated along Y for T4 phage head).
    static func makeIcosahedron(radius: Float, yStretch: Float = 1.0, material: SCNMaterial) -> SCNGeometry {
        let verts = icosahedronVertices().map {
            SCNVector3($0.x * radius, $0.y * radius * yStretch, $0.z * radius)
        }

        var expandedPositions: [SCNVector3] = []
        var expandedNormals: [SCNVector3] = []
        var expandedUVs: [CGPoint] = []
        var indices: [UInt16] = []

        for (i0, i1, i2) in icosahedronFaces {
            let v0 = verts[i0]
            let v1 = verts[i1]
            let v2 = verts[i2]
            let e1 = subtract(v1, v0)
            let e2 = subtract(v2, v0)
            let n = normalize(cross(e1, e2))

            let base = UInt16(expandedPositions.count)
            expandedPositions.append(contentsOf: [v0, v1, v2])
            expandedNormals.append(contentsOf: [n, n, n])
            expandedUVs.append(contentsOf: [CGPoint(x: 0.0, y: 0.0), CGPoint(x: 1.0, y: 0.0), CGPoint(x: 0.5, y: 0.866)])
            indices.append(contentsOf: [base, base + 1, base + 2])
        }

        let posSource = SCNGeometrySource(vertices: expandedPositions)
        let normSource = SCNGeometrySource(normals: expandedNormals)
        let uvSource = SCNGeometrySource(textureCoordinates: expandedUVs)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geom = SCNGeometry(sources: [posSource, normSource, uvSource], elements: [element])
        geom.materials = [material]
        return geom
    }

    /// Returns densely packed capsomere positions across all 20 faces & edges of an icosahedron (used for Adenovirus & HBV core).
    static func icosahedronCapsomerePoints(radius: Float, gridSteps: Int = 3) -> [(position: SCNVector3, normal: SCNVector3)] {
        let verts = icosahedronVertices()
        var uniqueKeys: Set<String> = []
        var points: [(SCNVector3, SCNVector3)] = []

        for (i0, i1, i2) in icosahedronFaces {
            let a = verts[i0]
            let b = verts[i1]
            let c = verts[i2]
            for i in 0...gridSteps {
                for j in 0...(gridSteps - i) {
                    let k = gridSteps - i - j
                    // Skip exact vertex positions (reserved for penton bases on Adenovirus)
                    if (i == gridSteps) || (j == gridSteps) || (k == gridSteps) {
                        continue
                    }
                    let wi = Float(i) / Float(gridSteps)
                    let wj = Float(j) / Float(gridSteps)
                    let wk = Float(k) / Float(gridSteps)

                    let flatPt = SCNVector3(
                        a.x * wi + b.x * wj + c.x * wk,
                        a.y * wi + b.y * wj + c.y * wk,
                        a.z * wi + b.z * wj + c.z * wk
                    )
                    let key = "\(Int(roundf(flatPt.x * 40)))_\(Int(roundf(flatPt.y * 40)))_\(Int(roundf(flatPt.z * 40)))"
                    if uniqueKeys.insert(key).inserted {
                        let normal = normalize(flatPt)
                        // Blend flat icosahedral face with slight spherical projection for authentic Cryo-EM geodesic silhouette
                        let pos = SCNVector3(
                            (flatPt.x * 0.72 + normal.x * 0.28) * radius,
                            (flatPt.y * 0.72 + normal.y * 0.28) * radius,
                            (flatPt.z * 0.72 + normal.z * 0.28) * radius
                        )
                        points.append((pos, normal))
                    }
                }
            }
        }
        return points
    }

    /// Builds a single seamless curved tubular mesh along a 3D spine using parallel-transport frames (for Ebola & coiled RNA).
    static func makeSmoothTubeGeometry(
        points: [SCNVector3],
        radius: Float,
        radialSegments: Int = 18,
        capEnds: Bool = true,
        material: SCNMaterial
    ) -> SCNGeometry {
        guard points.count >= 2 else {
            let s = SCNSphere(radius: CGFloat(radius))
            s.materials = [material]
            return s
        }

        let frames = computeParallelTransportFrames(points: points)
        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var indices: [UInt32] = []

        let ringStride = radialSegments + 1
        var arcLen: Float = 0

        for i in 0..<points.count {
            if i > 0 {
                arcLen += length(subtract(points[i], points[i - 1]))
            }
            let p = points[i]
            let (_, nVec, bVec) = frames[i]
            let vCoord = CGFloat(arcLen / max(0.01, radius * 4.5))

            for r in 0...radialSegments {
                let u = Float(r) / Float(radialSegments)
                let angle = u * Float.pi * 2.0
                let ca = cosf(angle)
                let sa = sinf(angle)
                let dir = normalize(add(scale(nVec, ca), scale(bVec, sa)))
                let pos = add(p, scale(dir, radius))
                vertices.append(pos)
                normals.append(dir)
                uvs.append(CGPoint(x: CGFloat(u), y: vCoord))
            }
        }

        for i in 0..<(points.count - 1) {
            let row0 = UInt32(i * ringStride)
            let row1 = UInt32((i + 1) * ringStride)
            for r in 0..<radialSegments {
                let rU = UInt32(r)
                let a = row0 + rU
                let b = row1 + rU
                let c = row1 + rU + 1
                let d = row0 + rU + 1
                indices.append(contentsOf: [a, c, b, a, d, c])
            }
        }

        if capEnds {
            let capRings = 5
            // Start hemispherical cap
            appendHemisphereCap(
                center: points[0],
                outwardAxis: scale(frames[0].tangent, -1.0),
                nVec: frames[0].normal,
                bVec: frames[0].binormal,
                radius: radius,
                radialSegments: radialSegments,
                capRings: capRings,
                flipWinding: true,
                vertices: &vertices,
                normals: &normals,
                uvs: &uvs,
                indices: &indices
            )
            // End hemispherical cap
            let last = points.count - 1
            appendHemisphereCap(
                center: points[last],
                outwardAxis: frames[last].tangent,
                nVec: frames[last].normal,
                bVec: frames[last].binormal,
                radius: radius,
                radialSegments: radialSegments,
                capRings: capRings,
                flipWinding: false,
                vertices: &vertices,
                normals: &normals,
                uvs: &uvs,
                indices: &indices
            )
        }

        let posSource = SCNGeometrySource(vertices: vertices)
        let normSource = SCNGeometrySource(normals: normals)
        let uvSource = SCNGeometrySource(textureCoordinates: uvs)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geom = SCNGeometry(sources: [posSource, normSource, uvSource], elements: [element])
        geom.materials = [material]
        return geom
    }

    private static func appendHemisphereCap(
        center: SCNVector3,
        outwardAxis: SCNVector3,
        nVec: SCNVector3,
        bVec: SCNVector3,
        radius: Float,
        radialSegments: Int,
        capRings: Int,
        flipWinding: Bool,
        vertices: inout [SCNVector3],
        normals: inout [SCNVector3],
        uvs: inout [CGPoint],
        indices: inout [UInt32]
    ) {
        let baseIndex = UInt32(vertices.count)
        let stride = UInt32(radialSegments + 1)

        for ring in 0...capRings {
            let phi = (Float(ring) / Float(capRings)) * (Float.pi * 0.5)
            let cosP = cosf(phi)
            let sinP = sinf(phi)

            for r in 0...radialSegments {
                let u = Float(r) / Float(radialSegments)
                let theta = u * Float.pi * 2.0
                let radial = add(scale(nVec, cosf(theta)), scale(bVec, sinf(theta)))
                let dir = normalize(add(scale(radial, cosP), scale(outwardAxis, sinP)))
                vertices.append(add(center, scale(dir, radius)))
                normals.append(dir)
                uvs.append(CGPoint(x: CGFloat(u), y: CGFloat(ring) / CGFloat(capRings) * 0.25))
            }
        }

        for ring in 0..<capRings {
            let row0 = baseIndex + UInt32(ring) * stride
            let row1 = baseIndex + UInt32(ring + 1) * stride
            for r in 0..<radialSegments {
                let rU = UInt32(r)
                let a = row0 + rU
                let b = row1 + rU
                let c = row1 + rU + 1
                let d = row0 + rU + 1
                if flipWinding {
                    indices.append(contentsOf: [a, b, c, a, c, d])
                } else {
                    indices.append(contentsOf: [a, c, b, a, d, c])
                }
            }
        }
    }

    /// Computes smooth twist-free parallel-transport (Bishop) frames along a 3D polyline.
    static func computeParallelTransportFrames(points: [SCNVector3]) -> [(tangent: SCNVector3, normal: SCNVector3, binormal: SCNVector3)] {
        guard points.count >= 2 else {
            return [(SCNVector3(0, 1, 0), SCNVector3(1, 0, 0), SCNVector3(0, 0, 1))]
        }
        var tangents: [SCNVector3] = []
        tangents.reserveCapacity(points.count)
        for i in 0..<points.count {
            let prev = points[max(0, i - 1)]
            let next = points[min(points.count - 1, i + 1)]
            tangents.append(normalize(subtract(next, prev)))
        }

        var frames: [(SCNVector3, SCNVector3, SCNVector3)] = []
        frames.reserveCapacity(points.count)

        let t0 = tangents[0]
        let ref = abs(t0.y) < 0.9 ? SCNVector3(0, 1, 0) : SCNVector3(1, 0, 0)
        var nVec = normalize(cross(t0, ref))
        var bVec = normalize(cross(t0, nVec))
        frames.append((t0, nVec, bVec))

        for i in 1..<points.count {
            let tPrev = tangents[i - 1]
            let tCurr = tangents[i]
            let rotAxis = cross(tPrev, tCurr)
            let axisLen = length(rotAxis)
            if axisLen > 1e-5 {
                let axis = scale(rotAxis, 1.0 / axisLen)
                let angle = acosf(max(-1.0, min(1.0, dot(tPrev, tCurr))))
                nVec = normalize(rotateVector(nVec, around: axis, angle: angle))
            }
            // Re-orthogonalize
            nVec = normalize(subtract(nVec, scale(tCurr, dot(nVec, tCurr))))
            bVec = normalize(cross(tCurr, nVec))
            frames.append((tCurr, nVec, bVec))
        }
        return frames
    }

    private static func rotateVector(_ v: SCNVector3, around axis: SCNVector3, angle: Float) -> SCNVector3 {
        let c = cosf(angle)
        let s = sinf(angle)
        let term1 = scale(v, c)
        let term2 = scale(cross(axis, v), s)
        let term3 = scale(axis, dot(axis, v) * (1.0 - c))
        return add(add(term1, term2), term3)
    }

    /// Builds a single seamless Cryo-EM bullet geometry (hemispherical dome + cylindrical body + crisp flat base) for Rabies.
    static func makeBulletGeometry(
        radius: Float,
        cylinderHeight: Float,
        radialSegments: Int = 36,
        domeRings: Int = 14,
        material: SCNMaterial
    ) -> SCNGeometry {
        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var indices: [UInt32] = []

        let baseY = -cylinderHeight * 0.5
        let shoulderY = cylinderHeight * 0.5
        let stride = UInt32(radialSegments + 1)

        // Profile rings from flat bottom edge -> cylinder -> hemispherical dome apex
        struct ProfileSample {
            let r: Float
            let y: Float
            let nr: Float
            let ny: Float
            let v: CGFloat
        }

        var profile: [ProfileSample] = []
        let cylRings = 8
        for i in 0...cylRings {
            let t = Float(i) / Float(cylRings)
            let y = baseY + t * cylinderHeight
            profile.append(ProfileSample(r: radius, y: y, nr: 1.0, ny: 0.0, v: CGFloat(t * 0.65)))
        }
        for i in 1...domeRings {
            let phi = (Float(i) / Float(domeRings)) * (Float.pi * 0.5)
            let cosP = cosf(phi)
            let sinP = sinf(phi)
            profile.append(ProfileSample(
                r: radius * cosP,
                y: shoulderY + radius * sinP,
                nr: cosP,
                ny: sinP,
                v: CGFloat(0.65 + (Float(i) / Float(domeRings)) * 0.35)
            ))
        }

        for sample in profile {
            for r in 0...radialSegments {
                let u = Float(r) / Float(radialSegments)
                let theta = u * Float.pi * 2.0
                let ct = cosf(theta)
                let st = sinf(theta)
                vertices.append(SCNVector3(ct * sample.r, sample.y, st * sample.r))
                normals.append(normalize(SCNVector3(ct * sample.nr, sample.ny, st * sample.nr)))
                uvs.append(CGPoint(x: CGFloat(u), y: sample.v))
            }
        }

        for row in 0..<(profile.count - 1) {
            let r0 = UInt32(row) * stride
            let r1 = UInt32(row + 1) * stride
            for r in 0..<radialSegments {
                let rU = UInt32(r)
                let a = r0 + rU
                let b = r1 + rU
                let c = r1 + rU + 1
                let d = r0 + rU + 1
                indices.append(contentsOf: [a, c, b, a, d, c])
            }
        }

        // Crisp flat bottom cap
        let centerIdx = UInt32(vertices.count)
        vertices.append(SCNVector3(0, baseY, 0))
        normals.append(SCNVector3(0, -1, 0))
        uvs.append(CGPoint(x: 0.5, y: 0.5))

        let rimStart = UInt32(vertices.count)
        for r in 0...radialSegments {
            let u = Float(r) / Float(radialSegments)
            let theta = u * Float.pi * 2.0
            let ct = cosf(theta)
            let st = sinf(theta)
            vertices.append(SCNVector3(ct * radius, baseY, st * radius))
            normals.append(SCNVector3(0, -1, 0))
            uvs.append(CGPoint(x: CGFloat(0.5 + ct * 0.5), y: CGFloat(0.5 + st * 0.5)))
        }
        for r in 0..<radialSegments {
            let rU = UInt32(r)
            indices.append(contentsOf: [centerIdx, rimStart + rU, rimStart + rU + 1])
        }

        let posSource = SCNGeometrySource(vertices: vertices)
        let normSource = SCNGeometrySource(normals: normals)
        let uvSource = SCNGeometrySource(textureCoordinates: uvs)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geom = SCNGeometry(sources: [posSource, normSource, uvSource], elements: [element])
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
        var pts: [SCNVector3] = []
        pts.reserveCapacity(segments + 1)
        for i in 0...segments {
            let t = Float(i) / Float(max(1, segments))
            let angle = t * turns * 2.0 * Float.pi
            let x = cosf(angle) * radius
            let z = sinf(angle) * radius
            let y = (t - 0.5) * height
            pts.append(SCNVector3(x, y, z))
        }
        let geom = makeSmoothTubeGeometry(
            points: pts,
            radius: Float(tubeRadius),
            radialSegments: 10,
            capEnds: true,
            material: material
        )
        let node = SCNNode(geometry: geom)
        node.name = partTag
        return node
    }

    /// Builds a cylinder segment connecting two 3D points.
    static func makeSegmentCylinder(from a: SCNVector3, to b: SCNVector3, radius: CGFloat, material: SCNMaterial) -> SCNNode {
        let diff = subtract(b, a)
        let len = length(diff)
        let cyl = SCNCylinder(radius: radius, height: CGFloat(max(len, 0.001)))
        cyl.radialSegmentCount = 12
        cyl.materials = [material]
        let node = SCNNode(geometry: cyl)
        node.position = SCNVector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5)
        node.orientation = quaternion(fromYAxisTo: normalize(diff))
        return node
    }

    /// Builds a smooth circular or partial arc ring out of a continuous tube (used for HBV partial dsDNA rcDNA).
    static func makeArcRingNode(
        radius: Float,
        startAngle: Float,
        endAngle: Float,
        tubeRadius: CGFloat,
        segments: Int,
        material: SCNMaterial,
        partTag: String
    ) -> SCNNode {
        var pts: [SCNVector3] = []
        pts.reserveCapacity(segments + 1)
        for i in 0...segments {
            let t = Float(i) / Float(max(1, segments))
            let a = startAngle + (endAngle - startAngle) * t
            pts.append(SCNVector3(cosf(a) * radius, 0, sinf(a) * radius))
        }
        let isClosed = abs((endAngle - startAngle) - Float.pi * 2.0) < 0.02
        let geom = makeSmoothTubeGeometry(
            points: pts,
            radius: Float(tubeRadius),
            radialSegments: 10,
            capEnds: !isClosed,
            material: material
        )
        let node = SCNNode(geometry: geom)
        node.name = partTag
        return node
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
        let angle = acosf(max(-1.0, min(1.0, dotVal)))
        let half = angle * 0.5
        let s = sinf(half)
        return SCNQuaternion(axis.x * s, axis.y * s, axis.z * s, cosf(half))
    }

    // MARK: - Cryo-EM Bioluminescent PBR Materials & Fresnel Shader

    /// Metal-safe SceneKit fragment shader modifier adding bioluminescent Cryo-EM Fresnel rim glow.
    static func fresnelFragmentModifier(hex: UInt32, intensity: Float, power: Float = 2.6) -> String {
        let posix = Locale(identifier: "en_US_POSIX")
        let r = Float((hex >> 16) & 0xFF) / 255.0 * intensity
        let g = Float((hex >> 8) & 0xFF) / 255.0 * intensity
        let b = Float(hex & 0xFF) / 255.0 * intensity
        let rs = String(format: "%.4f", locale: posix, r)
        let gs = String(format: "%.4f", locale: posix, g)
        let bs = String(format: "%.4f", locale: posix, b)
        let ps = String(format: "%.2f", locale: posix, power)
        return """
        #pragma body
        float _vl_ndotv = clamp(dot(normalize(_surface.normal), normalize(_surface.view)), 0.0, 1.0);
        float _vl_rim = pow(clamp(1.0 - _vl_ndotv, 0.0001, 1.0), \(ps));
        _output.color.rgb += vec3(\(rs), \(gs), \(bs)) * _vl_rim;
        """
    }

    /// Creates a Cryo-EM bio-microscopy PBR material with optional organic normal/roughness maps and Fresnel rim glow.
    static func bioMaterial(
        hex: UInt32,
        opacity: CGFloat = 1.0,
        roughness: CGFloat = 0.35,
        metalness: CGFloat = 0.15,
        emissionIntensity: CGFloat = 0.22,
        doubleSided: Bool = false,
        organicTexture: OrganicTextureStyle = .none,
        normalIntensity: CGFloat = 0.65,
        uvScale: Float = 2.5,
        fresnelHex: UInt32? = nil,
        fresnelIntensity: Float = 0.0,
        fresnelPower: Float = 2.6
    ) -> SCNMaterial {
        let mat = SCNMaterial()
        let baseColor = uiColor(hex: hex)
        mat.lightingModel = .physicallyBased
        mat.diffuse.contents = baseColor
        mat.metalness.contents = metalness
        mat.emission.contents = baseColor
        mat.emission.intensity = emissionIntensity
        mat.transparency = opacity
        mat.isDoubleSided = doubleSided

        switch organicTexture {
        case .none:
            mat.roughness.contents = roughness
        case .cellular:
            mat.normal.contents = cellularNormalMap
            mat.normal.intensity = normalIntensity
            mat.normal.wrapS = .repeat
            mat.normal.wrapT = .repeat
            mat.normal.contentsTransform = SCNMatrix4MakeScale(uvScale, uvScale, 1)

            mat.roughness.contents = cellularRoughnessMap
            mat.roughness.intensity = roughness
            mat.roughness.wrapS = .repeat
            mat.roughness.wrapT = .repeat
            mat.roughness.contentsTransform = SCNMatrix4MakeScale(uvScale, uvScale, 1)
        case .protein:
            mat.normal.contents = proteinNormalMap
            mat.normal.intensity = normalIntensity
            mat.normal.wrapS = .repeat
            mat.normal.wrapT = .repeat
            mat.normal.contentsTransform = SCNMatrix4MakeScale(uvScale, uvScale, 1)

            mat.roughness.contents = proteinRoughnessMap
            mat.roughness.intensity = roughness
            mat.roughness.wrapS = .repeat
            mat.roughness.wrapT = .repeat
            mat.roughness.contentsTransform = SCNMatrix4MakeScale(uvScale, uvScale, 1)
        }

        if let fHex = fresnelHex, fresnelIntensity > 0.01 {
            mat.shaderModifiers = [
                .fragment: fresnelFragmentModifier(hex: fHex, intensity: fresnelIntensity, power: fresnelPower)
            ]
        }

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
        sqrtf(v.x * v.x + v.y * v.y + v.z * v.z)
    }

    static func normalize(_ v: SCNVector3) -> SCNVector3 {
        let l = length(v)
        guard l > 1e-6 else { return SCNVector3(0, 1, 0) }
        return SCNVector3(v.x / l, v.y / l, v.z / l)
    }
}
