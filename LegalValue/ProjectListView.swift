import SwiftUI
import SwiftData

// MARK: - 基础枚举与配置
enum SortOption {
    case dateDesc, moneyDesc
}

enum NavigationTarget: Hashable {
    case archived
}

struct ProjectListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<LegalCase> { !$0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var activeCases: [LegalCase]
    
    // [检查限制逻辑]
    @AppStorage("isVIPUser") private var isVIPUser = false
    @Query private var totalCases: [LegalCase]
    
    // 存储律所抽成比例 (0.0 ~ 1.0)
    @AppStorage("commissionRate") private var commissionRate: Double = 0.0
    
    @State private var navigationPath = NavigationPath()
    @State private var showAddSheet = false
    @State private var showCommissionSheet = false
    @State private var searchText = ""
    @State private var sortOption: SortOption = .dateDesc
    @State private var showDeleteAlert = false
    @State private var caseToDelete: LegalCase?
    
    // 统一配色
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                Color(red: 0.95, green: 0.95, blue: 0.97).ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        
                        // MARK: - 1. 核心概览 (财务指标)
                        if searchText.isEmpty {
                            ProjectOverviewCard(cases: activeCases, title: "工作台概览")
                                .padding(.horizontal)
                                .padding(.top, 10)
                            
                            // MARK: - 2. 头部功能区 (新增/提成/归档) - 气泡卡片样式
                            VStack(spacing: 12) {
                                // 第一行：新增案件 (高频操作，通栏大卡片)
                                Button { showAddSheet = true } label: {
                                    ActionBubbleCard(
                                        icon: "plus.circle.fill",
                                        iconColor: .blue,
                                        title: "新增案件",
                                        subtitle: "创建新的委托与案号",
                                        isFullWidth: true
                                    )
                                }
                                
                                // 第二行：提成设置 + 历史归档 (双列布局)
                                HStack(spacing: 12) {
                                    Button { showCommissionSheet = true } label: {
                                        ActionBubbleCard(
                                            icon: "building.columns.fill",
                                            iconColor: carbonBlack,
                                            title: "提成配置",
                                            subtitle: "律所管理费",
                                            isFullWidth: false
                                        )
                                    }
                                    
                                    Button {
                                        // 触发收起键盘
                                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                        navigationPath.append(NavigationTarget.archived)
                                    } label: {
                                        ActionBubbleCard(
                                            icon: "archivebox.fill",
                                            iconColor: .orange,
                                            title: "历史归档",
                                            subtitle: "查看已办结",
                                            isFullWidth: false
                                        )
                                    }
                                }
                            }
                            .padding(.horizontal)
                            
                            if !isVIPUser {
                                limitProgressBar
                            }
                        }
                        
