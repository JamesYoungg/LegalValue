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
    
    // 控制周刊卡片
    @AppStorage("showWeeklyNews") private var showWeeklyNews = true
    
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
                    VStack(spacing: 16) {
                        
                        // MARK: - 1. 每日律言
                        if searchText.isEmpty {
                            DailyWisdomView()
                                .padding(.horizontal)
                                .padding(.top, 10)
                        }
                        
                        // MARK: - 2. 核心内容区域
                        if filteredCases.isEmpty {
                            // --- 空状态引导 ---
                            if searchText.isEmpty {
                                VStack(spacing: 24) {
                                    ContentUnavailableView(
                                        "暂无进行中工作",
                                        systemImage: "briefcase",
                                        description: Text("点击右上角 + 开始你的第一个案件")
                                    )
                                    .frame(height: 200)
                                    
                                    if !isVIPUser {
                                        limitProgressBar.opacity(0.8)
                                    }
                                }
                                .padding(.top, 20)
                            } else {
                                ContentUnavailableView.search(text: searchText)
                            }
                        } else {
                            // --- 有数据状态 ---
                            if searchText.isEmpty {
                                MiniStatView(cases: activeCases, title: "进行中概览")
                                    .padding(.horizontal)
                                
                                if !isVIPUser {
                                    limitProgressBar
                                }
                            }
                            
                            // MARK: - 3. 聚合列表卡片
                            VStack(spacing: 0) {
                                // 3.1 列表头
                                listHeader
                                    .padding(.top, 20)
                                    .padding(.bottom, 12) // 增加底部间距，替代丑陋的 Divider
                                    .padding(.horizontal, 20)
                                
                                // ❌ 删除了 Divider()，用自然间距代替
                                
                                // 3.2 案件列表
                                caseList
                                    .padding(.horizontal, 16)
                                    .padding(.bottom, 20)
                            }
                            .background(Color.white)
                            .cornerRadius(16)
                            .shadow(color: .black.opacity(0.03), radius: 8, x: 0, y: 4)
                            .padding(.horizontal) // 整体卡片的外边距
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
                // 左侧：重置
                ToolbarItem(placement: .topBarLeading) {
                    Button { injectRealisticData() } label: {
                        ProjectToolButton(icon: "sparkles", text: "重置")
                    }
                    .foregroundStyle(.purple)
                }
                
                // 右侧：提成 & 新增
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { showCommissionSheet = true } label: {
                        ProjectToolButton(icon: "building.columns.fill", text: "提成")
                    }
                    .foregroundStyle(carbonBlack)
                    
                    Button { showAddSheet = true } label: {
                        ProjectToolButton(icon: "plus.circle.fill", text: "新增")
                    }
                    .foregroundStyle(carbonBlack)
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
    
    var listHeader: some View {
        HStack(alignment: .center) { // 改为 Center 对齐
            Text("案件明细")
                .font(.headline)
                .foregroundStyle(.primary)
            
            Spacer()
            
            // MARK: - 更加显眼的胶囊按钮
            HStack(spacing: 12) {
                Menu {
                    Picker("排序", selection: $sortOption) {
                        Label("按创建时间", systemImage: "calendar").tag(SortOption.dateDesc)
                        Label("按标的金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc)
                    }
                } label: {
                    HeaderCapsuleButton(icon: "arrow.up.arrow.down", text: "排序")
                }
                
                Button {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    navigationPath.append(NavigationTarget.archived)
                } label: {
                    HeaderCapsuleButton(icon: "checkmark.circle", text: "办结")
                }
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
                        // 给小卡片加一点点边框，增加层次感
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.black.opacity(0.03), lineWidth: 1)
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
    
    // MARK: - 真实数据注入
    private func injectRealisticData() {
        print("⚡️ 开始重置数据...")
        do {
            try? modelContext.delete(model: FlowItem.self)
            try? modelContext.delete(model: Hearing.self)
            try? modelContext.delete(model: InvoiceItem.self)
            try? modelContext.delete(model: CaseAttachment.self)
            try? modelContext.delete(model: AttachmentFolder.self)
            try modelContext.delete(model: LegalCase.self)
            try modelContext.save()
        } catch { return }

        let calendar = Calendar.current; let now = Date()
        func addFlow(to legalCase: LegalCase, offset: Int, name: String, type: ItemType, value: Double, note: String = "") {
            guard let d = calendar.date(byAdding: .day, value: offset, to: now) else { return }
            let item = FlowItem(date: d, name: name, type: type, value: value, note: note); item.legalCase = legalCase; modelContext.insert(item)
        }
        func addHearing(to legalCase: LegalCase, offset: Int, hour: Int, loc: String, type: EventType, summary: String, result: HearingResult? = nil) {
            guard let dDay = calendar.date(byAdding: .day, value: offset, to: now), let dFinal = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dDay) else { return }
            let h = Hearing(date: dFinal, location: loc, type: type, summary: summary, result: result, isPinned: offset > 0 && offset < 7); h.legalCase = legalCase; modelContext.insert(h)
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

// MARK: - 组件
struct ProjectCardView: View {
    let legalCase: LegalCase
    var isCard: Bool = true
    
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    var upcomingEvents: [Hearing] {
        let now = Date(); let oneWeekLater = Calendar.current.date(byAdding: .day, value: 7, to: now)!
        return legalCase.hearings.filter { $0.date >= now && $0.date <= oneWeekLater }.sorted { $0.date < $1.date }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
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
            if !upcomingEvents.isEmpty {
                VStack(spacing: 6) {
                    ForEach(upcomingEvents.prefix(2)) { event in
                        HStack {
                            Circle().fill(.red).frame(width: 4, height: 4)
                            Text(event.date.formatted(.dateTime.month().day().hour().minute())).font(.system(size: 10, weight: .bold, design: .monospaced))
                            Text(event.location).font(.system(size: 10)).lineLimit(1)
                            Spacer()
                            Text("开庭").font(.system(size: 9, weight: .black)).padding(.horizontal, 4).background(.red.opacity(0.1)).foregroundStyle(.red).cornerRadius(2)
                        }
                        .padding(8).background(Color.red.opacity(0.03)).cornerRadius(6)
                    }
                }.padding(.vertical, 4)
            }
            if !legalCase.items.isEmpty {
                // ✨ 优化：使用虚线分割，更符合卡片设计
                DashedLine()
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [4]))
                    .frame(height: 1)
                    .foregroundStyle(.gray.opacity(0.3))
                    .padding(.vertical, 4)
                
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(legalCase.items.sorted { $0.date > $1.date }.prefix(2).enumerated()), id: \.element.id) { idx, item in
                        HStack {
                            Image(systemName: item.type == .time ? "clock" : (item.type == .income ? "yensign.circle" : "creditcard")).font(.system(size: 9))
                            Text(item.name).font(.system(size: 10)).lineLimit(1)
                            Spacer()
                            Text(getValueStr(item)).font(.system(size: 10, design: .monospaced)).bold()
                        }.foregroundStyle(.secondary).opacity(idx == 0 ? 1 : 0.5)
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

// ✅ 新增：显眼的胶囊按钮，用于列表头
private struct HeaderCapsuleButton: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.system(size: 12, weight: .bold))
        .foregroundStyle(.primary.opacity(0.8))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.gray.opacity(0.1)) // 浅灰背景，显眼但柔和
        .clipShape(Capsule())
    }
}

// 顶部工具栏按钮保持原样
private struct ProjectToolButton: View {
    let icon: String; let text: String
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).frame(height: 18)
            Text(text).font(.system(size: 9)).padding(.top, 1).fixedSize()
        }.frame(width: 36, height: 32).contentShape(Rectangle())
    }
}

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

// ✅ 新增：虚线组件
struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        return path
    }
}
