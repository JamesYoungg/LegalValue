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
                                // ✨ [新增] 插入在这里！
                                DailyWisdomView()
                                    .padding(.horizontal)
                                    .padding(.top, 10)
                                // 顶部概览组件 (此处调用 DashboardComponents.swift 中的 MiniStatView)
                                MiniStatView(cases: activeCases, title: "进行中概览").padding(.top, 10).padding(.horizontal)
                                
                                // [显示免费限额进度条]
                                if !isVIPUser {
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
                                        Button { navigationPath.append(c) } label: { Label("详情", systemImage: "doc.text") }
                                        Button(role: .destructive) {
                                            caseToDelete = c; showDeleteAlert = true
                                        } label: { Label("删除案件", systemImage: "trash") }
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
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        return list.sorted { sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap }
    }
    
    // MARK: - 补偿性测试数据注入 (已修复参数顺序)
    private func injectRealisticData() {
        try? modelContext.delete(model: LegalCase.self)
        try? modelContext.delete(model: FlowItem.self)
        try? modelContext.save()

        let calendar = Calendar.current
        let now = Date()
        
        func createFullCase(name: String, type: String, fee: Double, dateStr: String, items: [(String, ItemType, Double, Int)], hearings: [(Date, String)]) {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
            let date = f.date(from: dateStr) ?? now
            let c = LegalCase(name: name, createDate: date, caseType: type, revenueCap: fee, costLimit: fee * 0.1)
            c.caseNumber = "(2025) 苏0\(Int.random(in: 1...9)) 民初 \(Int.random(in: 1000...9000))号"
            modelContext.insert(c)
            
            // 注入流水 (修复参数顺序：date 必须在 name 前面)
            for (itemName, iType, val, offset) in items {
                let itemDate = calendar.date(byAdding: .day, value: offset, to: date)!
                let item = FlowItem(date: itemDate, name: itemName, type: iType, value: val) // [已修复]
                item.legalCase = c
                modelContext.insert(item)
            }
            
            // 注入日程
            for (hDate, loc) in hearings {
                let h = Hearing(date: hDate, location: loc, type: .hearing, summary: "开庭准备")
                h.legalCase = c
                modelContext.insert(h)
            }
        }

        createFullCase(name: "河西某大厦建设工程合同纠纷", type: "民事", fee: 450000, dateStr: "2025-01-05",
                       items: [("首笔律师费", .income, 150000, 1), ("阅卷工时", .time, 5.5, 2), ("差旅费", .cost, 1200, 3)],
                       hearings: [(calendar.date(byAdding: .day, value: 3, to: now)!, "南京市建邺区法院第 12 法庭")])

        createFullCase(name: "张某非法集资案辩护", type: "刑事", fee: 80000, dateStr: "2025-01-10",
                       items: [("全额代理费", .income, 80000, 1), ("看守所会见", .time, 3.0, 5)],
                       hearings: [(calendar.date(byAdding: .day, value: 1, to: now)!, "南京市看守所会见室")])

        createFullCase(name: "某半导体公司 2025 年度顾问", type: "顾问", fee: 120000, dateStr: "2025-01-01",
                       items: [("第一季度顾问费", .income, 30000, 2), ("合同审查", .time, 2.0, 10)],
                       hearings: [])

        try? modelContext.save()
    }
}

// MARK: - 项目卡片 (已修复内部逻辑)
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

struct TagView: View {
    let text: String; let color: Color
    var body: some View {
        Text(text).font(.system(size: 9, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 2).background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(4)
    }
}
