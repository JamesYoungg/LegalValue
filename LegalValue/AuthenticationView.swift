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
                // 背景色保持品牌深色
                Color(red: 0.11, green: 0.11, blue: 0.12).ignoresSafeArea()
                
                welcomeView
                
                // --- 优化后的加载层：移除丑陋白框，改用毛玻璃高级材质 ---
                if isLoggingIn {
                    ZStack {
                        // 使用超薄材质全屏覆盖，背景若隐若现
                        Rectangle()
                            .fill(.ultraThinMaterial)
                            .ignoresSafeArea()
                        
                        VStack(spacing: 20) {
                            ProgressView()
                                .controlSize(.large)
                                .tint(.white)
                            
                            Text("正在开启正义之门...")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.8))
                                .tracking(1)
                        }
                    }
                    .transition(.opacity.animation(.easeInOut))
                }
            }
            .foregroundStyle(.white)
        }
    }
    
    var welcomeView: some View {
        VStack(spacing: 40) {
            Spacer()
            VStack(spacing: 16) {
                // 图标
                Image(systemName: "scalemass.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(.white)
                
                // 1. 修改名称：纯中文，去掉 LegalValue
                Text("律值")
                    .font(.largeTitle)
                    .bold()
                    .fontDesign(.serif)
                
                // 2. 修改 Slogan：更新为新文案
                Text("计算每一秒正义的真实代价")
                    .font(.body)
                    .foregroundStyle(.gray)
                    .tracking(2)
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
                
                Text("安全 · 隐私 · 便捷 (开发预览)")
                    .font(.caption)
                    .foregroundStyle(.gray.opacity(0.5))
            }
            .padding(.bottom, 50)
        }
    }
    
    func simulateLogin() {
        withAnimation { isLoggingIn = true }
        // 增加平滑度感官
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.spring()) {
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
