import CoreGraphics
import Foundation
import ImageIO
import Vision

func compactFrame(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> [String: Any] {
    [
        "x": Int(x.rounded()),
        "y": Int(y.rounded()),
        "width": Int(width.rounded()),
        "height": Int(height.rounded())
    ]
}

func imageSize(at path: String) -> (width: Int, height: Int)? {
    let url = URL(fileURLWithPath: path)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
          let width = properties[kCGImagePropertyPixelWidth as String] as? Int,
          let height = properties[kCGImagePropertyPixelHeight as String] as? Int else {
        return nil
    }
    return (width, height)
}

func writeJSON(_ payload: [String: Any], to path: String) throws {
    let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: URL(fileURLWithPath: path))
}

func compactTextElements(imagePath: String, maxElements: Int) throws -> [[String: Any]] {
    guard let size = imageSize(at: imagePath) else {
        throw NSError(domain: "compact_vision", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to read image size"])
    }

    var requestError: Error?
    var observations: [VNRecognizedTextObservation] = []
    let request = VNRecognizeTextRequest { request, error in
        requestError = error
        observations = request.results as? [VNRecognizedTextObservation] ?? []
    }
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]

    let handler = VNImageRequestHandler(url: URL(fileURLWithPath: imagePath), options: [:])
    try handler.perform([request])
    if let requestError {
        throw requestError
    }

    let imageWidth = CGFloat(size.width)
    let imageHeight = CGFloat(size.height)
    let sorted = observations.sorted {
        let aTop = 1.0 - $0.boundingBox.maxY
        let bTop = 1.0 - $1.boundingBox.maxY
        if abs(aTop - bTop) > 0.015 {
            return aTop < bTop
        }
        return $0.boundingBox.minX < $1.boundingBox.minX
    }

    var elements: [[String: Any]] = []
    for observation in sorted {
        if elements.count >= maxElements {
            break
        }
        guard let candidate = observation.topCandidates(1).first else {
            continue
        }
        let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            continue
        }

        let box = observation.boundingBox
        let x = CGFloat(box.minX) * imageWidth
        let y = CGFloat(1.0 - box.maxY) * imageHeight
        let width = CGFloat(box.width) * imageWidth
        let height = CGFloat(box.height) * imageHeight
        if width < 2 || height < 2 {
            continue
        }

        let centerX = x + width / 2
        let centerY = y + height / 2
        let rx = Int((centerX / imageWidth * 1000).rounded())
        let ry = Int((centerY / imageHeight * 1000).rounded())
        let confidence = candidate.confidence.isFinite ? Double(candidate.confidence) : 0.0

        elements.append([
            "id": elements.count + 1,
            "source": "vision_ocr",
            "role": "text",
            "text": text,
            "label": text,
            "confidence": confidence,
            "rect_px": compactFrame(x, y, width, height),
            "rect": compactFrame(x / imageWidth * 1000, y / imageHeight * 1000, width / imageWidth * 1000, height / imageHeight * 1000),
            "tap": ["rx": rx, "ry": ry],
            "tap_px": ["x": Int(centerX.rounded()), "y": Int(centerY.rounded())]
        ])
    }

    return elements
}

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("usage: compact_vision.swift <input.png> <output.json> [max_elements]\n", stderr)
    exit(2)
}

let imagePath = args[1]
let outputPath = args[2]
let maxElements = args.count >= 4 ? (Int(args[3]) ?? 300) : 300

do {
    guard let size = imageSize(at: imagePath) else {
        throw NSError(domain: "compact_vision", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to read image size"])
    }
    let elements = try compactTextElements(imagePath: imagePath, maxElements: maxElements)
    let payload: [String: Any] = [
        "source": "iphone_mirror_screenshot_vision_ocr",
        "generated_at": ISO8601DateFormatter().string(from: Date()),
        "image": [
            "path": imagePath,
            "width": size.width,
            "height": size.height
        ],
        "element_count": elements.count,
        "texts": elements.compactMap { $0["text"] as? String },
        "elements": elements
    ]
    try writeJSON(payload, to: outputPath)
    print(outputPath)
} catch {
    let nsError = error as NSError
    fputs("compact Vision failed: \(nsError.domain) code=\(nsError.code) \(nsError.localizedDescription)\n", stderr)
    exit(1)
}