                        // MARK: - 3. 核心内容区域 (列表)
                        if filteredCases.isEmpty {
                            if searchText.isEmpty {
                                // 初始空状态：不显示额外的 EmptyView，因为上面已经有很大的功能按钮了
                                Text("暂无进行中案件，请点击上方“新增案件”")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 20)
                            } else {
                                ContentUnavailableView.search(text: searchText)
                            }
                        } else {
                            // MARK: - 聚合列表卡片
                            VStack(spacing: 0) {
                                // 3.1 列表头 (仅保留排序)
                                listHeader
                                    .padding(.top, 20)
                                    .padding(.bottom, 12)
                                    .padding(.horizontal, 20)
                                
                                // 3.2 案件列表
                                caseList
                                    .padding(.horizontal, 16)
                                    .padding(.bottom, 20)
                            }
                            .background(Color.white)
                            .cornerRadius(16)
                            .shadow(color: .black.opacity(0.03), radius: 8, x: 0, y: 4)
                            .padding(.horizontal)
                        }
                    }
                    .padding(.bottom, 80)
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索项目名称...")
            .navigationDestination(for: LegalCase.self) { c in ReceiptView(legalCase: c) }
            .navigationDestination(for: NavigationTarget.self) { target in
                if target == .archived { ArchivedListView() }
            }
            .toolbar {
                // 左侧：重置 (仅保留这个在顶部，其他的都下沉了)
                ToolbarItem(placement: .topBarLeading) {
                    Button { injectRealisticData() } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                            Text("重置演示")
                        }
                        .font(.caption)
                        .foregroundStyle(.purple)
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) { AddWorkSheet() }
            .sheet(isPresented: $showCommissionSheet) {
                CommissionSettingSheet(rate: $commissionRate)
                    .presentationDetents([.height(300)])
            }
            .alert("彻底删除案件？", isPresented: $showDeleteAlert) {
                Button("删除", role: .destructive) { if let c = caseToDelete { modelContext.delete(c) } }
                Button("取消", role: .cancel) {}
            } message: { Text("警告：此操作将永久抹除案件及所有关联流水。") }
                .environment(\.locale, .init(identifier: "zh-Hans"))
        }
    }
    
    // MARK: - 组件：功能气泡卡片 (ActionBubbleCard)
    struct ActionBubbleCard: View {
        let icon: String
        let iconColor: Color
        let title: String
        let subtitle: String
        let isFullWidth: Bool
        
        var body: some View {
            HStack(spacing: 14) {
                // 图标底托
                ZStack {
                    Circle()
                        .fill(iconColor.opacity(0.1))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: icon)
                        .font(.system(size: 20))
                        .foregroundStyle(iconColor)
                }
                
                // 文字信息
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)) // 黑字
                    
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                
                Spacer()
                
                // 箭头指示
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.gray.opacity(0.3))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
            .cornerRadius(16)
            // 独立的投影效果
            .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 3)
        }
    }
    
    // MARK: - 拆分的视图组件
    var limitProgressBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("免费体验额度", systemImage: "info.circle").font(.caption2).bold().foregroundStyle(.secondary)
                Spacer()
                Text("\(totalCases.count) / 5").font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
            }
            ProgressView(value: Double(totalCases.count), total: 5)
                .tint(totalCases.count >= 4 ? .orange : .blue)
                .scaleEffect(x: 1, y: 0.8)
            Text("升级 Pro 专业版可解锁无限案件录入").font(.system(size: 9)).foregroundStyle(.gray.opacity(0.8))
        }
        .padding(12).background(Color.white).cornerRadius(12).padding(.horizontal)
    }
    
    // MARK: - 优化后的列表头 (对齐 InvoiceManagerView)
    var listHeader: some View {
        HStack(alignment: .center) {
            Text("项目明细列表")
                .font(.headline)
                .foregroundStyle(carbonBlack) // 标题黑字
            
            Spacer()
            
            // ✅ 修改点：使用与票据管理一致的图标风格排序按钮
            Menu {
                Picker("排序", selection: $sortOption) {
                    Label("按创建时间", systemImage: "calendar").tag(SortOption.dateDesc)
                    Label("按标的金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc)
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down.circle")
                    .font(.title3)
                    .foregroundStyle(carbonBlack)
            }
        }
    }
    
    var caseList: some View {
        LazyVStack(spacing: 12) {
            ForEach(filteredCases) { c in
                NavigationLink(value: c) {
                    ProjectCardView(legalCase: c, isCard: false)
                        .background(Color(red: 0.97, green: 0.97, blue: 0.98))
                        .cornerRadius(12)
                        // 细微边框增强层次
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.black.opacity(0.02), lineWidth: 1)
                        )
                }
                .contextMenu {
                    Button { navigationPath.append(c) } label: { Label("详情", systemImage: "doc.text") }
                    Button(role: .destructive) {
                        caseToDelete = c; showDeleteAlert = true
                    } label: { Label("删除案件", systemImage: "trash") }
                }
            }
        }
        .buttonStyle(.plain)
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        return list.sorted { sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap }
    }
    
    // MARK: - 真实数据注入 (修复了 Batch Delete)
    private func injectRealisticData() {
        print("⚡️ 开始重置数据...")
        do {
            try? modelContext.delete(model: InvoiceItem.self)
            
            let allCases = try modelContext.fetch(FetchDescriptor<LegalCase>())
            for c in allCases {
                modelContext.delete(c)
            }
            
            try? modelContext.delete(model: FlowItem.self)
            try? modelContext.delete(model: Hearing.self)
            try? modelContext.delete(model: CaseAttachment.self)
            try? modelContext.delete(model: AttachmentFolder.self)
            
            try modelContext.save()
        } catch {
            print("❌ 重置失败: \(error)")
            return
        }

        let calendar = Calendar.current; let now = Date()
        
        func addFlow(to legalCase: LegalCase, offset: Int, name: String, type: ItemType, value: Double, note: String = "") {
            guard let d = calendar.date(byAdding: .day, value: offset, to: now) else { return }
            let item = FlowItem(date: d, name: name, type: type, value: value, note: note); item.legalCase = legalCase; modelContext.insert(item)
        }
        
        func addHearing(to legalCase: LegalCase, offset: Int, hour: Int, loc: String, type: EventType, summary: String, result: HearingResult? = nil) {
            guard let dDay = calendar.date(byAdding: .day, value: offset, to: now), let dFinal = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dDay) else { return }
            
            let eventName = "\(legalCase.name) \(type.rawValue)"
            
            let h = Hearing(name: eventName, date: dFinal, location: loc, stage: .other, type: type, summary: summary, result: result, isPinned: offset > 0 && offset < 7)
            h.legalCase = legalCase
            modelContext.insert(h)
        }

        let case1 = LegalCase(name: "张某诉某科技公司违法辞退仲裁", createDate: calendar.date(byAdding: .month, value: -2, to: now)!, caseType: "仲裁", revenueCap: 8000, costLimit: 1000); case1.caseNumber = "宁建劳人仲案(2026) 102号"; modelContext.insert(case1)
        addFlow(to: case1, offset: -55, name: "律师费(全额)", type: .income, value: 8000); addFlow(to: case1, offset: -55, name: "地铁通勤", type: .cost, value: 4); addHearing(to: case1, offset: 2, hour: 9, loc: "建邺区劳动仲裁委", type: .hearing, summary: "正式开庭")

        let case2 = LegalCase(name: "刘某交通事故纠纷", createDate: calendar.date(byAdding: .month, value: -3, to: now)!, caseType: "民事", revenueCap: 15000, costLimit: 2000); case2.caseNumber = "(2025) 苏0506 民初 211号"; modelContext.insert(case2)
        addFlow(to: case2, offset: -80, name: "前期启动费", type: .income, value: 3000); addFlow(to: case2, offset: -70, name: "高铁二等座", type: .cost, value: 110); addHearing(to: case2, offset: 7, hour: 14, loc: "吴中区法院", type: .hearing, summary: "第一次开庭")

        let case3 = LegalCase(name: "王某危险驾驶罪辩护", createDate: calendar.date(byAdding: .day, value: -20, to: now)!, caseType: "刑事", revenueCap: 12000, costLimit: 800); modelContext.insert(case3)
        addFlow(to: case3, offset: -18, name: "律师费", type: .income, value: 12000); addFlow(to: case3, offset: -15, name: "首次会见", type: .time, value: 4.0); addHearing(to: case3, offset: 3, hour: 9, loc: "玄武区法院", type: .hearing, summary: "开庭")

        let case4 = LegalCase(name: "陈某离婚纠纷", createDate: calendar.date(byAdding: .month, value: -6, to: now)!, caseType: "民事", revenueCap: 25000, costLimit: 3000, isArchived: true); modelContext.insert(case4)
        addFlow(to: case4, offset: -180, name: "律师费", type: .income, value: 15000)
        
        let case5 = LegalCase(name: "某文化传媒常法", createDate: calendar.date(byAdding: .year, value: -1, to: now)!, caseType: "顾问", revenueCap: 20000, costLimit: 500, isArchived: true); modelContext.insert(case5)
        addFlow(to: case5, offset: -360, name: "顾问费", type: .income, value: 10000)

        try? modelContext.save()
    }
}

