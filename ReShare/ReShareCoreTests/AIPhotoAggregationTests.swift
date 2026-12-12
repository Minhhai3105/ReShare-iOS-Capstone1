import Foundation
import XCTest
@testable import ReShareCore

final class AIPhotoAggregationTests: XCTestCase {
    func testThreeClothingPhotosAgreeAndKeepCount() throws {
        let result = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["clothing": 0.90, "books": 0.06, "household_items": 0.04],
            ["clothing": 0.84, "books": 0.10, "household_items": 0.06],
            ["clothing": 0.96, "books": 0.02, "household_items": 0.02]
        ]))

        XCTAssertEqual(result.label, "clothing")
        XCTAssertEqual(result.confidence, 0.90, accuracy: 1e-9)
        XCTAssertEqual(result.photoCount, 3)
        XCTAssertFalse(result.photosDisagree)
    }

    func testSinglePhotoMatchesItsOwnTopLabel() throws {
        let result = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["books": 0.12, "clothing": 0.08, "household_items": 0.80]
        ]))

        XCTAssertEqual(result.label, "household_items")
        XCTAssertEqual(result.confidence, 0.80, accuracy: 1e-9)
        XCTAssertEqual(result.photoCount, 1)
        XCTAssertFalse(result.photosDisagree)
    }

    func testEmptyOrAllInvalidPhotosReturnNil() {
        XCTAssertNil(AIPhotoAggregation.aggregate([]))
        XCTAssertNil(AIPhotoAggregation.aggregate([[:], [:]]))
        XCTAssertNil(AIPhotoAggregation.aggregate([
            ["unknown_class": 0.99],
            ["books": .nan, "clothing": .infinity, "household_items": -0.2]
        ]))
    }

    func testConfidentDisagreementAcrossPhotosSetsFlag() throws {
        // 2 ảnh quần áo chắc chắn + 1 ảnh sách chắc chắn → nhãn theo trung bình là quần áo, nhưng bật cảnh báo lệch.
        let result = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["clothing": 0.90, "books": 0.05, "household_items": 0.05],
            ["clothing": 0.85, "books": 0.10, "household_items": 0.05],
            ["clothing": 0.05, "books": 0.90, "household_items": 0.05]
        ]))

        XCTAssertEqual(result.label, "clothing")
        XCTAssertEqual(result.confidence, 0.60, accuracy: 1e-9)
        XCTAssertEqual(result.photoCount, 3)
        XCTAssertTrue(result.photosDisagree)
    }

    func testLowConfidenceDifferentPhotoDoesNotTriggerDisagreement() throws {
        // Ảnh thứ 3 nghiêng về sách nhưng chỉ 0.55 (< 0.6) nên không tính vào việc xét lệch loại.
        let result = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["clothing": 0.90, "books": 0.05, "household_items": 0.05],
            ["clothing": 0.85, "books": 0.10, "household_items": 0.05],
            ["books": 0.55, "clothing": 0.35, "household_items": 0.10]
        ]))

        XCTAssertEqual(result.label, "clothing")
        XCTAssertEqual(result.confidence, 0.70, accuracy: 1e-9)
        XCTAssertEqual(result.photoCount, 3)
        XCTAssertFalse(result.photosDisagree)
    }

    func testAverageCalculationAndMissingLabelsTreatedAsZero() throws {
        let result = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["books": 0.9],
            ["books": 0.7]
        ]))

        XCTAssertEqual(result.label, "books")
        XCTAssertEqual(result.confidence, 0.8, accuracy: 1e-9)
        XCTAssertEqual(result.photoCount, 2)
        XCTAssertFalse(result.photosDisagree)

        // Ảnh 2 không có nhãn books → tính là 0; ảnh lỗi rỗng bị bỏ qua khỏi mẫu số.
        let withMissingAndInvalid = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["books": 0.8, "clothing": 0.2],
            ["clothing": 0.5, "household_items": 0.5],
            [:]
        ]))

        XCTAssertEqual(withMissingAndInvalid.photoCount, 2)
        XCTAssertEqual(withMissingAndInvalid.label, "books")
        XCTAssertEqual(withMissingAndInvalid.confidence, 0.4, accuracy: 1e-9)
        XCTAssertFalse(withMissingAndInvalid.photosDisagree)
    }

    func testExactTieBreaksByFixedOrderBooksThenClothingThenHousehold() throws {
        // Hòa giữa books và clothing (cùng trung bình 0.45) → chọn books.
        let booksVsClothing = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["books": 0.70, "clothing": 0.20, "household_items": 0.10],
            ["books": 0.20, "clothing": 0.70, "household_items": 0.10]
        ]))
        XCTAssertEqual(booksVsClothing.label, "books")
        XCTAssertEqual(booksVsClothing.confidence, 0.45, accuracy: 1e-9)
        XCTAssertTrue(booksVsClothing.photosDisagree)

        // Hòa giữa clothing và household_items (cùng trung bình 0.45) → chọn clothing.
        let clothingVsHousehold = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["books": 0.10, "clothing": 0.60, "household_items": 0.30],
            ["books": 0.10, "clothing": 0.30, "household_items": 0.60]
        ]))
        XCTAssertEqual(clothingVsHousehold.label, "clothing")
        XCTAssertEqual(clothingVsHousehold.confidence, 0.45, accuracy: 1e-9)
        XCTAssertTrue(clothingVsHousehold.photosDisagree)
    }

    func testDisagreementAtExactThresholdBoundary() throws {
        // Ngưỡng 0.6 tính inclusive (>= 0.6).
        let result = try XCTUnwrap(AIPhotoAggregation.aggregate([
            ["books": 0.60, "clothing": 0.20, "household_items": 0.20],
            ["clothing": 0.60, "books": 0.20, "household_items": 0.20]
        ]))
        XCTAssertEqual(result.label, "books")
        XCTAssertEqual(result.confidence, 0.40, accuracy: 1e-9)
        XCTAssertTrue(result.photosDisagree)
    }
}
