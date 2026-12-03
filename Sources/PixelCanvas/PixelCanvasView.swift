import SwiftUI
import GestureCanvas
import CoreGraphicsExtensions
import DisplayLink
#if DEBUG
import class AsyncGraphics.AGPerformanceTrace
#endif

public struct PixelCanvasView<Foreground: View, Background: View>: View {
    @Environment(\.displayScale) private var displayScale
    
    @Bindable private var pixelCanvas: PixelCanvas
    @State private var gestureCanvas = GestureCanvas()
        
    private let background: (_ pixels: AnyView, _ frame: CGRect) -> Background
    private let foreground: () -> Foreground
    
    @State private var size: CGSize = .one
    
    public init(
        _ pixelCanvas: PixelCanvas,
        @ViewBuilder background: @escaping (AnyView, CGRect) -> Background = { pixels, _ in pixels },
        @ViewBuilder foreground: @escaping () -> Foreground = { EmptyView() }
    ) {
        self.pixelCanvas = pixelCanvas
        self.background = background
        self.foreground = foreground
    }
    
    public var body: some View {
#if DEBUG
        let _ = AGPerformanceTrace.presentation.count("pixelCanvas.body")
#endif
        ZStack {
            background(AnyView(pixelBody), pixelCanvas.contentFrame)
            GestureCanvasView(canvas: gestureCanvas) { $0 } content: {
                PixelCanvasLayout(frame: pixelCanvas.contentFrame) {
                    foreground()
                }
            }
        }
        .readGeometry(size: $size)
        .onAppear {
            gestureCanvas.animationDuration = pixelCanvas.options.animationDuration
            gestureCanvas.minimumScale = 0.25
            gestureCanvas.softMinimumScale = 0.5
            gestureCanvas.maximumScale = nil
            gestureCanvas.softMaximumScale = nil
            gestureCanvas.delegate = pixelCanvas
            gestureCanvas.interactionDelegate = pixelCanvas.interactionDelegate
            gestureCanvas.pansWithPrimaryDrag = true
        }
        .onChange(of: pixelCanvas.interactionDelegate.map { ObjectIdentifier($0) }) { _, _ in
            gestureCanvas.interactionDelegate = pixelCanvas.interactionDelegate
        }
        .onDisappear {
            gestureCanvas.cancelInteraction()
        }
        .onChange(of: gestureCanvas.coordinate) { _, newCoordinate in
            pixelCanvas.coordinate = pixelCanvas.options.usesBoundedScrolling ? newCoordinate.limited : newCoordinate.unlimited
            pixelCanvas.reFrame()
        }
        .onChange(of: size) { _, newSize in
            pixelCanvas.containerSize = newSize
            pixelCanvas.reFrame()
        }
        .onReceive(pixelCanvas.zoomCoordinateOffsetUpdate) { offset in
            gestureCanvas.zoomCoordinateOffset = offset
        }
        .onChange(of: pixelCanvas.content?.resolution) { _, resolution in
            if let resolution: CGSize {
                let maximumScale = min(resolution.width, resolution.height) / 2
                gestureCanvas.maximumScale = maximumScale
                gestureCanvas.softMaximumScale = maximumScale / 2
            } else {
                gestureCanvas.maximumScale = nil
                gestureCanvas.softMaximumScale = nil
            }
        }
        .onReceive(pixelCanvas.canvasZoom) { zoom in
            if zoom.animated {
                Task {
                    await gestureCanvas.animate(to: zoom.coordinate)
                }
            } else {
                gestureCanvas.move(to: zoom.coordinate)
            }
        }
    }
    
    @ViewBuilder
    private var pixelBody: some View {
        if let content: PixelCanvas.Content = pixelCanvas.content {
            if pixelCanvas.options.alwaysUseImageCanvas {
#if DEBUG
                let _ = AGPerformanceTrace.presentation.count("pixelCanvas.forcedImageBodies")
#endif
                PixelCanvasLayout(frame: pixelCanvas.contentFrame) {
                    content.image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                }
            } else if PixelCanvas.usesIdentityImage(coordinate: pixelCanvas.coordinate, options: pixelCanvas.options) {
#if DEBUG
                let _ = AGPerformanceTrace.presentation.count("pixelCanvas.identityImageBodies")
#endif
                PixelCanvasIdentityImageView(
                    image: PixelCanvas.imageForRendering(
                        image: content.image,
                        mipmaps: content.mipmaps,
                        transform: PixelCanvas.transform(
                            contentResolution: content.resolution,
                            containerSize: size,
                            coordinate: .default,
                            displayScale: displayScale
                        ),
                        options: pixelCanvas.options
                    ),
                    resolution: content.resolution,
                    frame: PixelCanvas.frame(contentResolution: content.resolution, containerSize: size, coordinate: .default),
                    options: pixelCanvas.options
                )
#if DEBUG
                .onAppear {
                    AGPerformanceTrace.presentation.count("pixelCanvas.identityImageAppearances")
                }
#endif
            } else {
#if DEBUG
                let _ = AGPerformanceTrace.presentation.count("pixelCanvas.shaderBodies")
#endif
                PixelCanvasZoomView(
                    image: content.image,
                    isXDR: content.isXDR,
                    mipmaps: content.mipmaps,
                    transform: PixelCanvas.transform(
                        contentResolution: content.resolution,
                        containerSize: size,
                        coordinate: pixelCanvas.coordinate,
                        displayScale: displayScale
                    ),
                    options: pixelCanvas.options
                )
                .id(content.id)
#if DEBUG
                .onAppear {
                    AGPerformanceTrace.presentation.count("pixelCanvas.subtreeAppearances")
                }
#endif
            }
        }
    }
}
