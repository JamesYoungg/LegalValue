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
                
                ScrollView {
                    VStack(spacing: 16) {
                        
                        // MARK: - 1. 每日律言 (雷打不动，永远显示)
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
                                    
                                    // 即使没数据，也展示额度条
                                    if !isVIPUser {
                                        limitProgressBar
                                            .opacity(0.8)
                                    }
                                }
                                .padding(.top, 20)
                            } else {
                                ContentUnavailableView.search(text: searchText)
                            }
                        } else {
                            // --- 有数据状态 ---
                            if searchText.isEmpty {
                                // 概览组件
                                MiniStatView(cases: activeCases, title: "进行中概览")
                                    .padding(.horizontal)
                                
                                // 免费限额进度条
                                if !isVIPUser {
                                    limitProgressBar
                                }
                            }
                            
                            // 列表头
                            listHeader
                            
                            // 案件列表
                            caseList
                        }
                    }
                    .padding(.bottom, 80)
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
                    // 仅保留注入数据的闪光按钮
                    Button { injectRealisticData() } label: { Image(systemName: "sparkles").foregroundStyle(.purple) }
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
    }
    
    var caseList: some View {
        LazyVStack(spacing: 12) {
            ForEach(filteredCases) { c in
                NavigationLink(value: c) {
                    ProjectCardView(legalCase: c)
                }
                .contextMenu {
                    Button { navigationPath.append(c) } label: { Label("详情", systemImage: "doc.text") }
                    Button(role: .destructive) {
                        caseToDelete = c; showDeleteAlert = true
                    } label: { Label("删除案件", systemImage: "trash") }
                }
            }
        }
        .padding(.horizontal)
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        return list.sorted { sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap }
    }
    
    // MARK: - 真实数据注入 (南京年轻律师精品版)
    private func injectRealisticData() {
        // 先清空旧数据，保证“精品”感
        try? modelContext.delete(model: LegalCase.self)
        try? modelContext.delete(model: FlowItem.self)
        try? modelContext.save()

        let calendar = Calendar.current
        let now = Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        // 辅助函数
        func createFullCase(name: String, type: String, fee: Double, dateStr: String, items: [(String, ItemType, Double, Int)], hearings: [(Date, String)], isArchived: Bool = false) {
            let date = dateFormatter.date(from: dateStr) ?? now
            // 年轻律师通常预算控制较紧，成本红线设为 15%
            let c = LegalCase(name: name, createDate: date, caseType: type, revenueCap: fee, costLimit: fee * 0.15, isArchived: isArchived)
            
            // 生成贴近南京法院的案号 (01:南京中院, 04:玄武, 05:建邺 等)
            let year = calendar.component(.year, from: date)
            let regionCode = ["01", "04", "05", "13"].randomElement()!
            c.caseNumber = "(\(year)) 苏\(regionCode) 民初 \(Int.random(in: 1000...9999))号"
            modelContext.insert(c)
            
            for (itemName, iType, val, offset) in items {
                let itemDate = calendar.date(byAdding: .day, value: offset, to: date)!
                let item = FlowItem(date: itemDate, name: itemName, type: iType, value: val)
                item.legalCase = c
                modelContext.insert(item)
            }
            
            for (hDate, loc) in hearings {
                let h = Hearing(date: hDate, location: loc, type: .hearing, summary: "开庭准备")
                h.legalCase = c
                modelContext.insert(h)
            }
        }

        // --- 进行中案件 (3个) ---
        
        // 1. 建邺区 MCN 机构解约纠纷 (南京特色：新媒体产业)
        createFullCase(
            name: "建邺区某MCN机构网红解约仲裁",
            type: "劳动争议",
            fee: 35000,
            dateStr: "2025-01-10",
            items: [
                ("前期咨询费", .income, 5000, 0),
                ("仲裁立案", .time, 4.0, 3),
                ("证据保全公证费", .cost, 1200, 5)
            ],
            hearings: [
                (calendar.date(byAdding: .day, value: 5, to: now)!, "南京市建邺区劳动人事争议仲裁委 第二仲裁庭")
            ]
        )

        // 2. 雨花台区 软件外包合同纠纷 (南京特色：软件谷)
        createFullCase(
            name: "雨花软件谷某科技公司开发合同纠纷",
            type: "民事",
            fee: 80000,
            dateStr: "2024-12-20",
            items: [
                ("首笔代理费", .income, 40000, 1),
                ("对方公司背调", .time, 2.5, 2),
                ("差旅费(去苏州)", .cost, 650, 4),
                ("起诉状撰写", .time, 5.0, 6)
            ],
            hearings: [
                (calendar.date(byAdding: .day, value: 12, to: now)!, "南京市雨花台区人民法院 第八法庭")
            ]
        )
        
        // 3. 刑事援助/轻罪辩护
        createFullCase(
            name: "张某涉嫌帮助信息网络犯罪活动罪",
            type: "刑事",
            fee: 20000,
            dateStr: "2025-02-08",
            items: [
                ("家属咨询", .time, 2.0, 0),
                ("全额律师费", .income, 20000, 1),
                ("看守所会见", .time, 3.5, 3),
                ("打车费", .cost, 85, 3)
            ],
            hearings: [
                (calendar.date(byAdding: .day, value: 2, to: now)!, "南京市第三看守所 律师会见室")
            ]
        )

        // --- 归档案件 (2个) ---
        
        // 4. 秦淮区 商铺租赁纠纷
        createFullCase(
            name: "老门东某餐饮商铺租赁合同纠纷",
            type: "民事",
            fee: 50000,
            dateStr: "2024-06-15",
            items: [
                ("首期律师费", .income, 25000, 1),
                ("胜诉尾款", .income, 25000, 90),
                ("多次调解", .time, 12.0, 45)
            ],
            hearings: [],
            isArchived: true
        )
        
        // 5. 年度法律顾问
        createFullCase(
            name: "2024年度鼓楼区某文化传媒公司常法",
            type: "顾问",
            fee: 30000,
            dateStr: "2024-01-01",
            items: [
                ("上半年顾问费", .income, 15000, 5),
                ("下半年顾问费", .income, 15000, 185),
                ("合同审查(共32份)", .time, 28.0, 100)
            ],
            hearings: [],
            isArchived: true
        )

        try? modelContext.save()
    }
}

