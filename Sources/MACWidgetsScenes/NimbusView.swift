import AppKit
import MACWidgetsCore
import Metal
import QuartzCore
import SceneKit

/// Nimbus drawn by its own hand: a new picture only when `draw` is called.
/// SceneKit's own view draws 60 pictures a second as soon as anything changes, and each one costs the Mac about a millisecond.
/// Breathing while still is an animation of the layer, which costs the app nothing.
@MainActor open class NimbusView: NSView {
    public let stage: NimbusStage
    public private(set) var draws = 0
    public private(set) var breathing: PetFrame.Breathing?
    public var isBreathingAnimated: Bool { picture.animation(forKey: "breathing") != nil }
    /// True when the last picture no longer fits: a new size, or a screen with another scale.
    public var wantsPicture: Bool {
        let scale = window?.backingScaleFactor ?? 2
        return picture.drawableSize != CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
    }
    /// The size the picture is shown at.
    public var shownSize: CGSize { picture.bounds.size }
    /// Seconds for one breath in and out, as the layer animates it.
    public var breathingPeriod: Double? { picture.animation(forKey: "breathing").map { $0.duration * 2 } }

    private let picture = CAMetalLayer()
    private let device = MTLCreateSystemDefaultDevice()
    private let queue: MTLCommandQueue?
    private let renderer: SCNRenderer
    private var smooth: MTLTexture?, depth: MTLTexture?
    private var pictures: [(pose: PetFrame, texture: MTLTexture)] = []
    private var displayed: PetFrame?
    private static let pictureLimit = 16 * 1024 * 1024
    public private(set) var cachedPictureBytes = 0

    public init(stage: NimbusStage) {
        self.stage = stage
        queue = device?.makeCommandQueue()
        renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = stage.scene
        renderer.pointOfView = stage.camera
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = .clear
        picture.device = device
        picture.pixelFormat = .bgra8Unorm_srgb
        picture.isOpaque = false
        // A pose can be copied between drawables through a private Metal texture.
        picture.framebufferOnly = false
        // Breathing grows from the feet.
        picture.anchorPoint = CGPoint(x: 0.5, y: 0.22)
        layer?.addSublayer(picture)
    }

    @available(*, unavailable) public required init?(coder: NSCoder) { nil }

    override open func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        picture.bounds = CGRect(origin: .zero, size: bounds.size)
        let line = NimbusStage.feetLine(for: stage.nimbus.shape)
        picture.anchorPoint = CGPoint(x: 0.5, y: line)
        picture.position = CGPoint(x: bounds.width * 0.5, y: bounds.height * line)
        picture.contentsScale = window?.backingScaleFactor ?? 2
        CATransaction.commit()
    }

    override open func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    /// Draws one picture and shows it.
    public func draw(time: Double, reusing pose: PetFrame? = nil, prepare: () -> Void = {}) {
        layoutSubtreeIfNeeded()
        let scale = window?.backingScaleFactor ?? 2
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        guard size.width >= 1, size.height >= 1, let queue else { return }
        if picture.drawableSize != size {
            picture.drawableSize = size
            pictures.removeAll()
            displayed = nil
            cachedPictureBytes = 0
        }
        // Compare to the actual picture on screen so gradual changes accumulate.
        if let pose, let displayed, pose.matchesPicture(displayed) { return }
        guard let buffer = queue.makeCommandBuffer(), let drawable = picture.nextDrawable() else { return }
        if let pose, let index = pictures.lastIndex(where: { pose.matchesPicture($0.pose) }),
           let copy = buffer.makeBlitCommandEncoder() {
            let hit = pictures.remove(at: index)
            copy.copy(from: hit.texture, to: drawable.texture)
            copy.endEncoding()
            pictures.append(hit)
            displayed = hit.pose
        } else {
            prepare()
            encode(to: drawable.texture, in: buffer, time: time)
            displayed = pose
            if let pose { remember(pose, from: drawable.texture, in: buffer) }
        }
        buffer.present(drawable)
        buffer.commit()
        draws += 1
    }

    /// Never hold a drawable. All copies use the same ordered queue as rendering, with no CPU readback.
    private func remember(_ pose: PetFrame, from source: MTLTexture, in buffer: MTLCommandBuffer) {
        let texture: MTLTexture
        if let first = pictures.first, pictures.count >= 64 || cachedPictureBytes + first.texture.allocatedSize > Self.pictureLimit {
            texture = pictures.removeFirst().texture
            cachedPictureBytes -= texture.allocatedSize
        } else {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: source.pixelFormat, width: source.width, height: source.height, mipmapped: false)
            d.storageMode = .private
            guard let made = device?.makeTexture(descriptor: d) else { return }
            texture = made
        }
        guard cachedPictureBytes + texture.allocatedSize <= Self.pictureLimit, let copy = buffer.makeBlitCommandEncoder() else { return }
        copy.copy(from: source, to: texture)
        copy.endEncoding()
        pictures.append((pose, texture))
        cachedPictureBytes += texture.allocatedSize
    }

    /// The same picture as an image, for checks. Waits until the shaders are ready.
    public func picture(side: Int) async -> CGImage? {
        guard let device, let queue else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: side, height: side, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let target = device.makeTexture(descriptor: descriptor) else { return nil }
        var last: [UInt8] = []
        for _ in 0..<12 {
            guard let buffer = queue.makeCommandBuffer() else { return nil }
            encode(to: target, in: buffer, time: 0)
            buffer.commit()
            while buffer.status != .completed && buffer.status != .error { try? await Task.sleep(for: .milliseconds(5)) }
            var bytes = [UInt8](repeating: 0, count: side * side * 4)
            target.getBytes(&bytes, bytesPerRow: side * 4, from: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0)
            if bytes == last { break }
            last = bytes
            try? await Task.sleep(for: .milliseconds(150))
        }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        return last.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)?.makeImage()
        }
    }

    /// Breathing while still; nil stops it.
    public func breathe(_ breathing: PetFrame.Breathing?) {
        guard breathing != self.breathing || (breathing != nil) != isBreathingAnimated else { return }
        self.breathing = breathing
        picture.removeAnimation(forKey: "breathing")
        guard let breathing else { return }
        let animation = CABasicAnimation(keyPath: "transform.scale.y")
        animation.fromValue = 1
        animation.toValue = breathing == .slow ? 1.022 : 1.016
        animation.duration = breathing.period / 2
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        picture.add(animation, forKey: "breathing")
    }

    /// 4× smoothing on the edges, as SceneKit's own view does, then resolved into the target.
    private func encode(to target: MTLTexture, in buffer: MTLCommandBuffer, time: Double) {
        guard let device else { return }
        if smooth?.width != target.width || smooth?.height != target.height {
            func texture(_ format: MTLPixelFormat) -> MTLTexture? {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: target.width, height: target.height, mipmapped: false)
                d.textureType = .type2DMultisample; d.sampleCount = 4; d.usage = .renderTarget; d.storageMode = .private
                return device.makeTexture(descriptor: d)
            }
            smooth = texture(.bgra8Unorm_srgb)
            depth = texture(.depth32Float)
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = smooth
        pass.colorAttachments[0].resolveTexture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .dontCare
        renderer.render(atTime: time, viewport: CGRect(x: 0, y: 0, width: target.width, height: target.height), commandBuffer: buffer, passDescriptor: pass)
    }
}
