import SwiftUI
import SwiftData

// MARK: - 基础枚举
enum SortOption {
    case dateDesc, moneyDesc
}

enum NavigationTarget: Hashable {
    case archived
}

struct ProjectListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<LegalCase> { !$0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var activeCases: [LegalCase]
    
    @State private var navigationPath = NavigationPath()
    @State private var showAddSheet = false
    @State private var searchText = ""
    @State private var sortOption: SortOption = .dateDesc
    @State private var showDeleteAlert = false
    @State private var caseToDelete: LegalCase?
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                Color(red: 0.95, green: 0.95, blue: 0.97).ignoresSafeArea()
                
                if filteredCases.isEmpty {
                    if searchText.isEmpty {
                        ContentUnavailableView("暂无进行中工作", systemImage: "briefcase", description: Text("点击右上角 + 新建工作"))
                    } else {
                        ContentUnavailableView.search(text: searchText)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            if searchText.isEmpty {
                                MiniStatView(cases: activeCases, title: "进行中概览").padding(.top, 10).padding(.horizontal)
                            }
                            
                            HStack {
                                Text("项目明细列表").font(.headline).foregroundStyle(.secondary)
                                Spacer()
                                Menu {
                                    Picker("排序", selection: $sortOption) {
                                        Label("按创建时间", systemImage: "calendar").tag(SortOption.dateDesc)
                                        Label("按标的金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc)
                                    }
                                } label: { Image(systemName: "arrow.up.arrow.down.circle").foregroundStyle(.black) }
                                Button {
                                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                    navigationPath.append(NavigationTarget.archived)
                                } label: { Image(systemName: "archivebox").foregroundStyle(.black) }
                            }.padding(.horizontal)
                            
                            LazyVStack(spacing: 12) {
                                ForEach(filteredCases) { c in
                                    NavigationLink(value: c) {
                                        ProjectCardView(legalCase: c)
                                    }
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            caseToDelete = c; showDeleteAlert = true
                                        } label: { Label("删除该案件", systemImage: "trash") }
                                    }
                                }
                            }
                            .padding(.horizontal).padding(.bottom, 80)
                        }
                    }
                }
            }
            .navigationTitle("工作台")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索项目名称...")
            .navigationDestination(for: LegalCase.self) { c in ReceiptView(legalCase: c) }
            .navigationDestination(for: NavigationTarget.self) { target in
                if target == .archived { ArchivedListView() }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { injectRealisticData() } label: { Image(systemName: "ladybug.fill").foregroundStyle(.purple) }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(.black) }
                }
            }
            .sheet(isPresented: $showAddSheet) { AddWorkSheet() }
            .alert("彻底删除案件？", isPresented: $showDeleteAlert) {
                Button("删除", role: .destructive) { if let c = caseToDelete { modelContext.delete(c) } }
                Button("取消", role: .cancel) {}
            } message: { Text("警告：此操作将永久抹除案件及所有关联流水。") }
            .environment(\.locale, .init(identifier: "zh-Hans"))
        }
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        return list.sorted { sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap }
    }
    
    private func injectRealisticData() {
        try? modelContext.delete(model: LegalCase.self)
        try? modelContext.delete(model: FlowItem.self)
        try? modelContext.delete(model: Hearing.self)
        let calendar = Calendar.current
        let today = Date()
        
        func parseDate(_ str: String) -> Date {
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd HH:mm"
            return f.date(from: str) ?? Date()
        }
        
        func createCase(name: String, type: String, fee: Double, startDate: String, isArchived: Bool) {
            let start = parseDate(startDate)
            let c = LegalCase(name: name, createDate: start, caseType: type, revenueCap: fee, costLimit: fee * 0.2, isArchived: isArchived)
            c.caseNumber = "(2025) 苏01 民初 \(Int.random(in: 1000...9999))号"
            modelContext.insert(c)
            
            let future = calendar.date(byAdding: .day, value: Int.random(in: 1...15), to: today)!
            c.hearings.append(Hearing(date: future, location: "南京中院 \(Int.random(in: 1...20))法庭", type: .hearing, summary: "重要开庭，需带卷宗", isPinned: true))
        }
        
        createCase(name: "河西某大厦建筑纠纷", type: "民事", fee: 150000, startDate: "2025-01-05 10:00", isArchived: false)
        createCase(name: "李某诉某银行借贷合同", type: "商事", fee: 40000, startDate: "2025-01-18 09:00", isArchived: false)
        createCase(name: "王某刑事辩护案", type: "刑事", fee: 30000, startDate: "2025-02-10 14:00", isArchived: false)
        
        try? modelContext.save()
    }
}