// MARK: - ✨ [补全] 项目卡片组件 (此前丢失的部分)
struct ProjectCardView: View {
    let legalCase: LegalCase
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    var upcomingEvents: [Hearing] {
        let now = Date()
        let oneWeekLater = Calendar.current.date(byAdding: .day, value: 7, to: now)!
        return legalCase.hearings.filter { $0.date >= now && $0.date <= oneWeekLater }.sorted { $0.date < $1.date }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(legalCase.name).font(.headline).fontWeight(.bold).lineLimit(1).foregroundStyle(.primary)
                    if !legalCase.caseNumber.isEmpty {
                        Text(legalCase.caseNumber).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
                    }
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
                }
                .padding(.vertical, 4)
            }
            
            if !legalCase.items.isEmpty {
                Divider().opacity(0.5)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(legalCase.items.sorted { $0.date > $1.date }.prefix(2).enumerated()), id: \.element.id) { idx, item in
                        HStack {
                            Image(systemName: item.type == .time ? "clock" : (item.type == .income ? "yensign.circle" : "creditcard")).font(.system(size: 9))
                            Text(item.name).font(.system(size: 10)).lineLimit(1)
                            Spacer()
                            Text(getValueStr(item)).font(.system(size: 10, design: .monospaced)).bold()
                        }
                        .foregroundStyle(.secondary).opacity(idx == 0 ? 1 : 0.5)
                    }
                }
            }
        }
        .padding(16).background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
    
    func getValueStr(_ item: FlowItem) -> String {
        switch item.type {
        case .time: return "\(item.value)h"
        case .cost: return "-¥\(Int(item.value))"
        case .income: return "+¥\(Int(item.value))"
        }
    }
    
    func tagColor(for type: String) -> Color {
        if type.contains("民事") { return .blue }
        if type.contains("刑事") { return .orange }
        if type.contains("顾问") { return .purple }
        return .gray
    }
}

// MARK: - ✨ [补全] 标签组件
struct TagView: View {
    let text: String; let color: Color
    var body: some View {
        Text(text).font(.system(size: 9, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 2).background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(4)
    }
}
