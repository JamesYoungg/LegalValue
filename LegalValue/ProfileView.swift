import SwiftUI
import SwiftData
import PhotosUI

// MARK: - 1. 主视图：个人中心
struct ProfileView: View {
    // User Preferences
    @AppStorage("userName") private var userName = "范律师"
    @AppStorage("userTitle") private var userTitle = "独立律师"
    @AppStorage("userLocation") private var userLocation = "中国 · 南京"
    @AppStorage("isVIPUser") private var isVIPUser = false
    
    // Global Data
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<LegalCase> { !$0.isArchived }) private var activeCases: [LegalCase]
    @Query(filter: #Predicate<LegalCase> { $0.isArchived }) private var archivedCases: [LegalCase]
    @Query private var allHearings: [Hearing]
    @Query private var allInvoices: [InvoiceItem]
    @Query private var allFlowItems: [FlowItem]
    
    // State
    @State private var showEditSheet = false
    @State private var selectedAvatarItem: PhotosPickerItem?
    @State private var avatarImage: UIImage? = nil
    
    // Colors
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.97)
    
    var body: some View {
        NavigationStack {
            ZStack {
                paperWhite.ignoresSafeArea()
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        
                        // MARK: - 1. 个人名片 (置顶)
                        ProfileCardWithAvatar(
                            name: userName,
                            title: userTitle,
                            location: userLocation,
                            isVIP: isVIPUser,
                            avatarImage: avatarImage,
                            onEdit: { showEditSheet = true },
                            onAvatarChange: { item in selectedAvatarItem = item }
                        )
                        .padding(.top, 10)
                        
                        // MARK: - 2. 每日律言 (完全体引用)
                        DailyWisdomView()
                            .cornerRadius(16)
                            .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 5)
                        
                        // MARK: - 3. 全域概览 (新版 Bento 设计，无跳转)
                        OverviewGridSection(
                            activeCount: activeCases.count,
                            archivedCount: archivedCases.count,
                            upcomingScheduleCount: upcomingScheduleCount,
                            invoicePoolAmount: invoicePoolAmount,
                            totalRevenue: totalYearlyRevenue
                        )
                        
                        // MARK: - 4. 设置与功能
                        SettingsSection(isVIP: $isVIPUser)
                        
                        // Footer
                        VStack(spacing: 6) {
                            Text("LawValue v1.3.0").font(.caption2).bold()
                            Text("Designed for Independent Lawyers").font(.system(size: 8)).tracking(1)
                        }
                        .foregroundStyle(.secondary.opacity(0.6))
                        .padding(.top, 10)
                        .padding(.bottom, 40)
                    }
                    .padding(.horizontal)
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            // 头像处理逻辑
            .photosPicker(isPresented: Binding(get: { false }, set: { _ in }), selection: $selectedAvatarItem, matching: .images)
            .onChange(of: selectedAvatarItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        await MainActor.run {
                            self.avatarImage = image
                            saveAvatar(data: data)
                        }
                    }
                }
            }
            .onAppear { loadAvatar() }
            .sheet(isPresented: $showEditSheet) {
                EditProfileSheet(name: $userName, title: $userTitle, location: $userLocation)
                    .presentationDetents([.medium])
            }
        }
    }
    
    // MARK: - Logic
    func saveAvatar(data: Data) { UserDefaults.standard.set(data, forKey: "user_avatar_data") }
    func loadAvatar() { if let data = UserDefaults.standard.data(forKey: "user_avatar_data"), let image = UIImage(data: data) { self.avatarImage = image } }
    
    var upcomingScheduleCount: Int {
        let now = Date()
        let nextWeek = Calendar.current.date(byAdding: .day, value: 30, to: now)!
        return allHearings.filter { $0.date > now && $0.date < nextWeek && $0.result == nil }.count
    }
    var invoicePoolAmount: Double { allInvoices.filter { $0.status == .unused }.reduce(0) { $0 + $1.amount } }
    var totalYearlyRevenue: Double {
        let currentYear = Calendar.current.component(.year, from: Date())
        return allFlowItems.filter { $0.type == .income && Calendar.current.component(.year, from: $0.date) == currentYear }.reduce(0) { $0 + $1.value }
    }
}

// MARK: - 🧩 组件 1: 带头像上传的名片卡片
struct ProfileCardWithAvatar: View {
    let name: String; let title: String; let location: String; let isVIP: Bool; let avatarImage: UIImage?
    var onEdit: () -> Void; var onAvatarChange: (PhotosPickerItem?) -> Void
    @State private var pickerItem: PhotosPickerItem?
    
    var body: some View {
        HStack(spacing: 20) {
            PhotosPicker(selection: $pickerItem, matching: .images) {
                ZStack {
                    if let img = avatarImage {
                        Image(uiImage: img).resizable().aspectRatio(contentMode: .fill).frame(width: 72, height: 72).clipShape(Circle())
                    } else {
                        Circle().fill(LinearGradient(colors: [Color(red: 0.2, green: 0.2, blue: 0.25), Color.gray], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 72, height: 72)
                            .overlay(Text(name.prefix(1)).font(.largeTitle).bold().foregroundStyle(.white))
                    }
                    Image(systemName: "camera.circle.fill").font(.system(size: 20)).foregroundStyle(.white).background(Color.blue).clipShape(Circle()).overlay(Circle().stroke(Color.white, lineWidth: 2)).offset(x: 24, y: 24)
                }
            }
            .onChange(of: pickerItem) { _, newItem in onAvatarChange(newItem) }
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(name).font(.title2).bold().foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                    if isVIP { Text("PRO").font(.system(size: 10, weight: .black)).foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 2).background(Color.orange).cornerRadius(4) }
                }
                Text("\(title)  |  \(location)").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onEdit) {
                Image(systemName: "slider.horizontal.3").font(.title3).foregroundStyle(Color.gray.opacity(0.6))
            }
        }
        .padding(24)
        .background(Color.white).cornerRadius(20).shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
    }
}

