import SwiftUI

struct ProfileView: View {
    // MARK: - 数据持久化 (User Preferences)
    @AppStorage("userName") private var userName = "陈律师"
    @AppStorage("userTitle") private var userTitle = "独立律师 / 合伙人"
    @AppStorage("userLocation") private var userLocation = "中国 · 南京"
    @AppStorage("userMotto") private var userMotto = "受人之托，忠人之事"
    @AppStorage("isVIPUser") private var isVIPUser = false
    
    @State private var showEditSheet = false
    
    // 视觉常量
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.95)
    
    var body: some View {
        NavigationStack {
            ZStack {
                paperWhite.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        // 1. 数字化名片卡片
                        BusinessCardView(
                            name: userName,
                            title: userTitle,
                            location: userLocation,
                            motto: userMotto,
                            isVIP: isVIPUser,
                            color: carbonBlack
                        )
                        .padding(.top, 20)
                        .onTapGesture { showEditSheet = true }
                        
                        // 2. 功能菜单
                        VStack(spacing: 0) {
                            MenuRow(icon: "crown.fill", title: "会员状态", value: isVIPUser ? "PRO 专业版" : "免费版", color: .orange) {
                                withAnimation { isVIPUser.toggle() }
                            }
                            
                            Divider().padding(.leading, 50)
                            
                            MenuRow(icon: "icloud.fill", title: "数据同步", value: "已开启", color: .blue)
                            Divider().padding(.leading, 50)
                            
                            MenuRow(icon: "lock.shield.fill", title: "隐私设置", value: "", color: .green)
                            Divider().padding(.leading, 50)
                            
                            MenuRow(icon: "gearshape.fill", title: "通用设置", value: "", color: .gray)
                        }
                        .background(Color.white)
                        .cornerRadius(16)
                        .padding(.horizontal)
                        .shadow(color: .black.opacity(0.03), radius: 10, x: 0, y: 5)
                        
                        // 3. 底部版本信息
                        VStack(spacing: 4) {
                            Text("律值 LegalValue v13.1").font(.caption).bold()
                            Text("Designed for Independent Lawyers").font(.caption2)
                        }
                        .foregroundStyle(.secondary)
                        .padding(.top, 40)
                    }
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("我")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("编辑") { showEditSheet = true }
                }
            }
            .sheet(isPresented: $showEditSheet) {
                EditProfileSheet(
                    name: $userName,
                    title: $userTitle,
                    location: $userLocation,
                    motto: $userMotto
                )
                .presentationDetents([.medium])
            }
        }
    }
}

// MARK: - 子组件：名片视图
struct BusinessCardView: View {
    let name: String
    let title: String
    let location: String
    let motto: String
    let isVIP: Bool
    let color: Color
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            // 背景
            RoundedRectangle(cornerRadius: 20)
                .fill(color)
                .shadow(color: color.opacity(0.3), radius: 15, x: 0, y: 8)
            
            // 装饰纹理 (模拟高级纸张/碳纤维)
            Circle()
                .stroke(Color.white.opacity(0.05), lineWidth: 40)
                .frame(width: 300, height: 300)
                .offset(x: 150, y: -100)
            
            VStack(alignment: .leading, spacing: 0) {
                // 顶部：头像与 VIP
                HStack(alignment: .top) {
                    Circle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 60, height: 60)
                        .overlay {
                            Text(name.prefix(1))
                                .font(.title).bold()
                                .foregroundStyle(.white)
                        }
                    
                    Spacer()
                    
                    if isVIP {
                        HStack(spacing: 4) {
                            Image(systemName: "crown.fill")
                            Text("PRO")
                        }
                        .font(.caption).bold()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(LinearGradient(colors: [.yellow, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .foregroundStyle(color)
                        .clipShape(Capsule())
                    }
                }
                .padding(.bottom, 24)
                
                // 名字与头衔
                Text(name)
                    .font(.title).bold()
                    .foregroundStyle(.white)
                    .padding(.bottom, 4)
                
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.bottom, 24)
                
                Divider().background(Color.white.opacity(0.2))
                    .padding(.bottom, 16)
                
                // 底部信息
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(location, systemImage: "mappin.and.ellipse")
                            .font(.caption)
                        Label(motto, systemImage: "quote.opening")
                            .font(.caption).italic()
                    }
                    .foregroundStyle(.white.opacity(0.6))
                    
                    Spacer()
                    
                    Image(systemName: "qrcode")
                        .font(.largeTitle)
                        .foregroundStyle(.white.opacity(0.2))
                }
            }
            .padding(24)
        }
        .frame(height: 240)
        .padding(.horizontal)
    }
}

// MARK: - 子组件：菜单行
struct MenuRow: View {
    let icon: String
    let title: String
    let value: String
    let color: Color
    var action: (() -> Void)? = nil
    
    var body: some View {
        Button {
            action?()
        } label: {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(color)
                    .cornerRadius(8)
                
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                
                Spacer()
                
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.gray.opacity(0.5))
            }
            .padding(16)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 子组件：编辑表单
struct EditProfileSheet: View {
    @Binding var name: String
    @Binding var title: String
    @Binding var location: String
    @Binding var motto: String
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("您的称呼 (如: 张律师)", text: $name)
                    TextField("职业身份 (如: 合伙人)", text: $title)
                }
                
                Section("详细资料") {
                    HStack {
                        Image(systemName: "mappin.and.ellipse").foregroundStyle(.gray)
                        TextField("所在地 (如: 北京)", text: $location)
                    }
                    HStack {
                        Image(systemName: "quote.opening").foregroundStyle(.gray)
                        TextField("座右铭 / 签名", text: $motto)
                    }
                }
            }
            .navigationTitle("编辑资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
