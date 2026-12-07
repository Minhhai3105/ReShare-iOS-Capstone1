import SwiftUI

struct RegisterView: View {
    private enum Field: Hashable {
        case fullName
        case email
        case phoneNumber
        case password
        case confirmPassword
    }

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appState: AppState
    @StateObject private var viewModel = AuthViewModel()

    // Giữ trạng thái ô nhập bằng @State cục bộ để gõ tiếng Việt mượt 60/120fps,
    // tránh bắn Combine objectWillChange toàn form ở mỗi ký tự/dấu thanh.
    @State private var fullName: String = ""
    @State private var email: String = ""
    @State private var phoneNumber: String = ""
    @State private var password: String = ""
    @State private var confirmPassword: String = ""
    @State private var isAgreeToTerms: Bool = false

    @State private var isPasswordVisible: Bool = false
    @State private var isConfirmPasswordVisible: Bool = false
    @FocusState private var focusedField: Field?

    var onNavigateToLogin: (() -> Void)?

    // Parse Markdown một lần duy nhất thay vì parse lại ở mỗi lần gõ phím.
    private static let termsAgreementText: AttributedString = {
        let markdown = "Tôi đủ 16 tuổi (hoặc có cha mẹ, người giám hộ đồng ý) và đồng ý với "
            + "[Điều khoản sử dụng](\(Constants.Links.termsOfUse.absoluteString)) cùng "
            + "[Chính sách quyền riêng tư](\(Constants.Links.privacyPolicy.absoluteString)) của ReShare."
        return (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }()

    var body: some View {
        ZStack {
            // Nền phủ full màn hình
            AppColors.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    topBarView
                        .padding(.top, 8)

                    headerTitleView
                        .padding(.top, 4)

                    formFieldsView
                        // Chỉ xóa thông báo lỗi khi thực sự đang có lỗi, tránh phát objectWillChange thừa mỗi lần gõ.
                        .onChange(of: fullName) { _, _ in clearErrorIfNeeded() }
                        .onChange(of: email) { _, _ in clearErrorIfNeeded() }
                        .onChange(of: phoneNumber) { _, _ in clearErrorIfNeeded() }
                        .onChange(of: password) { _, _ in clearErrorIfNeeded() }
                        .onChange(of: confirmPassword) { _, _ in clearErrorIfNeeded() }

                    termsCheckboxView

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .scaledFont(size: 13, weight: .medium)
                            .foregroundColor(AppColors.rejected)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    createAccountButton
                        .padding(.top, 6)

                    loginLinkView
                        .padding(.top, 8)

                    trustBadgeView
                        .padding(.top, 10)
                        .padding(.bottom, 24)
                }
                .padding(.horizontal, 20)
            }
        }
        .navigationBarHidden(true)
    }

    private func clearErrorIfNeeded() {
        if viewModel.errorMessage != nil {
            viewModel.errorMessage = nil
        }
    }

    private var topBarView: some View {
        HStack {
            Button(action: { dismiss() }) {
                Image(systemName: "chevron.left")
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(AppColors.primary)
                    .frame(width: 38, height: 38)
                    .background(
                        Circle()
                            .fill(Color.white)
                            .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
                    )
            }
            .accessibilityLabel("Quay lại")

            Spacer()

            HStack(spacing: 5) {
                // Logo ReShare (cùng asset với Splash/Onboarding và icon app)
                Image("AvatarApp")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
                    .accessibilityHidden(true)

                Text("ReShare VN")
                    .scaledFont(size: 13, weight: .semibold, design: .rounded)
                    .foregroundStyle(AppColors.primary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(AppColors.primarySoft)
            .clipShape(Capsule())

            Spacer()

            Color.clear.frame(width: 38, height: 38)
        }
    }

    private var headerTitleView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Tạo tài khoản")
                .scaledFont(size: 30, weight: .bold, design: .rounded)
                .foregroundColor(AppColors.textPrimary)
            Text("Tham gia cộng đồng ReShare để quyên góp và trao tặng đồ dùng còn tốt.")
                .scaledFont(size: 14, weight: .regular)
                .foregroundColor(AppColors.textSecondary)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var formFieldsView: some View {
        VStack(spacing: 16) {
            // 1. Họ và tên
            inputSection(title: "Họ và tên", field: .fullName) {
                HStack(spacing: 12) {
                    leadingFieldIcon("person")

                    TextField("Ví dụ: Nguyễn Văn An", text: $fullName)
                        .scaledFont(size: 15)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .fullName)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .email }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            // 2. Email
            inputSection(title: "Email", field: .email) {
                HStack(spacing: 12) {
                    leadingFieldIcon("envelope")

                    TextField("Địa chỉ email", text: $email)
                        .scaledFont(size: 15)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .phoneNumber }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            // 3. Số điện thoại: không bắt buộc (PhoneNumberRule)
            inputSection(title: "Số điện thoại (không bắt buộc)", field: .phoneNumber) {
                HStack(spacing: 8) {
                    leadingFieldIcon("iphone")

                    HStack(spacing: 4) {
                        Text(" +84")
                            .scaledFont(size: 15, weight: .semibold, design: .rounded)
                            .foregroundColor(AppColors.textPrimary)

                        Divider()
                            .frame(height: 18)
                            .background(AppColors.border)
                    }
                    .padding(.trailing, 4)
                    .allowsHitTesting(false)

                    TextField("012 345 6789", text: $phoneNumber)
                        .scaledFont(size: 15)
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)
                        .focused($focusedField, equals: .phoneNumber)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            if !isPhoneValid {
                Text(PhoneNumberRule.invalidMessage)
                    .scaledFont(size: 12)
                    .foregroundColor(AppColors.rejected)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // 4. Mật khẩu
            // Dùng .textContentType(.oneTimeCode) cho 2 ô mật khẩu đăng ký khi chưa cấu hình Associated Domains
            // để tránh tiến trình AutoFill/Strong Password của iOS khóa luồng gõ phím và đè lên ô xác nhận.
            inputSection(title: "Mật khẩu", field: .password) {
                HStack(spacing: 12) {
                    leadingFieldIcon("lock")

                    Group {
                        if isPasswordVisible {
                            TextField("Ít nhất 8 ký tự", text: $password)
                        } else {
                            SecureField("Ít nhất 8 ký tự", text: $password)
                        }
                    }
                    .scaledFont(size: 15)
                    .textContentType(.oneTimeCode)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .password)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .confirmPassword }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    Button(action: {
                        let keepFocus = (focusedField == .password)
                        isPasswordVisible.toggle()
                        if keepFocus {
                            DispatchQueue.main.async { focusedField = .password }
                        }
                    }) {
                        Image(systemName: isPasswordVisible ? "eye" : "eye.slash")
                            .scaledFont(size: 15)
                            .foregroundStyle(AppColors.textTertiary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(isPasswordVisible ? "Ẩn mật khẩu" : "Hiện mật khẩu")
                }
            }

            if isPasswordTooShort {
                Text("Mật khẩu cần ít nhất 8 ký tự.")
                    .scaledFont(size: 12)
                    .foregroundColor(AppColors.rejected)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // 5. Nhập lại mật khẩu
            inputSection(title: "Nhập lại mật khẩu", field: .confirmPassword) {
                HStack(spacing: 12) {
                    leadingFieldIcon("ellipsis.rectangle")

                    Group {
                        if isConfirmPasswordVisible {
                            TextField("Nhập lại mật khẩu", text: $confirmPassword)
                        } else {
                            SecureField("Nhập lại mật khẩu", text: $confirmPassword)
                        }
                    }
                    .scaledFont(size: 15)
                    .textContentType(.oneTimeCode)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .confirmPassword)
                    .submitLabel(.done)
                    .onSubmit { focusedField = nil }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    Button(action: {
                        let keepFocus = (focusedField == .confirmPassword)
                        isConfirmPasswordVisible.toggle()
                        if keepFocus {
                            DispatchQueue.main.async { focusedField = .confirmPassword }
                        }
                    }) {
                        Image(systemName: isConfirmPasswordVisible ? "eye" : "eye.slash")
                            .scaledFont(size: 15)
                            .foregroundStyle(AppColors.textTertiary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(isConfirmPasswordVisible ? "Ẩn mật khẩu nhập lại" : "Hiện mật khẩu nhập lại")
                }
            }
            if !confirmPassword.isEmpty && password != confirmPassword {
                Text("Mật khẩu xác nhận không khớp.")
                    .scaledFont(size: 12)
                    .foregroundColor(AppColors.rejected)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func leadingFieldIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .scaledFont(size: 17)
            .foregroundStyle(AppColors.textTertiary)
            .frame(width: 20)
            .allowsHitTesting(false)
    }

    private func inputSection<Content: View>(
        title: String,
        field: Field,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .scaledFont(size: 14, weight: .semibold)
                .foregroundColor(AppColors.textPrimary)

            HStack {
                content()
            }
            .padding(.leading, 14)
            .padding(.trailing, (field == .password || field == .confirmPassword) ? 4 : 14)
            .frame(height: 52)
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .onTapGesture {
                if focusedField != field {
                    focusedField = field
                    DispatchQueue.main.async {
                        if focusedField != field { focusedField = field }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.02), radius: 6, x: 0, y: 2)
            )
        }
    }

    // Đồng ý điều khoản trước khi tạo tài khoản (App Store Guideline 1.2: người dùng phải đồng ý
    // điều khoản không dung thứ nội dung xấu). Hai link mở trang pháp lý trên website.
    private var termsCheckboxView: some View {
        HStack(alignment: .top, spacing: 6) {
            Button(action: { isAgreeToTerms.toggle() }) {
                Image(systemName: isAgreeToTerms ? "checkmark.square.fill" : "square")
                    .scaledFont(size: 20)
                    .foregroundColor(isAgreeToTerms ? AppColors.primary : AppColors.textTertiary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Đồng ý điều khoản sử dụng và chính sách quyền riêng tư")
            .accessibilityValue(isAgreeToTerms ? "Đã chọn" : "Chưa chọn")

            Text(Self.termsAgreementText)
                .scaledFont(size: 13)
                .foregroundColor(AppColors.textSecondary)
                .tint(AppColors.primary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var createAccountButton: some View {
        let valid = isFormValid
        return Button(action: handleCreateAccount) {
            HStack(spacing: 8) {
                if viewModel.isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text("Tạo tài khoản")
                        .scaledFont(size: 16, weight: .semibold, design: .rounded)
                    Image(systemName: "arrow.right")
                        .scaledFont(size: 14, weight: .semibold)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .foregroundColor(.white)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(valid ? AppColors.primary : AppColors.border)
                    .shadow(color: valid ? AppColors.primary.opacity(0.3) : Color.clear, radius: 10, x: 0, y: 4)
            )
        }
        .disabled(!valid || viewModel.isLoading)
    }

    // Link Đăng Nhập
    private var loginLinkView: some View {
        HStack(spacing: 5) {
            Text("Đã có tài khoản?")
                .scaledFont(size: 14)
                .foregroundColor(AppColors.textSecondary)

            Button("Đăng nhập") {
                if let onNavigateToLogin = onNavigateToLogin {
                    onNavigateToLogin()
                } else {
                    dismiss()
                }
            }
            .scaledFont(size: 14, weight: .bold)
            .foregroundColor(AppColors.primary)
        }
    }

    private var trustBadgeView: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.shield.fill")
                .scaledFont(size: 13)
                .foregroundColor(AppColors.primary)
                .accessibilityHidden(true)

            Text("Có báo cáo vi phạm và chặn người dùng để giữ cộng đồng an toàn")
                .scaledFont(size: 11, weight: .medium)
                .foregroundColor(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(AppColors.primarySoft.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Kiểm tra dữ liệu nhập

    private var isPhoneValid: Bool {
        PhoneNumberRule.isValid(phoneNumber)
    }

    /// Đã gõ mật khẩu nhưng chưa đủ 8 ký tự: nút Tạo tài khoản bị khoá nên phải nói rõ lý do.
    private var isPasswordTooShort: Bool {
        !password.isEmpty && password.count < 8
    }

    private var isFormValid: Bool {
        isAgreeToTerms &&
        password.count >= 8 &&
        password == confirmPassword &&
        !fullName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !email.trimmingCharacters(in: .whitespaces).isEmpty &&
        isPhoneValid
    }

    private func handleCreateAccount() {
        focusedField = nil
        guard password == confirmPassword else {
            viewModel.errorMessage = "Mật khẩu xác nhận không khớp!"
            return
        }
        guard isAgreeToTerms else {
            viewModel.errorMessage = "Vui lòng đồng ý với Điều khoản sử dụng và Chính sách quyền riêng tư"
            return
        }
        viewModel.fullName = fullName
        viewModel.email = email
        viewModel.phoneNumber = phoneNumber
        viewModel.password = password
        viewModel.register(appState: appState)
    }
}

#Preview {
    RegisterView()
        .environmentObject(AppState())
}
