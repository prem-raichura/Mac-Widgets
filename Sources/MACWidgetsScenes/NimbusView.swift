import AppKit
import CoreVideo
import IOSurface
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
    private var surfaceDirty = false
    public var quality = PetQuality.Level.full {
        didSet {
            guard oldValue != quality else { return }
            smooth = nil
            depth = nil
            discardPictures()
            surfaceDirty = true
        }
    }

    /// On devices without 2× MSAA, retain the 4× path used for normal drawing.
    public var samples: Int { device?.supportsTextureSampleCount(quality.samples) == true ? quality.samples : 4 }

    private func discardPictures() {
        pictures.removeAll()
        requested = nil
        cachedPictureBytes = 0
    }

    /// The last picture is stale after a quality, size or scale change.
    public var wantsPicture: Bool {
        let scale = window?.backingScaleFactor ?? 2
        return surfaceDirty || live.drawableSize != CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
    }
    /// The size the picture is shown at.
    public var shownSize: CGSize { picture.bounds.size }
    /// Seconds for one breath in and out, as the layer animates it.
    public var breathingPeriod: Double? { picture.animation(forKey: "breathing").map { $0.duration * 2 } }

    private let picture = CALayer()
    private let live = CAMetalLayer()
    private let device = MTLCreateSystemDefaultDevice()
    private let queue: MTLCommandQueue?
    private let renderer: SCNRenderer
    private var smooth: MTLTexture?, depth: MTLTexture?
    /// The texture and the layer share the same pixels. A hit needs no drawable or GPU copy.
    @MainActor private final class Picture {
        var pose: PetFrame
        let surface: IOSurface
        let texture: MTLTexture
        var ready = false
        var bytes: Int { IOSurfaceGetAllocSize(surface) }

        init?(_ pose: PetFrame, device: MTLDevice, size: CGSize) {
            let width = Int(size.width), height = Int(size.height)
            guard let surface = IOSurface(properties: [.width: width, .height: height,
                .pixelFormat: kCVPixelFormatType_32BGRA, .bytesPerElement: 4]) else { return nil }
            if let space = CGColorSpace(name: CGColorSpace.sRGB)?.copyPropertyList() {
                IOSurfaceSetValue(surface, kIOSurfaceColorSpace, space)
            }
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb,
                width: width, height: height, mipmapped: false)
            descriptor.storageMode = device.hasUnifiedMemory ? .shared : .managed
            descriptor.usage = .renderTarget
            guard let texture = device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0) else { return nil }
            self.pose = pose
            self.surface = surface
            self.texture = texture
        }
    }
    private var pictures: [Picture] = []
    private var requested: Picture?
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
        live.device = device
        live.pixelFormat = .bgra8Unorm_srgb
        live.isOpaque = false
        picture.isOpaque = false
        picture.addSublayer(live)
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
        live.frame = picture.bounds
        live.contentsScale = picture.contentsScale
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
        if live.drawableSize != size {
            live.drawableSize = size
            discardPictures()
        }
        if let pose, let requested, pose.matchesPicture(requested.pose) { return }
        if let pose, let index = pictures.lastIndex(where: { pose.matchesPicture($0.pose) }) {
            let hit = pictures.remove(at: index)
            pictures.append(hit)
            requested = hit
            if hit.ready { show(hit) }
            draws += 1
            return
        }
        guard let buffer = queue.makeCommandBuffer() else { return }
        if let pose, let device, let next = bufferForPicture(pose, device: device, size: size), next.bytes <= Self.pictureLimit {
            prepare()
            encode(to: next.texture, in: buffer, time: time)
            while pictures.count >= 64 || cachedPictureBytes + next.bytes > Self.pictureLimit {
                cachedPictureBytes -= pictures.removeFirst().bytes
            }
            pictures.append(next)
            cachedPictureBytes += next.bytes
            requested = next
            buffer.addCompletedHandler { [weak self, weak next] command in
                let succeeded = command.status == .completed
                Task { @MainActor in
                    guard let self, let next else { return }
                    if succeeded {
                        next.ready = true
                        if self.requested === next { self.show(next) }
                    } else if let index = self.pictures.firstIndex(where: { $0 === next }) {
                        self.cachedPictureBytes -= self.pictures.remove(at: index).bytes
                        if self.requested === next { self.requested = nil }
                    }
                }
            }
        } else {
            // Warm-up, entrances, moving effects and devices without shared surfaces.
            guard let drawable = live.nextDrawable() else { return }
            requested = nil
            prepare()
            encode(to: drawable.texture, in: buffer, time: time)
            buffer.present(drawable)
            if live.isHidden { show(nil) }
        }
        buffer.commit()
        surfaceDirty = false
        draws += 1
    }

    /// All cached pictures have the same size. Reuse the oldest free one, skipping
    /// any still needed by the renderer, the layer or the window server.
    private func bufferForPicture(_ pose: PetFrame, device: MTLDevice, size: CGSize) -> Picture? {
        if let first = pictures.first,
           pictures.count >= 64 || cachedPictureBytes + first.bytes > Self.pictureLimit {
            let displayed = picture.contents as? IOSurface
            if let index = pictures.firstIndex(where: {
                $0.ready && $0 !== requested && $0.surface !== displayed && !IOSurfaceIsInUse($0.surface)
            }) {
                let free = pictures.remove(at: index)
                cachedPictureBytes -= free.bytes
                free.pose = pose
                free.ready = false
                return free
            }
        }
        return Picture(pose, device: device, size: size)
    }

    private func show(_ cached: Picture?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.contents = cached?.surface
        live.isHidden = cached != nil
        CATransaction.commit()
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

    /// Resolve the multisampled edges into the target at the current quality.
    private func encode(to target: MTLTexture, in buffer: MTLCommandBuffer, time: Double) {
        guard let device else { return }
        if smooth?.width != target.width || smooth?.height != target.height {
            func texture(_ format: MTLPixelFormat) -> MTLTexture? {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: target.width, height: target.height, mipmapped: false)
                d.textureType = .type2DMultisample; d.sampleCount = samples; d.usage = .renderTarget; d.storageMode = .private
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