// MARK: - 🧩 组件 2: 新版 Bento Grid 概览 (Design Upgrade)
struct OverviewGridSection: View {
    let activeCount: Int
    let archivedCount: Int
    let upcomingScheduleCount: Int
    let invoicePoolAmount: Double
    let totalRevenue: Double
    
    let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    
    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("数据概览").font(.headline).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                Spacer()
                Text("实时更新").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            
            // 2x2 网格 - 纯展示，无跳转
            LazyVGrid(columns: columns, spacing: 14) {
                
                // 1. 进行中案件
                NewBentoCard(
                    title: "进行中",
                    value: "\(activeCount)",
                    icon: "briefcase.fill",
                    accentColor: .blue
                )
                
                // 2. 近期日程
                NewBentoCard(
                    title: "近期急办",
                    value: "\(upcomingScheduleCount)",
                    icon: "calendar.badge.exclamationmark",
                    accentColor: .orange
                )
                
                // 3. 票据池
                NewBentoCard(
                    title: "票据池",
                    value: "¥\(Int(invoicePoolAmount).formatted())",
                    icon: "doc.text.viewfinder",
                    accentColor: .purple,
                    valueSize: 20 // 金额较长，字体稍微调小
                )
                
                // 4. 已归档
                NewBentoCard(
                    title: "已办结",
                    value: "\(archivedCount)",
                    icon: "archivebox.fill",
                    accentColor: .gray
                )
            }
            
            // 5. 营收长卡片
            HStack(spacing: 20) {
                ZStack {
                    Circle().fill(Color(red: 0.1, green: 0.3, blue: 0.2).opacity(0.1))
                        .frame(width: 48, height: 48)
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 20))
                        .foregroundStyle(Color(red: 0.1, green: 0.3, blue: 0.2))
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("年度累计实收")
                        .font(.caption).bold()
                        .foregroundStyle(.secondary)
                    
                    Text("¥\(Int(totalRevenue).formatted())")
                        .font(.system(size: 26, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                }
                
                Spacer()
            }
            .padding(20)
            .background(Color.white)
            .cornerRadius(20)
            .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
        }
    }
}

// ✨ 重构后的 Bento 小卡片：极简、留白平衡
struct NewBentoCard: View {
    let title: String
    let value: String
    let icon: String
    let accentColor: Color
    var valueSize: CGFloat = 32
    
    var body: some View {
        VStack(alignment: .leading) {
            // 顶部：图标 + 标题
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                
                Spacer()
                
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(accentColor)
                    .padding(6)
                    .background(accentColor.opacity(0.1))
                    .clipShape(Circle())
            }
            
            Spacer()
            
            // 底部：大数字
            Text(value)
                .font(.system(size: valueSize, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                .contentTransition(.numericText())
        }
        .padding(16)
        .frame(height: 110) // 固定高度，保证整齐
        .background(Color.white)
        .cornerRadius(18)
        // 极淡的色块背景装饰 (可选，增加层次感)
        .background(
            GeometryReader { geo in
                Circle()
                    .fill(accentColor.opacity(0.03))
                    .frame(width: 100, height: 100)
                    .offset(x: geo.size.width - 40, y: geo.size.height - 40)
            }
        )
        .clipped()
        .shadow(color: .black.opacity(0.03), radius: 6, x: 0, y: 3)
    }
}

// MARK: - 🧩 组件 4: 设置菜单 (保持经典列表样式)
struct SettingsSection: View {
    @Binding var isVIP: Bool
    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(icon: "crown.fill", color: .orange, title: "会员状态", value: isVIP ? "PRO 专业版" : "免费版") { withAnimation { isVIP.toggle() } }
            Divider().padding(.leading, 56)
            SettingsRow(icon: "icloud.fill", color: .blue, title: "iCloud 同步", value: "已开启", showArrow: false)
            Divider().padding(.leading, 56)
            SettingsRow(icon: "hand.raised.fill", color: .green, title: "隐私与安全", value: "")
            Divider().padding(.leading, 56)
            SettingsRow(icon: "gearshape.fill", color: .gray, title: "通用设置", value: "")
        }.background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.03), radius: 8, x: 0, y: 4)
    }
}

struct SettingsRow: View {
    let icon: String; let color: Color; let title: String; let value: String; var showArrow: Bool = true; var action: (() -> Void)? = nil
    var body: some View {
        Button { action?() } label: {
            HStack(spacing: 16) {
                Image(systemName: icon).font(.system(size: 16)).foregroundStyle(.white).frame(width: 32, height: 32).background(color).cornerRadius(8)
                Text(title).font(.body).foregroundStyle(.primary); Spacer()
                Text(value).font(.subheadline).foregroundStyle(.secondary)
                if showArrow { Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.gray.opacity(0.5)) }
            }.padding(16)
        }.buttonStyle(.plain)
    }
}

struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.98 : 1).animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct EditProfileSheet: View {
    @Binding var name: String; @Binding var title: String; @Binding var location: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") { TextField("您的称呼", text: $name); TextField("职业身份", text: $title) }
                Section("详细资料") { HStack { Image(systemName: "mappin.and.ellipse").foregroundStyle(.gray); TextField("所在地", text: $location) } }
            }
            .navigationTitle("编辑资料").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}
