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
    
    // MARK: - 🌙 最终版：南京律师真实业务数据 (15个精选案例)
        private func injectRealisticData() {
            // 1. 清空旧数据
            try? modelContext.delete(model: LegalCase.self)
            try? modelContext.delete(model: FlowItem.self)
            try? modelContext.delete(model: CaseAttachment.self)
            try? modelContext.delete(model: Hearing.self)
            try? modelContext.delete(model: AttachmentFolder.self)
            
            let calendar = Calendar.current
            let today = Date()
            
            // 南京真实法院列表
            let courts = [
                "南京市中级人民法院", "南京市鼓楼区人民法院", "南京市建邺区人民法院",
                "南京市秦淮区人民法院", "南京市玄武区人民法院", "南京市雨花台区人民法院",
                "南京江北新区人民法院", "江苏省高级人民法院"
            ]
            
            // 日期解析 (防2026 Bug)
            func date(_ str: String) -> Date {
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd HH:mm"
                formatter.locale = Locale(identifier: "en_US_POSIX")
                return formatter.date(from: str) ?? Date(timeIntervalSince1970: 0)
            }
            
            // 核心生成逻辑
            func createCase(name: String, type: String, fee: Double, startDate: String, isArchived: Bool, caseNum: String? = nil) {
                let start = date(startDate)
                let c = LegalCase(
                    name: name,
                    createDate: start,
                    caseType: type,
                    revenueCap: fee,
                    costLimit: fee * 0.25,
                    isArchived: isArchived
                )
                
                // 1. 设置案号 (民事/刑事必填，其他选填)
                if let num = caseNum {
                    c.caseNumber = num
                } else if type == "民事" || type == "刑事" {
                    let year = calendar.component(.year, from: start)
                    c.caseNumber = "(\(year)) 苏01 民初 \(Int.random(in: 1000...9999))号"
                }
                
                modelContext.insert(c)
                
                // 2. 生成流水 (>10条)
                var cursor = start
                
                // A. 签约与首款
                c.items.append(FlowItem(date: cursor, name: "案件受理与签约", type: .time, value: 2.0))
                cursor = calendar.date(byAdding: .hour, value: 2, to: cursor)!
                c.items.append(FlowItem(date: cursor, name: "收取前期律师费", type: .income, value: fee * (isArchived ? 0.5 : 0.6), incomeCategory: .fee))
                
                // B. 办案过程 (循环生成 8-12 条)
                let actions = ["阅卷", "起草法律文书", "与当事人沟通", "案例检索", "证据整理", "与法官电话沟通", "团队案件研讨"]
                let costs = ["打印复印费", "市内交通费(滴滴)", "查档费", "邮寄费(顺丰)"]
                
                let steps = Int.random(in: 10...14)
                for i in 0..<steps {
                    // 每次推进 3-10 天
                    cursor = calendar.date(byAdding: .day, value: Int.random(in: 3...10), to: cursor)!
                    if cursor > today { break } // 不能超过今天
                    
                    if i % 3 == 0 {
                        // 成本
                        let cost = costs.randomElement()!
                        let val = cost.contains("查档") ? 200.0 : Double.random(in: 30...80)
                        c.items.append(FlowItem(date: cursor, name: cost, type: .cost, value: val))
                    } else {
                        // 工时
                        let work = actions.randomElement()!
                        c.items.append(FlowItem(date: cursor, name: work, type: .time, value: Double.random(in: 1.0...4.0)))
                    }
                }
                
                // C. 庭审 (民事/刑事 必须有，其他随机)
                if type == "民事" || type == "刑事" || Bool.random() {
                    // 安排在开始后 1-3 个月
                    let hearingDate = calendar.date(byAdding: .day, value: Int.random(in: 30...90), to: start)!
                    
                    // 如果是归档的，或者日期在今天之前，就生成已发生的庭审
                    if hearingDate < today {
                        c.hearings.append(Hearing(
                            date: hearingDate,
                            location: courts.randomElement()!,
                            stage: .firstInstance,
                            type: .hearing,
                            summary: "\(type)一审开庭",
                            result: isArchived ? [.win, .loss, .settlement].randomElement()! : nil
                        ))
                        // 开庭当天的工时和差旅
                        c.items.append(FlowItem(date: hearingDate, name: "出庭", type: .time, value: 4.0))
                        c.items.append(FlowItem(date: hearingDate, name: "庭审往返交通", type: .cost, value: 100))
                    } else if !isArchived {
                        // 未来的庭审 (仅限进行中)
                        c.hearings.append(Hearing(
                            date: hearingDate,
                            location: courts.randomElement()!,
                            stage: .firstInstance,
                            type: .hearing,
                            summary: "即将开庭",
                            isPinned: true
                        ))
                    }
                }
                
                // D. 尾款 (仅归档)
                if isArchived {
                    let endDate = calendar.date(byAdding: .day, value: Int.random(in: 5...20), to: cursor)!
                    if endDate < today {
                        c.items.append(FlowItem(date: endDate, name: "收到判决/结案", type: .time, value: 1.0))
                        let remain = fee - c.totalIncome
                        if remain > 0 {
                            c.items.append(FlowItem(date: endDate, name: "结案尾款", type: .income, value: remain, incomeCategory: .fee))
                        }
                    }
                }
            }
            
            print("🚀 开始注入南京律师数据...")
            
            // ==========================================
            // 📂 归档案件 (11个) - 覆盖所有类型
            // ==========================================
            
            // 1. 民事 (离婚)
            createCase(name: "张某离婚纠纷", type: "民事", fee: 15000, startDate: "2023-03-10 09:00", isArchived: true, caseNum: "(2023) 苏0106 民初 1205号")
            
            // 2. 民事 (借贷)
            createCase(name: "李某民间借贷追偿", type: "民事", fee: 8000, startDate: "2023-05-12 10:00", isArchived: true, caseNum: "(2023) 苏0104 民初 882号")
            
            // 3. 刑事 (危险驾驶 - 必有庭审)
            createCase(name: "王某危险驾驶案", type: "刑事", fee: 20000, startDate: "2023-06-01 14:00", isArchived: true, caseNum: "(2023) 苏0102 刑初 33号")
            
            // 4. 刑事 (盗窃)
            createCase(name: "赵某涉嫌盗窃案", type: "刑事", fee: 35000, startDate: "2023-09-15 09:00", isArchived: true, caseNum: "(2023) 苏0115 刑初 101号")
            
            // 5. 商事 (买卖合同)
            createCase(name: "南京XX建材货款纠纷", type: "商事", fee: 50000, startDate: "2024-01-10 10:00", isArchived: true, caseNum: "(2024) 苏01 民终 560号")
            
            // 6. 商事 (股权转让)
            createCase(name: "江苏XX科技股权回购", type: "商事", fee: 120000, startDate: "2024-03-05 09:00", isArchived: true)
            
            // 7. 行政 (拆迁补偿)
            createCase(name: "鼓楼区XX房屋征收决定", type: "行政", fee: 40000, startDate: "2024-04-20 14:00", isArchived: true)
            
            // 8. 行政 (行政处罚复议)
            createCase(name: "某餐饮店环保处罚复议", type: "行政", fee: 15000, startDate: "2024-06-10 10:00", isArchived: true)
            
            // 9. 知产 (商标侵权)
            createCase(name: "XX品牌商标维权系列", type: "知产", fee: 60000, startDate: "2024-07-01 09:00", isArchived: true)
            
            // 10. 顾问 (年度)
            createCase(name: "南京XX软件2023常法", type: "顾问", fee: 50000, startDate: "2023-01-01 09:00", isArchived: true)
            
            // 11. 顾问 (专项)
            createCase(name: "XX公司人员优化专项", type: "顾问", fee: 30000, startDate: "2024-08-15 10:00", isArchived: true)
            
            
            // ==========================================
            // 🔥 进行中案件 (4个)
            // ==========================================
            
            // 12. 民事 (房产 - 有未来庭审)
            createCase(name: "河西二手房买卖违约", type: "民事", fee: 45000, startDate: "2025-01-10 09:00", isArchived: false, caseNum: "(2025) 苏0105 民初 110号")
            
            // 13. 商事 (建设工程)
            createCase(name: "江北新区XX工程款结算", type: "商事", fee: 200000, startDate: "2025-02-15 10:00", isArchived: false)
            
            // 14. 知产 (不正当竞争)
            createCase(name: "某电商平台不正当竞争", type: "知产", fee: 80000, startDate: "2025-03-01 14:00", isArchived: false)
            
            // 15. 顾问 (2025常法)
            createCase(name: "江苏XX集团2025常法", type: "顾问", fee: 100000, startDate: "2025-01-01 09:00", isArchived: false)
            
            try? modelContext.save()
            print("✅ 15条精选数据注入完成！(含庭审、案号、>10条流水)")
        }
}

