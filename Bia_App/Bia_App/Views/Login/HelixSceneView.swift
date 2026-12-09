import SceneKit
import SwiftUI

/// SceneKit port of the wireframe's three.js DNA helix (toon-shaded, ink outlines, linear fog).
struct HelixSceneView: UIViewRepresentable {
    var animated: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        let built = HelixBuilder.build()
        view.scene = built.scene
        view.pointOfView = built.camera
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        context.coordinator.helix = built.helix
        view.delegate = context.coordinator
        apply(animated, to: view, context: context)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        apply(animated, to: view, context: context)
    }

    private func apply(_ animated: Bool, to view: SCNView, context: Context) {
        context.coordinator.animating = animated
        if !animated { HelixBuilder.setPose(context.coordinator.helix, time: 0) }
        view.rendersContinuously = animated
        view.isPlaying = animated
    }

    final class Coordinator: NSObject, SCNSceneRendererDelegate {
        nonisolated(unsafe) var helix: SCNNode?
        nonisolated(unsafe) var animating = false
        nonisolated(unsafe) private var start: TimeInterval?

        nonisolated func renderer(_ renderer: any SCNSceneRenderer, updateAtTime time: TimeInterval) {
            guard animating, let helix else { return }
            let t0 = start ?? time
            start = t0
            HelixBuilder.setPose(helix, time: time - t0)
        }
    }
}

enum HelixBuilder {
    nonisolated static let R: Float = 1.8
    nonisolated static let P: Float = 6
    nonisolated static let off: Float = .pi * 0.72
    nonisolated static let y0: Float = -10
    nonisolated static let y1: Float = 16
    nonisolated static let step: Float = 0.6
    nonisolated static let rise: Float = 10

    /// Pose at `time` seconds: rotates 2π per `rise*0.6` s and lifts P per `rise` s, wrapping seamlessly.
    nonisolated static func setPose(_ helix: SCNNode?, time: TimeInterval) {
        guard let helix else { return }
        let t = Float(time)
        let angle = fmodf(t * 2 * .pi / (rise * 0.6), 2 * .pi)
        let lift = fmodf(t * P / rise, P)
        helix.eulerAngles = SCNVector3(0, angle, 0)
        helix.position = SCNVector3(0, -P + lift, 0)
    }

    // MARK: Shaders

    private static let toonShader = """
    #pragma arguments
    float3 baseColor;
    #pragma body
    float3 N = normalize(_surface.normal);
    float u = dot(N, normalize(float3(-4.0, 6.0, 8.0))) * 0.5 + 0.5;
    float ramp = u < 1.0 / 3.0 ? 110.0 / 255.0 : (u < 2.0 / 3.0 ? 205.0 / 255.0 : 1.0);
    float3 c = clamp(baseColor * (0.55 + 0.8 * ramp), 0.0, 1.0);
    float fog = smoothstep(12.5, 21.0, -_surface.position.z);
    c = mix(c, float3(242.0, 241.0, 236.0) / 255.0, fog);
    float3 lo = c / 12.92;
    float3 hi = pow((c + 0.055) / 1.055, float3(2.4));
    _output.color = float4(select(hi, lo, c <= 0.04045), 1.0);
    """

    private static let inkShader = """
    #pragma body
    float3 c = float3(14.0, 15.0, 14.0) / 255.0;
    float fog = smoothstep(12.5, 21.0, -_surface.position.z);
    c = mix(c, float3(242.0, 241.0, 236.0) / 255.0, fog);
    float3 lo = c / 12.92;
    float3 hi = pow((c + 0.055) / 1.055, float3(2.4));
    _output.color = float4(select(hi, lo, c <= 0.04045), 1.0);
    """