// MARK: - 项目卡片
struct ProjectCardView: View {
    let legalCase: LegalCase
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    // 筛选未来一周内的日程
    var upcomingEvents: [Hearing] {
        let now = Date()
        let oneWeekLater = Calendar.current.date(byAdding: .day, value: 7, to: now)!
        return legalCase.hearings.filter { $0.date >= now && $0.date <= oneWeekLater }.sorted { $0.date < $1.date }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            headerSection
            
            Divider()
            
            // 拆分复杂部分：急办日程
            if !upcomingEvents.isEmpty {
                urgentEventsList
            }
            
            // 拆分复杂部分：近期流水
            if !legalCase.items.isEmpty {
                recentItemsList
            }
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 3)
    }
    
    // MARK: - 子视图拆解 (解决编译器超时报错)
    
    private var headerSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(legalCase.name).font(.headline).fontWeight(.bold).lineLimit(1).foregroundStyle(.primary)
                if !legalCase.caseNumber.isEmpty {
                    Text(legalCase.caseNumber).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                
                HStack(spacing: 8) {
                    TagView(text: legalCase.caseType, color: tagColor(for: legalCase.caseType))
                    
                    let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: legalCase.createDate), to: Calendar.current.startOfDay(for: Date())).day ?? 0
                    
                    Group {
                        Text("接案日期: ") + Text(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day())).bold()
                        Text(" · ")
                        Text("已历时: ") + Text("\(days)天").bold()
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("¥\(Int(legalCase.revenueCap).formatted())").font(.subheadline).bold().monospaced()
                // 实收：改为红色 (红盈)
                Text(legalCase.totalIncome > 0 ? "实收¥\(Int(legalCase.totalIncome))" : "暂无回款").font(.caption2).monospaced().foregroundStyle(legalCase.totalIncome > 0 ? .red : .secondary)
            }
        }
        .padding(.bottom, 4)
    }
    
    private var urgentEventsList: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(upcomingEvents.enumerated()), id: \.element.id) { index, event in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(event.date.formatted(.dateTime.month().day().hour().minute()))
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                        
                        HStack(spacing: 4) {
                            Image(systemName: event.type.icon)
                            Text(event.type.rawValue)
                        }.font(.system(size: 9, weight: .bold))
                        
                        Spacer()
                        
                        let daysRemaining = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: event.date)).day ?? 0
                        Text(daysRemaining == 0 ? "就在今天" : "\(daysRemaining)天后")
                            .font(.system(size: 8, weight: .black))
                    }
                    
                    HStack(alignment: .top, spacing: 4) {
                        Image(systemName: "mappin.and.ellipse")
                        Text(event.location.isEmpty ? "地点未明确" : event.location)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(
                    LinearGradient(
                        colors: [Color.red.opacity(max(0.1, 0.2 - Double(index) * 0.05)), Color.red.opacity(0.04)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(8)
            }
        }
        .padding(.vertical, 4)
    }
    
    private var recentItemsList: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !upcomingEvents.isEmpty { Divider().opacity(0.5) }
            ForEach(Array(legalCase.items.sorted { $0.date > $1.date }.prefix(3).enumerated()), id: \.element.id) { idx, item in
                HStack {
                    Image(systemName: getIcon(for: item.type)).font(.caption2)
                    Text(item.name).font(.caption).lineLimit(1)
                    Spacer()
                    Text(getValueStr(item)).font(.caption2).monospaced().foregroundStyle(getColor(for: item.type))
                }
                .foregroundStyle(carbonBlack).opacity(idx == 0 ? 1.0 : (idx == 1 ? 0.6 : 0.3))
            }
        }
        .padding(.top, 4)
    }
    
    // MARK: - 辅助逻辑
    
    func getIcon(for type: ItemType) -> String {
        switch type { case .time: return "clock"; case .cost: return "creditcard"; case .income: return "yensign.circle" }
    }
    
    func getValueStr(_ item: FlowItem) -> String {
        switch item.type { case .time: return "\(String(format: "%.1f", item.value))h"; case .cost: return "-¥\(Int(item.value))"; case .income: return "+¥\(Int(item.value))" }
    }
    
    // 收入红，支出绿
    func getColor(for type: ItemType) -> Color {
        switch type {
        case .time: return .primary
        case .cost: return Color(hex: "1B4D3E")
        case .income: return .red
        }
    }
    
    func tagColor(for type: String) -> Color {
        if type.contains("民事") { return .blue }
        if type.contains("刑事") { return .orange }
        if type.contains("顾问") { return .purple }
        return .gray
    }
}

struct TagView: View {
    let text: String; let color: Color
    var body: some View { Text(text).font(.system(size: 10, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(4) }
}
