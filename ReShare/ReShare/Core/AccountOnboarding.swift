import Combine
import Foundation

/// Lưu tiến độ 3 màn chào đón theo từng mã tài khoản Firebase (UID) trên thiết bị.
/// Chỉ tài khoản mới tạo trên máy này mới hiện 3 màn giới thiệu; đổi sang tạo tài khoản khác
/// trên cùng iPhone vẫn hiện từ màn 1, còn tài khoản cũ đăng nhập lại vào thẳng Trang chủ.
final class AccountOnboarding: ObservableObject {
    @Published private(set) var page: Int?

    private let defaults: UserDefaults
    private let key: String?
    private static let pages = 0..<3
    private static let completed = -1

    private static func normalizedKey(for userID: String) -> String? {
        let trimmed = userID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return "onboarding.page." + trimmed
    }

    static func recordCreation(for userID: String, defaults: UserDefaults = .standard) {
        guard let key = normalizedKey(for: userID) else { return }
        if defaults.object(forKey: key) == nil {
            defaults.set(0, forKey: key)
        }
    }

    static func clear(for userID: String, defaults: UserDefaults = .standard) {
        guard let key = normalizedKey(for: userID) else { return }
        defaults.removeObject(forKey: key)
    }

    init(userID: String, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.key = Self.normalizedKey(for: userID)
        if let key,
           let saved = defaults.object(forKey: key) as? Int,
           Self.pages.contains(saved) {
            self.page = saved
        }
    }

    func show(_ nextPage: Int) {
        guard let key, page != nil, Self.pages.contains(nextPage) else { return }
        defaults.set(nextPage, forKey: key)
        page = nextPage
    }

    func finish() {
        guard let key else {
            page = nil
            return
        }
        defaults.set(Self.completed, forKey: key)
        page = nil
    }
}
