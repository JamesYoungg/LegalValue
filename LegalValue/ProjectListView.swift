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
    
    // MARK: - 🩸 救命版 V2：真实业务数据注入 (修复日期解析Bug)
    private func injectRealisticData() {
        // 1. 删库跑路（清空旧数据）
        try? modelContext.delete(model: LegalCase.self)
        try? modelContext.delete(model: FlowItem.self)
        try? modelContext.delete(model: CaseAttachment.self)
        try? modelContext.delete(model: Hearing.self)
        try? modelContext.delete(model: AttachmentFolder.self)
        
        let calendar = Calendar.current
        let today = Date()
        
        // 真实法院列表
        let courts = [
            "北京市朝阳区人民法院", "上海市浦东新区人民法院", "苏州市中级人民法院",
            "杭州互联网法院", "深圳市南山区人民法院", "南京市鼓楼区人民法院",
            "无锡市滨湖区人民法院", "最高人民法院", "苏州市姑苏区人民法院", "上海市静安区人民法院"
        ]
        
        // [关键修复] 字符串转日期 (强制 24小时制解析，防止变回当前时间)
        func date(_ str: String) -> Date {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd HH:mm"
            // ⚠️ 极其重要：强制使用 POSIX 格式，忽略用户手机的 12/24小时制设置
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone.current
            
            if let d = formatter.date(from: str) {
                return d
            } else {
                print("❌ 日期解析失败: \(str)，请检查格式！")
                // 如果解析失败，为了不让数据乱掉，我们回退到一个明显的错误时间（比如1970年），方便发现
                return Date(timeIntervalSince1970: 0)
            }
        }
        
        print("🚀 开始注入数据... (当前时间: \(today))")
        
        // ==========================================
        // 🎭 剧本一：2023年 独立执业元年 (归档 10个)
        // ==========================================
        
        // Case 1: 朋友介绍的离婚案
        let c1 = LegalCase(name: "张伟离婚纠纷", createDate: date("2023-03-10 09:00"), caseType: "民事", revenueCap: 15000, costLimit: 3000, isArchived: true)
        c1.caseNumber = "(2023) 苏0508 民初 1203号"
        modelContext.insert(c1)
        c1.items.append(FlowItem(date: date("2023-03-12 10:00"), name: "首期律师费", type: .income, value: 10000, incomeCategory: .fee))
        c1.items.append(FlowItem(date: date("2023-03-15 14:00"), name: "民政局调档", type: .time, value: 3.0))
        c1.items.append(FlowItem(date: date("2023-03-15 14:30"), name: "调档费", type: .cost, value: 50))
        c1.items.append(FlowItem(date: date("2023-05-20 09:30"), name: "开庭", type: .time, value: 3.5))
        c1.hearings.append(Hearing(date: date("2023-05-20 09:30"), location: "苏州市姑苏区人民法院", stage: .firstInstance, type: .hearing, summary: "第一次开庭", result: .loss))
        
        // Case 2: 小额借贷
        let c2 = LegalCase(name: "李四民间借贷纠纷", createDate: date("2023-04-05 11:00"), caseType: "民事", revenueCap: 5000, costLimit: 1000, isArchived: true)
        c2.caseNumber = "(2023) 苏0591 民初 889号"
        modelContext.insert(c2)
        c2.items.append(FlowItem(date: date("2023-04-05 11:30"), name: "全额律师费", type: .income, value: 5000, incomeCategory: .fee))
        c2.items.append(FlowItem(date: date("2023-04-10 09:00"), name: "去派出所查被告户籍", type: .time, value: 4.0))
        c2.items.append(FlowItem(date: date("2023-04-10 12:00"), name: "打车费", type: .cost, value: 120))
        c2.hearings.append(Hearing(date: date("2023-06-15 13:30"), location: "苏州工业园区人民法院", stage: .firstInstance, type: .hearing, summary: "缺席审判", result: .win))
        
        // Case 3: 刑事案件
        let c3 = LegalCase(name: "王某危险驾驶案", createDate: date("2023-06-01 22:00"), caseType: "刑事", revenueCap: 30000, costLimit: 5000, isArchived: true)
        modelContext.insert(c3)
        c3.items.append(FlowItem(date: date("2023-06-02 09:00"), name: "律师费", type: .income, value: 30000, incomeCategory: .fee))
        c3.items.append(FlowItem(date: date("2023-06-03 14:00"), name: "看守所会见", type: .time, value: 3.0))
        c3.items.append(FlowItem(date: date("2023-08-10 10:00"), name: "阅卷", type: .time, value: 5.0))
        c3.hearings.append(Hearing(date: date("2023-09-01 09:30"), location: "苏州市虎丘区人民法院", stage: .firstInstance, type: .hearing, summary: "认罪认罚", result: .partialWin))
        
        // Case 4: 顾问单位
        let c4 = LegalCase(name: "XX科技公司2023常法", createDate: date("2023-01-01 09:00"), caseType: "顾问", revenueCap: 50000, costLimit: 0, isArchived: true)
        modelContext.insert(c4)
        c4.items.append(FlowItem(date: date("2023-01-05 10:00"), name: "上半年顾问费", type: .income, value: 25000, incomeCategory: .fee))
        c4.items.append(FlowItem(date: date("2023-07-05 10:00"), name: "下半年顾问费", type: .income, value: 25000, incomeCategory: .fee))
        // 循环添加一些顾问工作
        for m in 1...12 {
            let mStr = String(format: "%02d", m)
            c4.items.append(FlowItem(date: date("2023-\(mStr)-15 14:00"), name: "审核合同", type: .time, value: 1.5))
        }
        
        // 快速填充2023年剩余6个案子
        let c23_names = ["赵六买卖合同", "孙七劳动仲裁", "周八交通事故", "吴九房屋租赁", "郑十装修纠纷", "钱十一名誉权"]
        for (i, name) in c23_names.enumerated() {
            let mStr = String(format: "%02d", i+5)
            let cc = LegalCase(name: name, createDate: date("2023-\(mStr)-12 10:00"), caseType: "民事", revenueCap: 20000, costLimit: 4000, isArchived: true)
            modelContext.insert(cc)
            cc.items.append(FlowItem(date: date("2023-\(mStr)-15 10:00"), name: "律师费", type: .income, value: 20000, incomeCategory: .fee))
            cc.items.append(FlowItem(date: date("2023-\(mStr)-20 10:00"), name: "起草文书", type: .time, value: 2.0))
            cc.hearings.append(Hearing(date: date("2023-11-20 14:00"), location: "苏州市中级人民法院", stage: .secondInstance, type: .hearing, summary: "二审开庭", result: .win))
        }

        // ==========================================
        // 📈 剧本二：2024年 业务起飞 (归档 15个)
        // ==========================================
        
        // Case 11: 标杆案件 - 股权纠纷 (大额)
        let c11 = LegalCase(name: "上海XX网络公司股权回购案", createDate: date("2024-03-01 09:00"), caseType: "商事", revenueCap: 200000, costLimit: 50000, isArchived: true)
        c11.caseNumber = "(2024) 沪0115 民初 3456号"
        modelContext.insert(c11)
        c11.items.append(FlowItem(date: date("2024-03-05 10:00"), name: "前期律师费", type: .income, value: 100000, incomeCategory: .fee))
        c11.items.append(FlowItem(date: date("2024-03-10 08:00"), name: "高铁 苏州-上海", type: .cost, value: 39.5))
        c11.items.append(FlowItem(date: date("2024-03-10 12:00"), name: "上海午餐", type: .cost, value: 80))
        c11.items.append(FlowItem(date: date("2024-04-15 08:00"), name: "去上海开庭", type: .time, value: 6.0))
        c11.hearings.append(Hearing(date: date("2024-04-15 09:00"), location: "上海市浦东新区人民法院", stage: .firstInstance, type: .hearing, summary: "第一次庭审激辩", result: .win))
        c11.items.append(FlowItem(date: date("2024-06-20 10:00"), name: "胜诉回款律师费", type: .income, value: 100000, incomeCategory: .fee))
        
        // Case 12: 异地大案 - 深圳知产
        let c12 = LegalCase(name: "深圳XX电子专利侵权案", createDate: date("2024-05-12 10:00"), caseType: "知产", revenueCap: 150000, costLimit: 40000, isArchived: true)
        modelContext.insert(c12)
        c12.items.append(FlowItem(date: date("2024-05-15 10:00"), name: "全风险代理", type: .income, value: 0, incomeCategory: .fee))
        c12.items.append(FlowItem(date: date("2024-06-01 08:00"), name: "飞深圳机票", type: .cost, value: 1200))
        c12.items.append(FlowItem(date: date("2024-06-01 20:00"), name: "深圳住宿(2晚)", type: .cost, value: 1600))
        c12.hearings.append(Hearing(date: date("2024-06-02 09:00"), location: "深圳市中级人民法院", stage: .firstInstance, type: .hearing, summary: "技术调查官参与", result: .settlement))
        c12.items.append(FlowItem(date: date("2024-08-01 10:00"), name: "和解回款分成", type: .income, value: 150000, incomeCategory: .fee))
        
        // 填充2024年其他13个普通案子
        let c24_courts = ["无锡市滨湖区人民法院", "常熟市人民法院", "苏州市虎丘区人民法院", "南京市鼓楼区人民法院"]
        for i in 1...13 {
            let mStr = String(format: "%02d", (i % 9) + 1)
            let cc = LegalCase(name: "2024常规案件-\(i)", createDate: date("2024-\(mStr)-10 10:00"), caseType: i % 2 == 0 ? "商事" : "民事", revenueCap: 30000, costLimit: 5000, isArchived: true)
            modelContext.insert(cc)
            cc.items.append(FlowItem(date: date("2024-\(mStr)-12 10:00"), name: "律师费", type: .income, value: 30000, incomeCategory: .fee))
            cc.items.append(FlowItem(date: date("2024-\(mStr)-15 10:00"), name: "差旅费", type: .cost, value: Double.random(in: 200...800)))
            cc.hearings.append(Hearing(date: date("2024-\(mStr)-20 09:30"), location: c24_courts.randomElement()!, stage: .firstInstance, type: .hearing, summary: "常规开庭", result: .win))
        }

        // ==========================================
        // 🔥 剧本三：2025年 至今 (进行中 6个)
        // ==========================================
        
        // Case 26: 2025开门红 - 建设工程大案
        let c26 = LegalCase(name: "南通XX建工集团工程款纠纷", createDate: date("2025-01-05 09:00"), caseType: "商事", revenueCap: 500000, costLimit: 100000, isArchived: false)
        c26.caseNumber = "(2025) 苏06 民初 110号"
        modelContext.insert(c26)
        c26.items.append(FlowItem(date: date("2025-01-10 10:00"), name: "前期律师费", type: .income, value: 200000, incomeCategory: .fee))
        c26.items.append(FlowItem(date: date("2025-01-15 09:00"), name: "去工地现场取证", type: .time, value: 6.0))
        c26.items.append(FlowItem(date: date("2025-01-15 12:00"), name: "加油费", type: .cost, value: 400))
        // 未来日程 (假设现在是2025/2026年，这里设置一个稍后的时间)
        c26.hearings.append(Hearing(date: date("2026-02-20 09:00"), location: "南通市中级人民法院", stage: .firstInstance, type: .hearing, summary: "第一次正式开庭", isPinned: true))
        
        // Case 27: 劳动仲裁
        let c27 = LegalCase(name: "刘某某违法解除劳动合同", createDate: date("2025-02-14 10:00"), caseType: "劳动争议", revenueCap: 8000, costLimit: 1000, isArchived: false)
        modelContext.insert(c27)
        c27.items.append(FlowItem(date: date("2025-02-14 10:30"), name: "律师费", type: .income, value: 8000, incomeCategory: .fee))
        c27.items.append(FlowItem(date: date("2025-02-20 14:00"), name: "整理证据材料", type: .time, value: 2.5))
        c27.hearings.append(Hearing(date: date("2025-11-20 14:00"), location: "苏州市劳动人事争议仲裁委员会", stage: .firstInstance, type: .hearing, summary: "仲裁庭审", result: nil))
        
        // Case 28: 杭州互联网法院案件
        let c28 = LegalCase(name: "杭州XX电商侵权纠纷", createDate: date("2025-03-01 10:00"), caseType: "知产", revenueCap: 40000, costLimit: 5000, isArchived: false)
        modelContext.insert(c28)
        c28.items.append(FlowItem(date: date("2025-03-05 10:00"), name: "律师费", type: .income, value: 20000, incomeCategory: .fee))
        c28.items.append(FlowItem(date: date("2025-03-10 10:00"), name: "网上立案", type: .time, value: 1.0))
        c28.hearings.append(Hearing(date: date("2026-01-30 10:00"), location: "杭州互联网法院", stage: .preTrial, type: .hearing, summary: "在线庭前谈话", isPinned: true))
        
        // Case 29 & 30: 两个小案子
        let c29 = LegalCase(name: "王五交通事故", createDate: date("2025-03-15 09:00"), caseType: "民事", revenueCap: 15000, costLimit: 2000, isArchived: false)
        modelContext.insert(c29)
        c29.items.append(FlowItem(date: date("2025-03-15 09:30"), name: "律师费", type: .income, value: 5000, incomeCategory: .fee))
        
        let c30 = LegalCase(name: "陈六房屋买卖", createDate: date("2025-03-18 14:00"), caseType: "民事", revenueCap: 60000, costLimit: 10000, isArchived: false)
        modelContext.insert(c30)
        c30.items.append(FlowItem(date: date("2025-03-18 15:00"), name: "律师费", type: .income, value: 30000, incomeCategory: .fee))
        
        try? modelContext.save()
        print("✅ 真实数据注入成功！Case 1 date: \(c1.createDate)")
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
