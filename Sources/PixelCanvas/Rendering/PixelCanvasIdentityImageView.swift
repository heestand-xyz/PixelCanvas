import SwiftUI

/// Keeps native image identity stable while playback replaces its pixels.
struct PixelCanvasIdentityImageView: View {
    let image: Image
    let resolution: CGSize
    let frame: CGRect
    let options: PixelCanvas.Options

    var body: some View {
        ZStack {
            if options.checkerTransparency {
                PixelCanvasCheckerView(resolution: resolution, frame: frame, options: options)
            }
            PixelCanvasLayout(frame: frame) {
                image
                    .interpolation(.none)
                    .resizable()
            }
        }
    }
}
