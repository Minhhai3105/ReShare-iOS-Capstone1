import Foundation

/// Gộp xác suất dự đoán Core ML từ nhiều ảnh (3–6 ảnh) của cùng một đơn thành một gợi ý duy nhất
/// và phát hiện khi các ảnh có vẻ thuộc nhiều loại đồ khác nhau.
/// Tách riêng chỉ dùng Foundation để chạy trực tiếp trong Swift package test (`ReShareCoreTests`).
enum AIPhotoAggregation {
    /// Thứ tự cố định của 3 nhãn model ReShare v8; cũng dùng để phân định khi xác suất trung bình bằng nhau.
    static let supportedLabels = ["books", "clothing", "household_items"]
    /// Ngưỡng xác suất tối thiểu cho gợi ý tự chọn và xét lệch loại giữa các ảnh.
    static let confidenceThreshold: Double = 0.6

    private static let supportedLabelSet = Set(supportedLabels)
    private static let tieTolerance: Double = 1e-12

    struct Result: Equatable {
        let label: String
        let confidence: Double
        let photoCount: Int
        let photosDisagree: Bool
    }

    /// Gộp danh sách kết quả từng ảnh (`[nhãn: xác suất]`) theo trung bình xác suất trên các ảnh hợp lệ.
    /// - Bỏ qua ảnh không có xác suất hợp lệ thuộc 3 nhãn hỗ trợ. Không còn ảnh hợp lệ trả về `nil`.
    /// - Nhãn bị thiếu ở một ảnh hợp lệ được tính là `0`.
    /// - `photosDisagree = true` khi có ít nhất 2 ảnh có nhãn cao nhất khác nhau và mỗi ảnh đó đều đạt `>= 0.6`.
    static func aggregate(_ perPhotoScores: [[String: Double]]) -> Result? {
        var validPhotos: [[String: Double]] = []
        validPhotos.reserveCapacity(perPhotoScores.count)

        for rawScores in perPhotoScores {
            var cleaned: [String: Double] = [:]
            for (label, value) in rawScores where supportedLabelSet.contains(label) && value.isFinite && value >= 0 {
                cleaned[label] = min(value, 1.0)
            }
            if !cleaned.isEmpty {
                validPhotos.append(cleaned)
            }
        }

        guard !validPhotos.isEmpty else { return nil }

        let count = Double(validPhotos.count)
        var bestLabel = supportedLabels[0]
        var bestAverage = -1.0

        for label in supportedLabels {
            var total = 0.0
            for scores in validPhotos {
                total += scores[label] ?? 0.0
            }
            let average = total / count
            if average > bestAverage + tieTolerance {
                bestAverage = average
                bestLabel = label
            }
        }

        var confidentTopLabels = Set<String>()
        for scores in validPhotos {
            guard let top = topPrediction(in: scores), top.confidence >= confidenceThreshold else {
                continue
            }
            confidentTopLabels.insert(top.label)
        }

        return Result(
            label: bestLabel,
            confidence: min(max(bestAverage, 0.0), 1.0),
            photoCount: validPhotos.count,
            photosDisagree: confidentTopLabels.count >= 2
        )
    }

    private static func topPrediction(in scores: [String: Double]) -> (label: String, confidence: Double)? {
        var bestLabel: String?
        var bestConfidence = -1.0

        for label in supportedLabels {
            guard let confidence = scores[label] else { continue }
            if confidence > bestConfidence + tieTolerance {
                bestConfidence = confidence
                bestLabel = label
            }
        }

        guard let bestLabel else { return nil }
        return (bestLabel, bestConfidence)
    }
}
