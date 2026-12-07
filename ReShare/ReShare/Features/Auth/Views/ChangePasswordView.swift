import SwiftUI

struct ChangePasswordView: View {
    private enum Field: Hashable {
        case currentPassword
        case newPassword
        case confirmation
    }

    @Environment(\.dismiss) private var dismiss
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmation = ""
    @State private var didSubmit = false
    @State private var isSaving = false
    @State private var showSuccess = false
    @State private var requestError: String?
    @FocusState private var focusedField: Field?

    private var validationError: String? {
        if currentPassword.isEmpty { return "Vui lòng nhập mật khẩu hiện tại." }
        if newPassword.count < 8 { return "Mật khẩu mới phải có ít nhất 8 ký tự." }
        if newPassword.utf8.elementsEqual(currentPassword.utf8) { return "Mật khẩu mới phải khác mật khẩu hiện tại." }
        if !newPassword.utf8.elementsEqual(confirmation.utf8) { return "Mật khẩu nhập lại không khớp." }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    passwordField(
                        "Mật khẩu hiện tại",
                        text: $currentPassword,
                        field: .currentPassword,
                        contentType: .password,
                        submitLabel: .next,
                        onSubmit: { focusedField = .newPassword }
                    )
                    // Dùng .oneTimeCode cho 2 ô mật khẩu mới khi app chưa cấu hình Associated Domains trả phí
                    // để tránh tiến trình AutoFill/Strong Password khóa bàn phím và che ô nhập lại.
                    passwordField(
                        "Mật khẩu mới",
                        text: $newPassword,
                        field: .newPassword,
                        contentType: .oneTimeCode,
                        submitLabel: .next,
                        onSubmit: { focusedField = .confirmation }
                    )
                    passwordField(
                        "Nhập lại mật khẩu mới",
                        text: $confirmation,
                        field: .confirmation,
                        contentType: .oneTimeCode,
                        submitLabel: .done,
                        onSubmit: { focusedField = nil }
                    )

                    if let error = (didSubmit ? validationError : nil) ?? requestError {
                        Text(error)
                            .scaledFont(size: 13, weight: .medium)
                            .foregroundStyle(AppColors.rejected)
                    }

                    Button(action: changePassword) {
                        HStack(spacing: 8) {
                            if isSaving { ProgressView().tint(.white) }
                            Text(isSaving ? "Đang đổi mật khẩu…" : "Đổi mật khẩu")
                                .scaledFont(size: 16, weight: .semibold)
                        }
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(.white)
                        .background(AppColors.primary.opacity(isSaving ? 0.55 : 1), in: RoundedRectangle(cornerRadius: 14))
                    }
                    .disabled(isSaving)
                }
                .padding(20)
            }
            .background(AppColors.background.ignoresSafeArea())
            .navigationTitle("Đổi mật khẩu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                        .disabled(isSaving)
                }
            }
            .alert("Đã đổi mật khẩu", isPresented: $showSuccess) {
                Button("Xong") { dismiss() }
            }
        }
        .interactiveDismissDisabled(isSaving)
        .onDisappear(perform: clearPasswords)
    }

    private func passwordField(
        _ label: String,
        text: Binding<String>,
        field: Field,
        contentType: UITextContentType,
        submitLabel: SubmitLabel,
        onSubmit: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .scaledFont(size: 14, weight: .semibold)
                .foregroundStyle(AppColors.textPrimary)
            SecureField(label, text: text)
                .textContentType(contentType)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focusedField, equals: field)
                .submitLabel(submitLabel)
                .onSubmit(onSubmit)
                .disabled(isSaving)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(.background, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppColors.border, lineWidth: 1))
        }
    }

    private func clearPasswords() {
        currentPassword = ""
        newPassword = ""
        confirmation = ""
    }

    private func changePassword() {
        guard !isSaving else { return }
        didSubmit = true
        requestError = nil
        guard validationError == nil else { return }
        focusedField = nil
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await AuthService.shared.changePassword(currentPassword: currentPassword, newPassword: newPassword)
                didSubmit = false
                clearPasswords()
                showSuccess = true
            } catch {
                requestError = (error as? AuthService.PasswordChangeError)?.errorDescription
                    ?? "Chưa đổi được mật khẩu. Vui lòng thử lại sau."
            }
        }
    }
}
