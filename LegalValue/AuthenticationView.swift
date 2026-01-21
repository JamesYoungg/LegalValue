import SwiftUI

// 用户状态管理 (模拟版 - 专为 Personal Team 设计)
class UserSession: ObservableObject {
    @Published var isLoggedIn: Bool = false
    @Published var userRole: UserRole? = nil
    @Published var userName: String = "陈律师"
    
    enum UserRole: String {
        case independent = "独立律师"
        case team = "团队律师"
    }
}

struct AuthenticationView: View {
    @StateObject private var session = UserSession()
    @State private var currentStep: AuthStep = .welcome
    @State private var isLoggingIn = false
    
    enum AuthStep { case welcome, roleSelection }
    
    var body: some View {
        if session.isLoggedIn {
            if session.userRole == nil {
                RoleSelectionView { role in
                    session.userRole = role
                }
            } else {
                MainTabView()
            }
        } else {
            ZStack {
                Color(red: 0.11, green: 0.11, blue: 0.12).ignoresSafeArea()
                welcomeView
                
                if isLoggingIn {
                    Color.black.opacity(0.5).ignoresSafeArea()
                    ProgressView("正在连接 Apple ID...")
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                }
            }
            .foregroundStyle(.white)
        }
    }
    
    var welcomeView: some View {
        VStack(spacing: 40) {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "scalemass.fill").font(.system(size: 80)).foregroundStyle(.white)
                Text("律值 LegalValue").font(.largeTitle).bold().fontDesign(.serif)
                Text("量化你的法律价值").font(.body).foregroundStyle(.gray).tracking(4)
            }
            Spacer()
            VStack(spacing: 16) {
                Button {
                    simulateLogin()
                } label: {
                    HStack {
                        Image(systemName: "apple.logo").font(.title2)
                        Text("通过 Apple 登录")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.white)
                    .foregroundStyle(.black)
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 30)
                Text("安全 · 隐私 · 便捷 (开发预览)").font(.caption).foregroundStyle(.gray.opacity(0.5))
            }
            .padding(.bottom, 50)
        }
    }
    
    func simulateLogin() {
        withAnimation { isLoggingIn = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation {
                isLoggingIn = false
                session.isLoggedIn = true
            }
        }
    }
}

struct RoleSelectionView: View {
    var onSelect: (UserSession.UserRole) -> Void
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            Text("选择您的身份").font(.largeTitle).bold()
            Button { onSelect(.independent) } label: {
                HStack {
                    Image(systemName: "briefcase.fill").font(.largeTitle).foregroundStyle(.black)
                    VStack(alignment: .leading) {
                        Text("独立律师 / 合伙人").font(.headline).foregroundStyle(.black)
                        Text("自负盈亏 · 案件管理").font(.caption).foregroundStyle(.gray)
                    }
                    Spacer()
                }
                .padding(24).background(Color.white).cornerRadius(16)
            }
            Spacer()
        }
        .padding(24).background(Color(red: 0.96, green: 0.96, blue: 0.97).ignoresSafeArea())
    }
}