// MARK: - 基础组件 (包含 ProjectCardView)
struct ProjectCardView: View {
    let legalCase: LegalCase
    var isCard: Bool = true
    
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    // ✅ 修改 1: 筛选逻辑变更
    // - 不做条数限制 (No Limit)
    // - 包含今天 (Include Today)
    var upcomingEvents: [Hearing] {
        let now = Date()
        let calendar = Calendar.current
        
        // 筛选逻辑：日期晚于现在，或者就是今天（哪怕是今天早些时候）
        return legalCase.hearings
            .filter { $0.date >= now || calendar.isDateInToday($0.date) }
            .sorted { $0.date < $1.date }
    }
    
    // 辅助函数：根据案件类型获取图标名称
    func getCaseTypeIcon(_ type: String) -> String {
        if type.contains("民事") { return "person.2.fill" }
        if type.contains("刑事") { return "hammer.fill" }
        if type.contains("顾问") { return "building.columns.fill" }
        if type.contains("仲裁") { return "checkmark.seal.fill" }
        return "briefcase.fill"
    }
    
    // 辅助函数：计算剩余时间
    func getTimeRemaining(_ date: Date) -> String {
        let calendar = Calendar.current
        let now = Date()
        
        if calendar.isDateInToday(date) {
            let hours = calendar.dateComponents([.hour], from: now, to: date).hour ?? 0
            if hours > 0 { return "剩 \(hours) 小时" }
            return "即将/进行中"
        } else {
            // 计算自然天数差
            let startOfNow = calendar.startOfDay(for: now)
            let startOfDate = calendar.startOfDay(for: date)
            let days = calendar.dateComponents([.day], from: startOfNow, to: startOfDate).day ?? 0
            return "剩 \(days) 天"
        }
    }
    
