import CoreML
import ImageIO
import UIKit
import Vision

/// Gợi ý một trong ba danh mục mà model ReShare v8 đã được huấn luyện.
enum CatalogCategoryClassifier {
    static let modelVersion = "ReShare_v8_baseline_01"

    struct Prediction {
        let category: DonationCategory
        let confidence: Double
        let durationMs: Double
    }

    struct MultiPrediction {
        let category: DonationCategory
        let confidence: Double
        let photoCount: Int
        let photosDisagree: Bool
        let durationMs: Double
    }

    static func suggest(from image: UIImage, completion: @escaping (String?) -> Void) {
        predict(from: image) { prediction in
            completion(prediction?.category.title)
        }
    }

    static func predict(from image: UIImage, completion: @escaping (Prediction?) -> Void) {
        guard let cgImage = image.cgImage else {
            DispatchQueue.main.async { completion(nil) }
            return
        }

        let imageOrientation = orientation(for: image.imageOrientation)

        DispatchQueue.global(qos: .userInitiated).async {
            let prediction: Prediction?

            do {
                let startedAt = ProcessInfo.processInfo.systemUptime
                let coreMLModel = try ReShare_v8_baseline_01(
                    configuration: MLModelConfiguration()
                ).model
                let visionModel = try VNCoreMLModel(for: coreMLModel)
                let request = VNCoreMLRequest(model: visionModel)
                let handler = VNImageRequestHandler(
                    cgImage: cgImage,
                    orientation: imageOrientation,
                    options: [:]
                )

                try handler.perform([request])
                let observation = (request.results as? [VNClassificationObservation])?
                    .max(by: { $0.confidence < $1.confidence })
                let category = Self.category(for: observation?.identifier ?? "")
                if let category, let observation, observation.confidence.isFinite {
                    prediction = Prediction(
                        category: category,
                        confidence: Double(observation.confidence),
                        durationMs: (ProcessInfo.processInfo.systemUptime - startedAt) * 1000
                    )
                } else {
                    prediction = nil
                }
            } catch {
                prediction = nil
            }

            DispatchQueue.main.async {
                completion(prediction)
            }
        }
    }

    /// Phân loại toàn bộ ảnh trong một lần nạp model rồi gộp xác suất bằng `AIPhotoAggregation`.
    static func predictAll(from images: [UIImage], completion: @escaping (MultiPrediction?) -> Void) {
        let preparedImages: [(cgImage: CGImage, orientation: CGImagePropertyOrientation)] = images.compactMap { image in
            guard let cgImage = image.cgImage else { return nil }
            return (cgImage, orientation(for: image.imageOrientation))
        }

        guard !preparedImages.isEmpty else {
            DispatchQueue.main.async { completion(nil) }
            return
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let multiPrediction: MultiPrediction?

            do {
                let startedAt = ProcessInfo.processInfo.systemUptime
                let coreMLModel = try ReShare_v8_baseline_01(
                    configuration: MLModelConfiguration()
                ).model
                let visionModel = try VNCoreMLModel(for: coreMLModel)

                var perPhotoScores: [[String: Double]] = []
                perPhotoScores.reserveCapacity(preparedImages.count)

                for item in preparedImages {
                    let scores: [String: Double]? = autoreleasepool {
                        let request = VNCoreMLRequest(model: visionModel)
                        let handler = VNImageRequestHandler(
                            cgImage: item.cgImage,
                            orientation: item.orientation,
                            options: [:]
                        )
                        do {
                            try handler.perform([request])
                            guard let observations = request.results as? [VNClassificationObservation] else {
                                return nil
                            }
                            var mapped: [String: Double] = [:]
                            for observation in observations where observation.confidence.isFinite {
                                mapped[observation.identifier] = Double(observation.confidence)
                            }
                            return mapped
                        } catch {
                            return nil
                        }
                    }

                    if let scores {
                        perPhotoScores.append(scores)
                    }
                }

                if let aggregated = AIPhotoAggregation.aggregate(perPhotoScores),
                   let category = Self.category(for: aggregated.label) {
                    multiPrediction = MultiPrediction(
                        category: category,
                        confidence: aggregated.confidence,
                        photoCount: aggregated.photoCount,
                        photosDisagree: aggregated.photosDisagree,
                        durationMs: (ProcessInfo.processInfo.systemUptime - startedAt) * 1000
                    )
                } else {
                    multiPrediction = nil
                }
            } catch {
                multiPrediction = nil
            }

            DispatchQueue.main.async {
                completion(multiPrediction)
            }
        }
    }

    private static func category(for label: String) -> DonationCategory? {
        switch label {
        case "books": return .books
        case "clothing": return .clothing
        case "household_items": return .household
        default: return nil
        }
    }

    private static func orientation(
        for value: UIImage.Orientation
    ) -> CGImagePropertyOrientation {
        switch value {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
