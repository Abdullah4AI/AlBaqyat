import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Convert real screenshot encoding to an upright opaque sRGB PNG. No UI is
// generated, resized, cropped, retouched or placed in a mock device frame.
let arguments = CommandLine.arguments
guard arguments.count == 3 else { fatalError("Usage: normalize_store_capture input.png output.png") }
let input = URL(fileURLWithPath: arguments[1])
let output = URL(fileURLWithPath: arguments[2])
guard let source = CGImageSourceCreateWithURL(input as CFURL, nil),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = properties[kCGImagePropertyPixelWidth] as? Int,
      let height = properties[kCGImagePropertyPixelHeight] as? Int else { fatalError("Unreadable screenshot") }
let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
let options: [CFString: Any] = [
    kCGImageSourceCreateThumbnailFromImageAlways: true,
    kCGImageSourceCreateThumbnailWithTransform: true,
    kCGImageSourceThumbnailMaxPixelSize: max(width, height),
    kCGImageSourceShouldCacheImmediately: true
]
guard let upright = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
      let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(data: nil, width: upright.width, height: upright.height,
                              bitsPerComponent: 8, bytesPerRow: upright.width * 4,
                              space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
else { fatalError("Cannot decode screenshot") }
precondition(Set([upright.width, upright.height]) == Set([width, height]), "Screenshot must retain native dimensions")
context.interpolationQuality = .none
context.draw(upright, in: CGRect(x: 0, y: 0, width: upright.width, height: upright.height))
guard let image = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fatalError("Cannot encode screenshot") }
CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: 1] as CFDictionary)
precondition(CGImageDestinationFinalize(destination))
let evidence: [String: Any] = ["input": input.path, "output": output.path,
    "sourcePixelWidth": width, "sourcePixelHeight": height, "sourceOrientation": orientation,
    "pixelWidth": image.width, "pixelHeight": image.height, "alpha": false]
let data = try JSONSerialization.data(withJSONObject: evidence, options: [.sortedKeys])
print(String(decoding: data, as: UTF8.self))