    // 辅助函数：根据索引计算红色浓度 (时间越近越红)
    func getOpacity(for index: Int) -> Double {
        // 基础浓度 0.12，每往后一个日程减少 0.02，最低 0.04
        return max(0.04, 0.12 - (Double(index) * 0.02))
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 1. 案件标题区
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(legalCase.name).font(.headline).fontWeight(.bold).lineLimit(1).foregroundStyle(.primary)
                    if !legalCase.caseNumber.isEmpty { Text(legalCase.caseNumber).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1) }
                    HStack(spacing: 8) {
                        TagView(text: legalCase.caseType, color: tagColor(for: legalCase.caseType))
                        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: legalCase.createDate), to: Calendar.current.startOfDay(for: Date())).day ?? 0
                        Text("已历时 \(days) 天").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("¥\(Int(legalCase.revenueCap).formatted())").font(.subheadline).bold().monospaced()
                    Text(legalCase.totalIncome > 0 ? "已收¥\(Int(legalCase.totalIncome))" : "等待回款").font(.system(size: 9)).bold().foregroundStyle(legalCase.totalIncome > 0 ? .red : .gray)
                }
            }
            
            // ✅ 修改 2: 简短日程信息样式调整
            if !upcomingEvents.isEmpty {
                VStack(spacing: 6) {
                    // 遍历所有日程 (无 prefix 限制)
                    ForEach(Array(upcomingEvents.enumerated()), id: \.element.id) { index, event in
                        HStack(spacing: 8) {
                            // 案件类型图标
                            Image(systemName: getCaseTypeIcon(legalCase.caseType))
                                .font(.system(size: 10))
                                .foregroundStyle(.red)
                                .opacity(0.8)
                            
                            // 日程名称
                            Text(event.name.isEmpty ? event.type.rawValue : event.name)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                                .lineLimit(1)
                            
                            Spacer()
                            
                            // 剩余时间
                            Text(getTimeRemaining(event.date))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.red)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(getOpacity(for: index))) // 渐变红色背景
                        .cornerRadius(6)
                    }
                }
                .padding(.vertical, 4)
            }
            
            // ✅ 修改 3: 动态展示最近 3 项具体工作
            if !legalCase.items.isEmpty {
                Divider().opacity(0.5)
                VStack(alignment: .leading, spacing: 4) {
                    // 修改 prefix(2) -> prefix(3)
                    ForEach(Array(legalCase.items.sorted { $0.date > $1.date }.prefix(3).enumerated()), id: \.element.id) { idx, item in
                        HStack {
                            Image(systemName: item.type == .time ? "clock" : (item.type == .income ? "yensign.circle" : "creditcard")).font(.system(size: 9))
                            Text(item.name).font(.system(size: 10)).lineLimit(1)
                            Spacer()
                            Text(getValueStr(item)).font(.system(size: 10, design: .monospaced)).bold()
                        }.foregroundStyle(.secondary).opacity(idx == 0 ? 1 : 0.6)
                    }
                }
            }
        }
        .padding(isCard ? 16 : 12)
        .background(isCard ? Color.white : Color.clear)
        .cornerRadius(isCard ? 16 : 0)
        .shadow(color: isCard ? .black.opacity(0.05) : .clear, radius: 8, x: 0, y: 4)
        .padding(.horizontal, isCard ? 0 : 4)
    }
    func getValueStr(_ item: FlowItem) -> String {
        switch item.type { case .time: return "\(item.value)h"; case .cost: return "-¥\(Int(item.value))"; case .income: return "+¥\(Int(item.value))" }
    }
    func tagColor(for type: String) -> Color {
        if type.contains("民事") { return .blue }; if type.contains("刑事") { return .orange }; if type.contains("顾问") { return .purple }; return .gray
    }
}

