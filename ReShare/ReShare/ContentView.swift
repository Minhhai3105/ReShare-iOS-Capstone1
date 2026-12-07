import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if appState.isRestoringSession {
                ProgressView("Đang kiểm tra tài khoản...")
            } else if appState.isAuthenticated, let userID = appState.currentUserId {
                SignedInContentView(userID: userID)
                    .id(userID)
            } else {
                LoginView()
            }
        }
        .task { await appState.restoreSession() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await appState.validateCurrentSession() }
                CatalogPublishQueue.shared.resume()
            }
        }
        .preferredColorScheme(.light)
        // Cỡ chữ co giãn theo cài đặt iPhone (scaledFont) nhưng chặn ở xxLarge để bố cục không vỡ.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .dismissKeyboardOnInteraction()
    }
}

private struct SignedInContentView: View {
    @StateObject private var onboarding: AccountOnboarding

    init(userID: String) {
        _onboarding = StateObject(wrappedValue: AccountOnboarding(userID: userID))
    }

    var body: some View {
        if let page = onboarding.page {
            OnboardingView(
                currentPage: Binding(get: { onboarding.page ?? page }, set: onboarding.show),
                onFinished: onboarding.finish
            )
        } else {
            MainTabView()
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
}
