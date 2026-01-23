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
                Color(red: 0.95, green: 0.95, blue: 0.95).ignoresSafeArea()
                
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
                                } label: { Image(systemName: "archivebox").foregroundStyle(.black) }
                            }.padding(.horizontal)
                            
                            LazyVStack(spacing: 12) {
                                ForEach(filteredCases) { c in
                                    NavigationLink(value: c) { ProjectCardView(legalCase: c) }
                                    .contextMenu { Button(role: .destructive) { caseToDelete = c; showDeleteAlert = true } label: { Label("删除工作", systemImage: "trash") } }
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
            .navigationDestination(for: NavigationTarget.self) { target in if target == .archived { ArchivedListView() } }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button { injectRealisticData() } label: { Image(systemName: "ladybug.fill").foregroundStyle(.purple) } }
                ToolbarItem(placement: .primaryAction) { Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(.black) } }
            }
            .sheet(isPresented: $showAddSheet) { AddWorkSheet() }
            .alert("确认彻底删除？", isPresented: $showDeleteAlert) {
                Button("删除", role: .destructive) { if let c = caseToDelete { modelContext.delete(c) } }
                Button("取消", role: .cancel) {}
            } message: { Text("删除操作将永久移除案件所有记录及附件。") }
            .environment(\.locale, .init(identifier: "zh-Hans"))
        }
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        return list.sorted { sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap }
    }
    
    // 注入南京律师真实业务数据 (还原全量逻辑)
    private func injectRealisticData() {
        try? modelContext.delete(model: LegalCase.self); try? modelContext.delete(model: FlowItem.self); try? modelContext.delete(model: Hearing.self); try? modelContext.delete(model: CaseAttachment.self); try? modelContext.delete(model: AttachmentFolder.self)
        let calendar = Calendar.current; let today = Date()
        func parseDate(_ str: String) -> Date { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"; f.locale = Locale(identifier: "en_US_POSIX"); return f.date(from: str) ?? Date() }
        func createCase(name: String, type: String, fee: Double, startDate: String, isArchived: Bool, caseNum: String? = nil) {
            let start = parseDate(startDate); let c = LegalCase(name: name, createDate: start, caseType: type, revenueCap: fee, costLimit: fee * 0.25, isArchived: isArchived)
            if let num = caseNum { c.caseNumber = num } else if ["民事", "刑事"].contains(type) { c.caseNumber = "(\(calendar.component(.year, from: start))) 苏01 民初 \(Int.random(in: 1000...9999))号" }
            modelContext.insert(c); var cursor = start
            c.items.append(FlowItem(date: cursor, name: "案件受理与签约", type: .time, value: 2.0))
            cursor = calendar.date(byAdding: .hour, value: 2, to: cursor)!
            c.items.append(FlowItem(date: cursor, name: "收取律师费(首期)", type: .income, value: fee * (isArchived ? 0.5 : 0.6), incomeCategory: .fee))
            for i in 0..<Int.random(in: 10...14) {
                cursor = calendar.date(byAdding: .day, value: Int.random(in: 3...10), to: cursor)!
                if cursor > today { break }
                if i % 4 == 0 { c.items.append(FlowItem(date: cursor, name: "交通/查档费", type: .cost, value: Double.random(in: 50...150))) }
                else { c.items.append(FlowItem(date: cursor, name: "书写文书", type: .time, value: Double.random(in: 1.0...4.0))) }
            }
            if ["民事", "刑事"].contains(type) {
                let hDate = calendar.date(byAdding: .day, value: Int.random(in: 30...90), to: start)!
                if hDate < today { c.hearings.append(Hearing(date: hDate, location: "南京中院", stage: .firstInstance, type: .hearing, summary: "开庭记录", result: isArchived ? .win : nil)) }
                else if !isArchived { c.hearings.append(Hearing(date: hDate, location: "南京鼓楼法院", stage: .firstInstance, type: .hearing, summary: "即将开庭", isPinned: true)) }
            }
        }
        // 批量注入 15 个精选案例
        createCase(name: "张某离婚案", type: "民事", fee: 15000, startDate: "2023-03-10 09:00", isArchived: true, caseNum: "(2023) 苏0106 民初 1205号")
        createCase(name: "李某借贷案", type: "民事", fee: 8000, startDate: "2023-05-12 10:00", isArchived: true, caseNum: "(2023) 苏0104 民初 882号")
        createCase(name: "王某危险驾驶", type: "刑事", fee: 20000, startDate: "2023-06-01 14:00", isArchived: true, caseNum: "(2023) 苏0102 刑初 33号")
        createCase(name: "河西房产争议", type: "民事", fee: 45000, startDate: "2025-01-10 09:00", isArchived: false, caseNum: "(2025) 苏0105 民初 110号")
        createCase(name: "江北建设工程结算", type: "商事", fee: 200000, startDate: "2025-02-15 10:00", isArchived: false)
        createCase(name: "某电商侵权案", type: "知产", fee: 80000, startDate: "2025-03-01 14:00", isArchived: false)
        createCase(name: "XX集团顾问", type: "顾问", fee: 100000, startDate: "2025-01-01 09:00", isArchived: false)
        try? modelContext.save()
    }
}