// MARK: - 私有辅助组件

struct TagView: View {
    let text: String; let color: Color
    var body: some View { Text(text).font(.system(size: 9, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 2).background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(4) }
}

struct CommissionSettingSheet: View {
    @Binding var rate: Double; @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 30) {
                VStack(spacing: 10) { Text("自动预提比例").font(.headline); Text("新建案件时，将按此比例自动生成一笔“律所管理费”支出记录。").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal) }.padding(.top, 20)
                VStack(spacing: 10) { Text("\(Int(rate * 100))%").font(.system(size: 48, weight: .bold, design: .rounded)).foregroundStyle(.blue); Slider(value: $rate, in: 0...0.5, step: 0.01) { Text("比例") } minimumValueLabel: { Text("0%") } maximumValueLabel: { Text("50%") }.tint(.blue).padding(.horizontal, 40) }
                Spacer()
            }.navigationTitle("财务配置").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}

// ✅ 私有概览组件 (精简版)
private struct ProjectOverviewCard: View {
    let cases: [LegalCase]
    let title: String
    
    var totalCap: Double { cases.reduce(0) { $0 + $1.revenueCap } }
    var totalIncome: Double { cases.reduce(0) { $0 + $1.totalIncome } }
    var totalPending: Double { totalCap - totalIncome }
    var count: Int { cases.count }
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text(title).font(.headline).bold().foregroundStyle(.black)
                Spacer()
            }
            
            VStack(spacing: 12) {
                ProjectStatCard(
                    title: "当前预计创收总额",
                    value: "¥\(Int(totalCap).formatted())",
                    icon: "chart.bar.fill",
                    color: .black,
                    isFullWidth: true,
                    trailingText: "进行中案件: \(count)"
                )
                
                HStack(spacing: 12) {
                    ProjectStatCard(
                        title: "已收律师费",
                        value: "¥\(Int(totalIncome).formatted())",
                        icon: "checkmark.circle.fill",
                        color: .red,
                        isFullWidth: false
                    )
                    
                    ProjectStatCard(
                        title: "待收尾款",
                        value: "¥\(Int(totalPending).formatted())",
                        icon: "clock.arrow.circlepath",
                        color: Color(hex: "1B4D3E"), // 深绿
                        isFullWidth: false
                    )
                }
            }
        }
        .padding(20)
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 5)
    }
}

// ✅ 私有统计卡片
private struct ProjectStatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    var isFullWidth: Bool
    var trailingText: String? = nil
    
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .font(.caption2)
                        .padding(5)
                        .background(isFullWidth ? .white.opacity(0.2) : color.opacity(0.1))
                        .clipShape(Circle())
                        .foregroundStyle(isFullWidth ? .white : color)
                    
                    Text(title)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(isFullWidth ? .white.opacity(0.9) : .secondary)
                }
                
                Text(value)
                    .font(isFullWidth ? .title3 : .headline)
                    .fontWeight(.bold)
                    .foregroundStyle(isFullWidth ? .white : color)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
            
            Spacer()
            
            if let text = trailingText {
                Text(text)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(isFullWidth ? .white.opacity(0.8) : .secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isFullWidth ? color : color.opacity(0.03))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isFullWidth ? Color.clear : Color.gray.opacity(0.1), lineWidth: 1)
        )
    }
}
