import SwiftUI
import SwiftData

// 1. 排序选项枚举
enum SortOption {
    case dateDesc, moneyDesc
}

// 2. 导航路径的目标枚举
enum NavigationTarget: Hashable {
    case archived
}

struct ProjectListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.isSearching) private var isSearching
    
    // 仅查询未归档的案件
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
                Color(red: 0.95, green: 0.95, blue: 0.95).ignoresSafeArea()
                
                if filteredCases.isEmpty {
                    if searchText.isEmpty {
                        ContentUnavailableView(
                            "暂无进行中工作",
                            systemImage: "briefcase",
                            description: Text("点击右上角 + 新建第一个案子")
                        )
                    } else {
                        ContentUnavailableView.search(text: searchText)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            if !isSearching {
                                MiniStatView(cases: activeCases, title: "进行中概览")
                                    .padding(.top, 10)
                                    .padding(.horizontal)
                            }
                            
                            HStack {
                                Text("项目列表").font(.headline).foregroundStyle(.secondary)
                                Spacer()
                                Menu {
                                    Picker("排序", selection: $sortOption) {
                                        Label("按时间", systemImage: "calendar").tag(SortOption.dateDesc)
                                        Label("按金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc)
                                    }
                                } label: { Image(systemName: "arrow.up.arrow.down.circle").foregroundStyle(.black) }
                                
                                Button {
                                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                    navigationPath.append(NavigationTarget.archived)
                                } label: {
                                    Image(systemName: "archivebox").foregroundStyle(.black)
                                }
                            }.padding(.horizontal)
                            
                            LazyVStack(spacing: 12) {
                                ForEach(filteredCases) { c in
                                    NavigationLink(value: c) {
                                        ProjectCardView(legalCase: c)
                                    }
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            caseToDelete = c
                                            showDeleteAlert = true
                                        } label: { Label("删除工作", systemImage: "trash") }
                                    }
                                }
                            }
                            .padding(.horizontal)
                            .padding(.bottom, 80)
                        }
                    }
                }
            }
            .navigationTitle("工作台")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "搜索项目名称..."
            )
            .navigationDestination(for: LegalCase.self) { c in
                ReceiptView(legalCase: c)
            }
            .navigationDestination(for: NavigationTarget.self) { target in
                if target == .archived {
                    ArchivedListView()
                }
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
            .alert("确认删除？", isPresented: $showDeleteAlert) {
                Button("删除", role: .destructive) { if let c = caseToDelete { modelContext.delete(c) } }
                Button("取消", role: .cancel) {}
            } message: { Text("删除操作不可恢复。") }
            .environment(\.locale, .init(identifier: "zh-Hans"))
        }
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        return list.sorted {
            sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap
        }
    }
    
    // MARK: - 🧪 律值 V18.0 全量测试数据
    private func injectRealisticData() {
        try? modelContext.delete(model: LegalCase.self)
        try? modelContext.delete(model: FlowItem.self)
        try? modelContext.delete(model: CaseAttachment.self)
        try? modelContext.delete(model: Hearing.self)
        try? modelContext.delete(model: AttachmentFolder.self)
        
        let now = Date()
        let cal = Calendar.current
        
        // 1. 高晟盈案 (完美展示所有特性：有开庭、有会见、有流水)
        let active1 = LegalCase(name: "高晟盈房屋租赁合同纠纷", createDate: now, caseType: "民事", revenueCap: 150000, costLimit: 10000)
        active1.caseNumber = "(2025)苏05民初1204号"
        modelContext.insert(active1)
        
        // 流水 (近期动态)
        active1.items.append(FlowItem(date: cal.date(byAdding: .day, value: -1, to: now)!, name: "前往法院立案", type: .cost, value: 50))
        active1.items.append(FlowItem(date: cal.date(byAdding: .day, value: -2, to: now)!, name: "起草起诉状", type: .time, value: 4))
        active1.items.append(FlowItem(date: cal.date(byAdding: .day, value: -5, to: now)!, name: "预收律师费", type: .income, value: 30000))
        
        // 日程 (置顶与未来)
        active1.hearings.append(Hearing(date: cal.date(byAdding: .day, value: 10, to: now)!, location: "苏州市姑苏区法院", stage: .firstInstance, type: .hearing, isPinned: true))
        active1.hearings.append(Hearing(date: cal.date(byAdding: .day, value: 3, to: now)!, location: "律所会议室", type: .meeting, summary: "客户证据核对会", isPinned: false))
        
        // 2. 蓝鲸智造 (只有日程)
        let active2 = LegalCase(name: "蓝鲸智造货款纠纷", createDate: cal.date(byAdding: .day, value: -10, to: now)!, caseType: "民事", revenueCap: 150000, costLimit: 30000)
        active2.caseNumber = "(2026)苏01民初888号"
        modelContext.insert(active2)
        active2.hearings.append(Hearing(date: cal.date(byAdding: .day, value: 5, to: now)!, location: "线上", type: .deadline, summary: "举证期限届满", isPinned: true))

        // 3. 半导体专项 (只有流水)
        let active3 = LegalCase(name: "半导体公司股权激励专项", createDate: cal.date(byAdding: .day, value: -5, to: now)!, caseType: "非诉", revenueCap: 200000, costLimit: 5000)
        modelContext.insert(active3)
        active3.items.append(FlowItem(date: now, name: "创始人访谈", type: .time, value: 2.5))
        active3.items.append(FlowItem(date: cal.date(byAdding: .day, value: -1, to: now)!, name: "架构设计初稿", type: .time, value: 6))
        
        try? modelContext.save()
    }
}