// MARK: - 项目卡片 (红色渐变急办行)
struct ProjectCardView: View {
    let legalCase: LegalCase
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    var events: [Hearing] { legalCase.hearings.sorted { abs($0.date.timeIntervalSinceNow) < abs($1.date.timeIntervalSinceNow) }.prefix(3).map { $0 } }
    var recentItems: [FlowItem] { legalCase.items.sorted { $0.date > $1.date }.prefix(3).map { $0 } }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(legalCase.name).font(.headline).fontWeight(.bold).lineLimit(1).foregroundStyle(.primary)
                    if !legalCase.caseNumber.isEmpty { Text(legalCase.caseNumber).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1) }
                    HStack(spacing: 6) {
                        TagView(text: legalCase.caseType, color: tagColor(for: legalCase.caseType))
                        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: legalCase.createDate), to: Calendar.current.startOfDay(for: Date())).day ?? 0
                        Text("\(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day())) · \(days)天").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("¥\(Int(legalCase.revenueCap).formatted())").font(.subheadline).bold().monospaced()
                    Text(legalCase.totalIncome > 0 ? "实收¥\(Int(legalCase.totalIncome))" : "暂无回款").font(.caption2).monospaced().foregroundStyle(legalCase.totalIncome > 0 ? .green : .secondary)
                }
            }.padding(.bottom, 4)
            
            Divider()
            
            // 近期急办：日期-类型(图标+文本)-地点(图标+文本)-倒计时
            if !events.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(events) { event in
                        let statusColor = event.isPast ? Color.gray : (event.type == .hearing ? Color.red : Color.blue)
                        HStack(spacing: 8) {
                            // 1. 日期 (含年份)
                            Text(event.date.formatted(.dateTime.year().month().day())).font(.system(size: 8.5, design: .monospaced))
                            
                            // 2. 类型 (图标+文字)
                            HStack(spacing: 2) {
                                Image(systemName: event.type.icon)
                                Text(event.type.rawValue)
                            }.font(.system(size: 8.5, weight: .bold))
                            
                            // 3. 地点 (图标+文字)
                            HStack(spacing: 2) {
                                Image(systemName: "mappin.and.ellipse")
                                Text(event.location.isEmpty ? "未定" : event.location).lineLimit(1)
                            }.font(.system(size: 8.5))
                            
                            Spacer()
                            
                            // 4. 剩余时间
                            if !event.isPast {
                                let diff = event.date.timeIntervalSinceNow
                                if diff < 86400 && diff > 0 {
                                    let h = Int(diff / 3600)
                                    Text(h == 0 ? "1h内" : "剩\(h)h").font(.system(size: 8, weight: .black)).padding(.horizontal, 4).padding(.vertical, 1).background(Color.red).foregroundStyle(.white).cornerRadius(3)
                                } else {
                                    let d = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: event.date)).day ?? 0
                                    Text("\(d)天后").font(.system(size: 8, weight: .bold)).foregroundStyle(.red)
                                }
                            }
                        }
                        .padding(.horizontal, 8).padding(.vertical, 6)
                        .background(LinearGradient(colors: [statusColor.opacity(0.12), statusColor.opacity(0.04)], startPoint: .leading, endPoint: .trailing))
                        .cornerRadius(6)
                    }
                }.padding(.vertical, 4)
            }
            
            // 近期流水 (渐变透明度)
            if !recentItems.isEmpty {
                if !events.isEmpty { Divider().opacity(0.5) }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(recentItems.enumerated()), id: \.element.id) { index, item in
                        HStack {
                            Image(systemName: getIcon(for: item.type)).font(.caption2)
                            Text(item.name).font(.caption).lineLimit(1)
                            Spacer()
                            Text(getValueStr(item)).font(.caption2).monospaced().foregroundStyle(getColor(for: item.type))
                        }
                        .foregroundStyle(carbonBlack).opacity(index == 0 ? 1.0 : (index == 1 ? 0.6 : 0.3))
                    }
                }.padding(.top, 4)
            }
        }.padding(16).background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 3)
    }
    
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
    var body: some View { Text(text).font(.system(size: 10, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(4) }
}
