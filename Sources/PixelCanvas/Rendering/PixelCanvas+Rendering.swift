import SwiftUI
import GestureCanvas
import CoreGraphicsExtensions

extension PixelCanvas {
    /// Native image rendering has the same fitted geometry at exact identity.
    /// Keep shader-only sampling and pixel borders on the shader path.
    static func usesIdentityImage(coordinate: GestureCanvasCoordinate, options: Options) -> Bool {
        guard coordinate == .default, options.placement == .fit, !options.interpolate else { return false }
        let hasPixelBorder = options.borderWidth > 0 && options.borderOpacity > 0
            && (options.borderFadeRange.lowerBound < 1 || options.borderFadeRange.upperBound <= 1)
        return !hasPixelBorder
    }

    static func imageForRendering(
        image: Image,
        mipmaps: PixelCanvasMipmaps?,
        transform: Transform,
        options: Options
    ) -> Image {
        guard options.usesMipmaps, let mipmaps,
              mipmaps.sourceResolution == transform.contentResolution else { return image }

        let placedResolution: CGSize
        switch options.placement {
        case .stretch:
            placedResolution = transform.containerResolution
        case .fit:
            placedResolution = transform.contentResolution.place(
                in: transform.containerResolution, placement: .fit, roundToPixels: false
            )
        case .fill:
            placedResolution = transform.contentResolution.place(
                in: transform.containerResolution, placement: .fill, roundToPixels: false
            )
        case .fixed:
            placedResolution = transform.contentResolution
        }
        return mipmaps.image(for: placedResolution * transform.scale) ?? image
    }

    /// Adapts a frame in view points to the fitted coordinates used by the renderer.
    static func transform(
        contentResolution: CGSize,
        containerSize: CGSize,
        frame: CGRect,
        displayScale: CGFloat
    ) -> Transform {
        let fittedSize = contentResolution.place(in: containerSize, placement: .fit, roundToPixels: false)
        let fittedOrigin = contentOrigin(contentResolution: contentResolution, containerSize: containerSize)
        return transform(
            contentResolution: contentResolution,
            containerSize: containerSize,
            coordinate: GestureCanvasCoordinate(
                offset: frame.origin - fittedOrigin,
                scale: frame.height / fittedSize.height
            ),
            displayScale: displayScale
        )
    }
}
