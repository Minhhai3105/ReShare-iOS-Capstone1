// swift-tools-version: 5.9
import PackageDescription

// Chạy cùng file logic được app sử dụng; không thay SDK hoặc thêm dependency.
let package = Package(
    name: "ReShareCore",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [.library(name: "ReShareCore", targets: ["ReShareCore"])],
    targets: [
        .target(name: "ReShareCore", path: "ReShare/Core", sources: ["AIPhotoAggregation.swift", "AccountOnboarding.swift", "DonationQuantity.swift", "ReShareAPIConfiguration.swift", "CampaignRecord.swift", "ContentFilter.swift", "HubDisplayName.swift", "GoogleSignInSetup.swift", "PhoneNumberRule.swift", "CatalogPublishJob.swift", "CatalogPublishStore.swift", "CatalogPublishQueue.swift", "VietnameseDateText.swift"]),
        .target(name: "DonationStatusModel", path: "ReShare/Models", sources: ["DonationStatus.swift"]),
        .testTarget(name: "ReShareCoreTests", dependencies: ["ReShareCore", "DonationStatusModel"], path: "ReShareCoreTests")
    ]
)