// MARK: - 项目卡片 (日程 + 渐变流水)
struct ProjectCardView: View {
    let legalCase: LegalCase
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    // 日程列表
    var events: [Hearing] { legalCase.displayEvents }
    
    // 近期流水：按时间倒序取前3个
    var recentItems: [FlowItem] {
        legalCase.items.sorted { $0.date > $1.date }.prefix(3).map { $0 }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // A. 顶部：标题与资金
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    // 1. 案件名称
                    Text(legalCase.name).font(.headline).fontWeight(.bold).lineLimit(1)
                    
                    // 2. [新增] 案号单独一行 (灰色小字)
                    if !legalCase.caseNumber.isEmpty {
                        Text(legalCase.caseNumber)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .padding(.bottom, 2)
                    }
                    
                    // 3. 标签 + 日期 + 已接天数
                    HStack(spacing: 6) {
                        TagView(text: legalCase.caseType, color: tagColor(for: legalCase.caseType))
                        
                        // 计算天数
                        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: legalCase.createDate), to: Calendar.current.startOfDay(for: Date())).day ?? 0
                        
                        Text("\(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day())) · 已接\(days)天")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer()
                
                // 右侧资金
                VStack(alignment: .trailing, spacing: 2) {
                    Text("¥\(Int(legalCase.revenueCap).formatted())").font(.subheadline).bold().monospaced()
                    Text(legalCase.totalIncome > 0 ? "实收 ¥\(Int(legalCase.totalIncome))" : "暂无回款")
                        .font(.caption2).monospaced().foregroundStyle(legalCase.totalIncome > 0 ? .green : .secondary)
                }
            }
            .padding(.bottom, 4)
            
            Divider()
            
            // B. 日程区域 (开庭图标强化 + 倒计时)
            if events.isEmpty {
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
                                .foregroundStyle(event.type == .hearing ? .red : (event.isPast ? .gray : .blue))
                            
                            // [日期]
                            Text(event.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).month().day()))
                                .font(.caption).monospaced()
                                .foregroundStyle(event.isPast ? .secondary : .primary)
                            
                            // [倒计时]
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
                            
                            // [标题]
                            if event.type == .hearing {
                                Text(event.stage.rawValue).font(.caption).lineLimit(1)
                                if !event.location.isEmpty {
                                    Text("@\(event.location)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            } else {
                                Text(event.summary ?? event.location).font(.caption).lineLimit(1).foregroundStyle(.secondary)
                            }
                            
                            Spacer()
                            
                            if let res = event.result {
                                Text(res.rawValue).font(.system(size: 9)).bold().foregroundStyle(Color(res.colorName))
                            } else if event.isPinned {
                                Image(systemName: "pin.fill").font(.system(size: 8)).foregroundStyle(.orange).rotationEffect(.degrees(45))
                            }
                        }
                    }
                }
                .padding(.bottom, 4)
            }
            
            // C. 近期流水
            if !recentItems.isEmpty {
                if !events.isEmpty { Divider().opacity(0.5) }
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(recentItems.enumerated()), id: \.element.id) { index, item in
                        HStack {
                            Image(systemName: getIcon(for: item.type)).font(.caption2)
                            Text(item.name).font(.caption).lineLimit(1)
                            Spacer()
                            Text(getValueStr(item)).font(.caption2).monospaced().foregroundStyle(getColor(for: item.type))
                        }
                        .foregroundStyle(carbonBlack)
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