// MARK: - 项目卡片 (日程 + 渐变流水)
struct ProjectCardView: View {
    let legalCase: LegalCase
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    // 日程列表
    var events: [Hearing] { legalCase.displayEvents }
    
    // [找回的小巧思] 近期流水：按时间倒序取前3个
    var recentItems: [FlowItem] {
        legalCase.items.sorted { $0.date > $1.date }.prefix(3).map { $0 }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // A. 顶部：标题与资金
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(legalCase.name).font(.headline).fontWeight(.bold).lineLimit(1)
                    HStack(spacing: 6) {
                        TagView(text: legalCase.caseType, color: tagColor(for: legalCase.caseType))
                        if !legalCase.caseNumber.isEmpty {
                            Text(legalCase.caseNumber).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        } else {
                            Text(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day())).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("¥\(Int(legalCase.revenueCap).formatted())").font(.subheadline).bold().monospaced()
                    Text(legalCase.totalIncome > 0 ? "实收 ¥\(Int(legalCase.totalIncome))" : "暂无回款")
                        .font(.caption2).monospaced().foregroundStyle(legalCase.totalIncome > 0 ? .green : .secondary)
                }
            }
            
            Divider()
            
            // B. 日程区域 (开庭图标强化 + 倒计时)
            if events.isEmpty {
                // 如果没有日程，这里什么都不显示，留给下面的流水显示
                // 或者显示一个极简的占位，视情况而定，这里为了紧凑先不显示占位
                if recentItems.isEmpty {
                    Text("暂无安排").font(.caption).foregroundStyle(.secondary).padding(.vertical, 4)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(events) { event in
                        HStack(spacing: 6) {
                            // [图标]
                            Image(systemName: event.type.icon)
                                .font(.caption)
                                .foregroundStyle(event.type == .hearing ? .red : (event.isPast ? .gray : .blue)) // 开庭用红色强调
                            
                            // [日期] 中文格式
                            Text(event.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).month().day()))
                                .font(.caption).monospaced()
                                .foregroundStyle(event.isPast ? .secondary : .primary)
                            
                            // [倒计时] 仅限未来日程
                            if !event.isPast {
                                let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: event.date)).day ?? 0
                                if days >= 0 {
                                    Text(days == 0 ? "今天" : "\(days)天后")
                                        .font(.system(size: 8, weight: .bold))
                                        .padding(.horizontal, 4).padding(.vertical, 2)
                                        .background(days <= 3 ? Color.red.opacity(0.1) : Color.blue.opacity(0.1))
                                        .foregroundStyle(days <= 3 ? .red : .blue)
                                        .cornerRadius(4)
                                }
                            }
                            
                            // [标题/地点]
                            if event.type == .hearing {
                                Text(event.stage.rawValue).font(.caption).lineLimit(1)
                                if !event.location.isEmpty {
                                    Text("@\(event.location)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            } else {
                                Text(event.summary ?? event.location).font(.caption).lineLimit(1).foregroundStyle(.secondary)
                            }
                            
                            Spacer()
                            
                            // [结果/置顶]
                            if let res = event.result {
                                Text(res.rawValue).font(.system(size: 9)).bold().foregroundStyle(Color(res.colorName))
                            } else if event.isPinned {
                                Image(systemName: "pin.fill").font(.system(size: 8)).foregroundStyle(.orange).rotationEffect(.degrees(45))
                            }
                        }
                    }
                }
                .padding(.bottom, 4) // 与下方流水隔开一点
            }
            
            // C. [回归的小巧思] 近期流水动态 (渐变色)
            if !recentItems.isEmpty {
                // 如果上面有日程，加个分割线好看点
                if !events.isEmpty {
                    Divider().opacity(0.5)
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(recentItems.enumerated()), id: \.element.id) { index, item in
                        HStack {
                            Image(systemName: getIcon(for: item.type)).font(.caption2)
                            Text(item.name).font(.caption).lineLimit(1)
                            Spacer()
                            Text(getValueStr(item)).font(.caption2).monospaced().foregroundStyle(getColor(for: item.type))
                        }
                        .foregroundStyle(carbonBlack)
                        // [灵魂设计] 透明度渐变：1.0 -> 0.6 -> 0.3
                        .opacity(index == 0 ? 1.0 : (index == 1 ? 0.6 : 0.3))
                    }
                }
            }
        }
        .padding(16).background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 3)
    }
    
    // 辅助函数
    func getIcon(for type: ItemType) -> String { switch type { case .time: return "clock"; case .cost: return "creditcard"; case .income: return "yensign.circle" } }
    func getValueStr(_ item: FlowItem) -> String { switch item.type { case .time: return "\(String(format: "%.1f", item.value))h"; case .cost: return "-¥\(Int(item.value))"; case .income: return "+¥\(Int(item.value))" } }
    func getColor(for type: ItemType) -> Color { switch type { case .time: return .primary; case .cost: return .red; case .income: return .green } }
    func tagColor(for type: String) -> Color {
        if type.contains("民事") { return .blue }
        if type.contains("刑事") { return .orange }
        if type.contains("顾问") { return .purple }
        return .gray
    }
}

struct TagView: View {
    let text: String; let color: Color
    var body: some View {
        Text(text).font(.system(size: 10, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(4)
    }
}