    private static func toonMaterial(_ hex: UInt32) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.isDoubleSided = false
        m.cullMode = .back
        m.shaderModifiers = [.fragment: toonShader]
        m.setValue(SCNVector3(Float((hex >> 16) & 0xFF) / 255, Float((hex >> 8) & 0xFF) / 255, Float(hex & 0xFF) / 255), forKey: "baseColor")
        return m
    }

    private static func inkMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.isDoubleSided = false
        m.cullMode = .front // back faces only
        m.shaderModifiers = [.fragment: inkShader]
        return m
    }

    // MARK: Geometry

    private static func pt(_ y: Float, _ ph: Float) -> SIMD3<Float> {
        let th = 2 * .pi * y / P + ph
        return SIMD3(R * cosf(th), y, R * sinf(th))
    }

    /// Round tube along a helix strand (Frenet frame is analytic for a helix).
    private static func tube(phase: Float, radius: Float, segments: Int, radial: Int) -> SCNGeometry {
        let omega = 2 * Float.pi / P
        var positions: [SCNVector3] = []
        var normals: [SCNVector3] = []
        positions.reserveCapacity((segments + 1) * radial)
        normals.reserveCapacity((segments + 1) * radial)
        for i in 0...segments {
            let y = y0 + (y1 - y0) * Float(i) / Float(segments)
            let th = omega * y + phase
            let c = pt(y, phase)
            let t = simd_normalize(SIMD3(-R * omega * sinf(th), 1, R * omega * cosf(th)))
            let n = SIMD3<Float>(-cosf(th), 0, -sinf(th))
            let b = simd_cross(t, n)
            for j in 0..<radial {
                let phi = 2 * Float.pi * Float(j) / Float(radial)
                let dir = cosf(phi) * n + sinf(phi) * b
                let p = c + radius * dir
                positions.append(SCNVector3(p.x, p.y, p.z))
                normals.append(SCNVector3(dir.x, dir.y, dir.z))
            }
        }
        var indices: [UInt32] = []
        indices.reserveCapacity(segments * radial * 6)
        for i in 0..<segments {
            for j in 0..<radial {
                let j1 = (j + 1) % radial
                let a = UInt32(i * radial + j), b = UInt32((i + 1) * radial + j)
                let c = UInt32((i + 1) * radial + j1), d = UInt32(i * radial + j1)
                indices += [a, d, b, b, d, c]
            }
        }
        return SCNGeometry(
            sources: [SCNGeometrySource(vertices: positions), SCNGeometrySource(normals: normals)],
            elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
        )
    }

    // MARK: Scene

    static func build() -> (scene: SCNScene, helix: SCNNode, camera: SCNNode) {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        let camera = SCNNode()
        let cam = SCNCamera()
        cam.fieldOfView = 35
        cam.projectionDirection = .vertical
        cam.zNear = 0.1
        cam.zFar = 100
        camera.camera = cam
        camera.position = SCNVector3(0, 0, 14)
        scene.rootNode.addChildNode(camera)

        let accent: UInt32 = 0x2BE37A
        let ink = inkMaterial()
        var toons: [UInt32: SCNMaterial] = [:]
        func toon(_ hex: UInt32) -> SCNMaterial {
            if let m = toons[hex] { return m }
            let m = toonMaterial(hex)
            toons[hex] = m
            return m
        }
        // Shared base geometry; per-material copies share vertex data.
        var copies: [String: SCNGeometry] = [:]
        func mesh(_ name: String, _ base: SCNGeometry, _ material: SCNMaterial, key: String) -> SCNNode {
            let id = name + key
            let geometry: SCNGeometry
            if let g = copies[id] { geometry = g } else {
                geometry = base.copy() as! SCNGeometry
                geometry.materials = [material]
                copies[id] = geometry
            }
            return SCNNode(geometry: geometry)
        }

        let black: UInt32 = 0x2A2D2A
        let pairs: [UInt32] = [0x2A2D2A, 0x00B85C, 0x8EF0B0, 0xB9BDB4]
        let helix = SCNNode()

        let segs = Int((((y1 - y0) / P) * 60).rounded())
        for (ph, hex) in [(Float(0), black), (off, accent)] {
            let body = tube(phase: ph, radius: 0.16, segments: segs, radial: 14)
            body.materials = [toon(hex)]
            helix.addChildNode(SCNNode(geometry: body))
            let shell = tube(phase: ph, radius: 0.22, segments: segs, radial: 14)
            shell.materials = [ink]
            helix.addChildNode(SCNNode(geometry: shell))
        }

        let halfLen = simd_distance(pt(0, 0), pt(0, off)) / 2
        func cylinder(_ r: Float) -> SCNGeometry {
            let g = SCNCylinder(radius: CGFloat(r), height: CGFloat(halfLen))
            g.radialSegmentCount = 10
            g.heightSegmentCount = 1
            return g
        }
        func sphere(_ r: Float) -> SCNGeometry {
            let g = SCNSphere(radius: CGFloat(r))
            g.segmentCount = 20
            return g
        }
        let rungG = cylinder(0.09), rungO = cylinder(0.14)
        let nodeG = sphere(0.3), nodeO = sphere(0.37)
        let up = SIMD3<Float>(0, 1, 0)

        func half(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ hex: UInt32) {
            let d = b - a
            let q = simd_quatf(from: up, to: simd_normalize(d))
            let mid = a + d * 0.5
            for node in [mesh("rung", rungG, toon(hex), key: String(hex)), mesh("rungO", rungO, ink, key: "ink")] {
                node.simdPosition = mid
                node.simdOrientation = q
                helix.addChildNode(node)
            }
        }
        func sphereNode(_ p: SIMD3<Float>, _ hex: UInt32) {
            for node in [mesh("node", nodeG, toon(hex), key: String(hex)), mesh("nodeO", nodeO, ink, key: "ink")] {
                node.simdPosition = p
                helix.addChildNode(node)
            }
        }

        let seq = [0, 1, 2, 3, 1, 0, 3, 2, 1, 3]
        var k = Int((y0 / step).rounded(.up))
        while Float(k) * step <= y1 {
            let y = Float(k) * step
            let a = pt(y, 0), b = pt(y, off), m = (a + b) / 2
            let n = seq[((k % 10) + 10) % 10]
            half(a, m, pairs[n])
            half(m, b, pairs[3 - n])
            sphereNode(a, black)
            sphereNode(b, accent)
            k += 1
        }

        let tilt = SCNNode()
        tilt.eulerAngles.z = -0.56
        tilt.position = SCNVector3(0.25, 0.35, 0)
        tilt.addChildNode(helix)
        scene.rootNode.addChildNode(tilt)
        setPose(helix, time: 0)
        return (scene, helix, camera)
    }
}
