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
    
    // 焦点状态
    @FocusState private var isSearchFocused: Bool
    
    // 统一配色
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let paperGray = Color(red: 0.95, green: 0.95, blue: 0.97)
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                paperGray.ignoresSafeArea()
               
                VStack(spacing: 0) {
                    // MARK: - 1. 顶部功能区 (搜索 + 新增/取消)
                    HStack(spacing: 12) {
                        // 1.1 自定义搜索栏
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(isSearchFocused ? carbonBlack : .secondary)
                            
                            TextField("搜索项目名称...", text: $searchText)
                                .focused($isSearchFocused)
                                .submitLabel(.search)
                            
                            if !searchText.isEmpty {
                                Button {
                                    searchText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.gray.opacity(0.6))
                                }
                            }
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 12)
                        .background(Color.white)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(carbonBlack.opacity(isSearchFocused ? 0.1 : 0), lineWidth: 1)
                        )
                       
                        // 1.2 右侧按钮 (动画切换)
                        if isSearchFocused || !searchText.isEmpty {
                            Button {
                                withAnimation(.spring) {
                                    searchText = ""
                                    isSearchFocused = false
                                }
                            } label: {
                                Text("取消")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundStyle(carbonBlack)
                                    .padding(.horizontal, 8)
                                    .frame(height: 44)
                            }
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                        } else {
                            Button { showAddSheet = true } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .background(carbonBlack)
                                    .cornerRadius(12)
                                    .shadow(color: carbonBlack.opacity(0.2), radius: 4, x: 0, y: 2)
                            }
                            .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isSearchFocused)
                   
                    ScrollView {
                        VStack(spacing: 20) {
                            
                            // MARK: - 2. 核心概览 (融合提成配置)
                            if searchText.isEmpty && !isSearchFocused {
                                ProjectOverviewCard(
                                    cases: activeCases,
                                    title: "工作台概览",
                                    commissionRate: commissionRate,
                                    onConfigCommission: { showCommissionSheet = true }
                                )
                                .padding(.horizontal)
                                .transition(.move(edge: .top).combined(with: .opacity))
                               
                                // 免费版额度提示
                                if !isVIPUser {
                                    limitProgressBar
                                }
                            }
                            
                            // MARK: - 3. 列表区域
                            if filteredCases.isEmpty {
                                if searchText.isEmpty {
                                    EmptyStateView(showAddSheet: $showAddSheet)
                                } else {
                                    ContentUnavailableView.search(text: searchText)
                                }
                            } else {
                                VStack(spacing: 0) {
                                    // 3.1 列表头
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
                        .padding(.bottom, 40)
                        .animation(.spring, value: isSearchFocused)
                    }
                    .onTapGesture {
                        if isSearchFocused { isSearchFocused = false }
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: LegalCase.self) { c in ReceiptView(legalCase: c) }
            .navigationDestination(for: NavigationTarget.self) { target in
                if target == .archived { ArchivedListView() }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { injectRealisticData() } label: {
                        Image(systemName: "sparkles").font(.caption).foregroundStyle(.purple)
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
    
    // MARK: - 列表头
    var listHeader: some View {
        HStack(alignment: .center) {
            Text("项目明细列表")
                .font(.headline)
                .foregroundStyle(carbonBlack)
           
            Spacer()
           
            // 归档入口 - 深色胶囊样式
            Button {
                navigationPath.append(NavigationTarget.archived)
            } label: {
                HStack(spacing: 4) {
                    Text("已办结")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(carbonBlack)
                .cornerRadius(20)
            }
           
            // 排序按钮 - 深色图标
            Menu {
                Picker("排序", selection: $sortOption) {
                    Label("按创建时间", systemImage: "calendar").tag(SortOption.dateDesc)
                    Label("按标的金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc)
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down.circle.fill")
                    .font(.title3)
                    .foregroundStyle(carbonBlack)
                    .padding(.leading, 8)
            }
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
    
    var caseList: some View {
        LazyVStack(spacing: 12) {
            ForEach(filteredCases) { c in
                NavigationLink(value: c) {
                    ProjectCardView(legalCase: c, isCard: false)
                        .background(Color(red: 0.97, green: 0.97, blue: 0.98))
                        .cornerRadius(12)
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
    
    // MARK: - 💉 真实数据注入 (10条超详细南京律师数据)
    private func injectRealisticData() {
        print("⚡️ 开始重置并注入10条南京真实律师数据...")
        do {
            try? modelContext.delete(model: InvoiceItem.self)
            try? modelContext.delete(model: FlowItem.self)
            try? modelContext.delete(model: Hearing.self)
            try? modelContext.delete(model: CaseAttachment.self)
            try? modelContext.delete(model: AttachmentFolder.self)
            let allCases = try modelContext.fetch(FetchDescriptor<LegalCase>())
            for c in allCases { modelContext.delete(c) }
            try modelContext.save()
        } catch { return }

        let calendar = Calendar.current; let now = Date()
        
        // 🚀 修复1：将参数名 'val' 改回 'value' 以匹配调用
        func addFlow(_ c: LegalCase, day: Int, name: String, type: ItemType, value: Double, note: String = "") {
            guard let d = calendar.date(byAdding: .day, value: day, to: now) else { return }
            let item = FlowItem(date: d, name: name, type: type, value: value, note: note); item.legalCase = c; modelContext.insert(item)
        }
        
        // 辅助：快速添加日程
        func addHear(_ c: LegalCase, day: Int, hour: Int, loc: String, type: EventType, sum: String, pinned: Bool = false) {
            guard let dDay = calendar.date(byAdding: .day, value: day, to: now), let d = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dDay) else { return }
            let h = Hearing(name: "\(c.name) \(type.rawValue)", date: d, location: loc, stage: .other, type: type, summary: sum, isPinned: pinned); h.legalCase = c; modelContext.insert(h)
        }

        // --- 案件 1: 劳动仲裁 (雨花台/软件谷) ---
        let c1 = LegalCase(name: "张某诉某科技公司违法辞退仲裁", createDate: calendar.date(byAdding: .month, value: -2, to: now)!, caseType: "仲裁", revenueCap: 8000, costLimit: 800)
        c1.caseNumber = "宁雨劳人仲案(2026) 302号"; modelContext.insert(c1)
        // 收入
        addFlow(c1, day: -58, name: "前期律师费", type: .income, value: 5000)
        // 成本 (>4种)
        addFlow(c1, day: -55, name: "地铁通勤(1号线)", type: .cost, value: 4, note: "往返天隆寺")
        addFlow(c1, day: -50, name: "材料打印费", type: .cost, value: 35, note: "证据册3套")
        addFlow(c1, day: -45, name: "工商局查档费", type: .cost, value: 20)
        addFlow(c1, day: -40, name: "顺丰同城急送", type: .cost, value: 18, note: "给客户寄材料")
        addFlow(c1, day: -2, name: "工作午餐", type: .cost, value: 28, note: "罗森便利店")
        // 时间 (>24h)
        addFlow(c1, day: -60, name: "客户首次面谈", type: .time, value: 2.5)
        addFlow(c1, day: -55, name: "整理证据材料", type: .time, value: 4.0)
        addFlow(c1, day: -50, name: "起草仲裁申请书", type: .time, value: 3.5)
        addFlow(c1, day: -40, name: "立案", type: .time, value: 3.0)
        addFlow(c1, day: -10, name: "庭前辅导", type: .time, value: 2.0)
        addFlow(c1, day: 2, name: "开庭", type: .time, value: 4.0) // Future
        addFlow(c1, day: -15, name: "检索类案", type: .time, value: 5.0)
        // 日程 (>5)
        // 🚀 修复2：将 .filing 改为 .other
        addHear(c1, day: -40, hour: 9, loc: "雨花台劳动仲裁委", type: .other, sum: "提交立案材料")
        addHear(c1, day: -20, hour: 14, loc: "律所会议室", type: .meeting, sum: "证据交换前沟通")
        addHear(c1, day: 2, hour: 9, loc: "仲裁委第二庭", type: .hearing, sum: "正式开庭审理", pinned: true)
        addHear(c1, day: 5, hour: 10, loc: "线上", type: .other, sum: "调解沟通")
        addHear(c1, day: 30, hour: 17, loc: "-", type: .deadline, sum: "举证期限届满")

        // --- 案件 2: 交通事故 (江宁) ---
        let c2 = LegalCase(name: "刘某交通事故人身损害赔偿", createDate: calendar.date(byAdding: .month, value: -3, to: now)!, caseType: "民事", revenueCap: 15000, costLimit: 2000)
        c2.caseNumber = "(2025) 苏0115 民初 1211号"; modelContext.insert(c2)
        addFlow(c2, day: -85, name: "启动资金", type: .income, value: 5000)
        // Cost
        addFlow(c2, day: -80, name: "滴滴出行", type: .cost, value: 65, note: "去江宁交警大队")
        addFlow(c2, day: -75, name: "医院调档复印", type: .cost, value: 50)
        addFlow(c2, day: -70, name: "邮寄立案", type: .cost, value: 12)
        addFlow(c2, day: -60, name: "鉴定费垫付", type: .cost, value: 2000)
        addFlow(c2, day: -30, name: "停车费", type: .cost, value: 15)
        // Time
        addFlow(c2, day: -85, name: "案情分析", type: .time, value: 3.0)
        addFlow(c2, day: -80, name: "调取事故认定书", type: .time, value: 4.0)
        addFlow(c2, day: -60, name: "陪同鉴定", type: .time, value: 5.0)
        addFlow(c2, day: -20, name: "起草起诉状", type: .time, value: 3.0)
        addFlow(c2, day: -5, name: "计算赔偿清单", type: .time, value: 4.0)
        addFlow(c2, day: 0, name: "庭前调解", type: .time, value: 2.0)
        addFlow(c2, day: -10, name: "整理医疗票据", type: .time, value: 3.0)
        // Schedule
        addHear(c2, day: -80, hour: 14, loc: "江宁交警大队", type: .other, sum: "调取事故认定书")
        addHear(c2, day: -60, hour: 9, loc: "司法鉴定所", type: .other, sum: "伤残等级鉴定")
        addHear(c2, day: -10, hour: 9, loc: "江宁开发区法院", type: .meeting, sum: "庭前谈话")
        addHear(c2, day: 7, hour: 14, loc: "江宁法院第五法庭", type: .hearing, sum: "一审开庭", pinned: true)
        addHear(c2, day: 20, hour: 9, loc: "律所", type: .meeting, sum: "判决书领取及分析")

        // --- 案件 3: 刑事辩护 (鼓楼) ---
        let c3 = LegalCase(name: "王某涉嫌帮助信息网络犯罪活动罪", createDate: calendar.date(byAdding: .day, value: -25, to: now)!, caseType: "刑事", revenueCap: 20000, costLimit: 1500)
        modelContext.insert(c3)
        addFlow(c3, day: -24, name: "全额律师费", type: .income, value: 20000)
        // Cost
        addFlow(c3, day: -23, name: "打车去看守所", type: .cost, value: 45)
        addFlow(c3, day: -23, name: "核酸检测(旧规)", type: .cost, value: 16) // 假设某些特殊要求
        addFlow(c3, day: -20, name: "给家属寄材料", type: .cost, value: 22)
        addFlow(c3, day: -15, name: "阅卷光盘刻录", type: .cost, value: 10)
        addFlow(c3, day: -10, name: "差旅住宿", type: .cost, value: 350, note: "家属在外地")
        // Time
        addFlow(c3, day: -23, name: "首次会见", type: .time, value: 6.0) // 含路途
        addFlow(c3, day: -18, name: "阅卷", type: .time, value: 8.0)
        addFlow(c3, day: -15, name: "撰写辩护意见", type: .time, value: 5.0)
        addFlow(c3, day: -10, name: "与检察官沟通", type: .time, value: 2.0)
        addFlow(c3, day: -5, name: "再次会见", type: .time, value: 4.0)
        // Schedule
        addHear(c3, day: -23, hour: 14, loc: "南京市第三看守所", type: .meeting, sum: "首次会见嫌疑人")
        addHear(c3, day: -15, hour: 9, loc: "鼓楼区检察院", type: .other, sum: "阅卷")
        addHear(c3, day: -10, hour: 10, loc: "检察院", type: .meeting, sum: "提交法律意见书")
        addHear(c3, day: 3, hour: 9, loc: "鼓楼法院", type: .hearing, sum: "开庭审理", pinned: true)
        addHear(c3, day: 30, hour: 17, loc: "-", type: .deadline, sum: "上诉期届满")

        // --- 案件 4: 装修合同纠纷 (秦淮) ---
        let c4 = LegalCase(name: "李某诉某装饰公司装修合同纠纷", createDate: calendar.date(byAdding: .day, value: -100, to: now)!, caseType: "民事", revenueCap: 12000, costLimit: 1000)
        c4.caseNumber = "(2025) 苏0104 民初 88号"; modelContext.insert(c4)
        addFlow(c4, day: -90, name: "首期费用", type: .income, value: 6000)
        // Cost
        addFlow(c4, day: -80, name: "现场勘验打车", type: .cost, value: 35)
        addFlow(c4, day: -70, name: "彩色照片打印", type: .cost, value: 60)
        addFlow(c4, day: -60, name: "保全保险费", type: .cost, value: 500)
        addFlow(c4, day: -50, name: "法院传票邮寄", type: .cost, value: 12)
        // Time
        addFlow(c4, day: -90, name: "合同审查", type: .time, value: 3.0)
        addFlow(c4, day: -80, name: "现场取证", type: .time, value: 4.0)
        addFlow(c4, day: -70, name: "起草起诉状", type: .time, value: 3.0)
        addFlow(c4, day: -60, name: "网上立案", type: .time, value: 1.0)
        addFlow(c4, day: -30, name: "庭审", type: .time, value: 3.0)
        addFlow(c4, day: -10, name: "代理词撰写", type: .time, value: 4.0)
        addFlow(c4, day: -5, name: "补充证据", type: .time, value: 2.0)
        addFlow(c4, day: 0, name: "结案归档", type: .time, value: 2.0)
        // Schedule
        addHear(c4, day: -80, hour: 10, loc: "客户新房", type: .other, sum: "现场取证")
        // 🚀 修复3：将 .filing 改为 .other
        addHear(c4, day: -60, hour: 9, loc: "秦淮法院", type: .other, sum: "提交立案")
        addHear(c4, day: -30, hour: 9, loc: "秦淮法院", type: .hearing, sum: "第一次开庭")
        addHear(c4, day: -10, hour: 14, loc: "线上", type: .meeting, sum: "与法官沟通调解")
        addHear(c4, day: 15, hour: 9, loc: "法院", type: .other, sum: "领取判决书")

        // --- 案件 5: 常年法律顾问 (新街口) ---
        let c5 = LegalCase(name: "南京某文化传媒公司2026常法", createDate: calendar.date(byAdding: .day, value: -10, to: now)!, caseType: "顾问", revenueCap: 30000, costLimit: 500)
        modelContext.insert(c5)
        addFlow(c5, day: -9, name: "顾问费(半年)", type: .income, value: 15000)
        // Cost
        addFlow(c5, day: -8, name: "合同装订封皮", type: .cost, value: 25)
        addFlow(c5, day: -5, name: "地铁通勤", type: .cost, value: 2)
        addFlow(c5, day: -5, name: "星巴克会议", type: .cost, value: 68)
        addFlow(c5, day: -2, name: "闪送文件", type: .cost, value: 16)
        // Time
        addFlow(c5, day: -9, name: "合同库梳理", type: .time, value: 6.0)
        addFlow(c5, day: -8, name: "劳动合同修订", type: .time, value: 3.0)
        addFlow(c5, day: -5, name: "上门值班", type: .time, value: 4.0)
        addFlow(c5, day: -3, name: "股权架构咨询", type: .time, value: 2.0)
        addFlow(c5, day: -1, name: "租赁合同审核", type: .time, value: 1.5)
        addFlow(c5, day: 0, name: "日常咨询", type: .time, value: 0.5)
        addFlow(c5, day: -2, name: "函件起草", type: .time, value: 1.5)
        addFlow(c5, day: -4, name: "培训PPT制作", type: .time, value: 4.0)
        // Schedule
        addHear(c5, day: -5, hour: 14, loc: "新街口得基广场", type: .meeting, sum: "管理层会议")
        addHear(c5, day: 10, hour: 14, loc: "客户公司", type: .other, sum: "全员法律培训")
        addHear(c5, day: 30, hour: 9, loc: "-", type: .deadline, sum: "月度服务报告")
        addHear(c5, day: 60, hour: 9, loc: "-", type: .deadline, sum: "季度合同库更新")
        addHear(c5, day: 90, hour: 9, loc: "客户公司", type: .meeting, sum: "季度复盘")

        // 6-10. 批量生成真实数据
        let templates = [
            ("张三离婚纠纷", "民事", "玄武区法院", 10000.0),
            ("某公司买卖合同违约", "民事", "浦口区法院", 18000.0),
            ("李四民间借贷追偿", "民事", "栖霞区法院", 8000.0),
            ("王五故意伤害案", "刑事", "建邺区法院", 25000.0),
            ("某图片侵权批量维权", "知识产权", "南京中院", 50000.0)
        ]
        
        for (i, t) in templates.enumerated() {
            let c = LegalCase(name: t.0, createDate: calendar.date(byAdding: .day, value: -120 + i*10, to: now)!, caseType: t.1, revenueCap: t.3, costLimit: 1000)
            modelContext.insert(c)
            addFlow(c, day: -100, name: "律师费", type: .income, value: t.3 * 0.5)
            // 4种成本
            addFlow(c, day: -90, name: "交通费", type: .cost, value: Double(20 + i*5))
            addFlow(c, day: -80, name: "打印费", type: .cost, value: 30)
            addFlow(c, day: -70, name: "邮寄费", type: .cost, value: 12)
            addFlow(c, day: -60, name: "查档费", type: .cost, value: 50)
            // 凑足时间
            for j in 1...8 { addFlow(c, day: -100 + j*10, name: "案头工作-\(j)", type: .time, value: 3.5) }
            // 5日程
            // 🚀 修复4：将 .filing 改为 .other
            addHear(c, day: -90, hour: 9, loc: t.2, type: .other, sum: "立案")
            addHear(c, day: -60, hour: 14, loc: t.2, type: .hearing, sum: "第一次开庭")
            addHear(c, day: -30, hour: 9, loc: "律所", type: .meeting, sum: "案情沟通")
            addHear(c, day: 5 + i, hour: 10, loc: "线上", type: .other, sum: "调解沟通")
            addHear(c, day: 30, hour: 17, loc: "-", type: .deadline, sum: "举证期限")
        }

        try? modelContext.save()
    }
}

// MARK: - 空状态视图
struct EmptyStateView: View {
    @Binding var showAddSheet: Bool
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 40))
                .foregroundStyle(.gray.opacity(0.3))
            VStack(spacing: 6) {
                Text("暂无进行中案件")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("立即新增") {
                    showAddSheet = true
                }
                .font(.caption)
                .foregroundStyle(.blue)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

// MARK: - 基础组件 (ProjectCardView 保持不变)
// 确保下方组件已包含，若在其他文件中可移除重复定义

// 为了完整性，这里补充上 ProjectCardView 的代码
struct ProjectCardView: View {
    let legalCase: LegalCase
    var isCard: Bool = true
    
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    var upcomingEvents: [Hearing] {
        let now = Date()
        let calendar = Calendar.current
        return legalCase.hearings
            .filter { $0.date >= now || calendar.isDateInToday($0.date) }
            .sorted { $0.date < $1.date }
    }
    
    func getCaseTypeIcon(_ type: String) -> String {
        if type.contains("民事") { return "person.2.fill" }
        if type.contains("刑事") { return "hammer.fill" }
        if type.contains("顾问") { return "building.columns.fill" }
        if type.contains("仲裁") { return "checkmark.seal.fill" }
        return "briefcase.fill"
    }
    
    func getTimeRemaining(_ date: Date) -> String {
        let calendar = Calendar.current
        let now = Date()
        
        if calendar.isDateInToday(date) {
            let hours = calendar.dateComponents([.hour], from: now, to: date).hour ?? 0
            if hours > 0 { return "剩 \(hours) 小时" }
            return "即将/进行中"
        } else {
            let startOfNow = calendar.startOfDay(for: now)
            let startOfDate = calendar.startOfDay(for: date)
            let days = calendar.dateComponents([.day], from: startOfNow, to: startOfDate).day ?? 0
            return "剩 \(days) 天"
        }
    }
    
    func getOpacity(for index: Int) -> Double {
        return max(0.04, 0.12 - (Double(index) * 0.02))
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
                    ForEach(Array(upcomingEvents.enumerated()), id: \.element.id) { index, event in
                        HStack(spacing: 8) {
                            Image(systemName: getCaseTypeIcon(legalCase.caseType))
                                .font(.system(size: 10))
                                .foregroundStyle(.red)
                                .opacity(0.8)
                            Text(event.name.isEmpty ? event.type.rawValue : event.name)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                                .lineLimit(1)
                            Spacer()
                            Text(getTimeRemaining(event.date))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.red)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(getOpacity(for: index)))
                        .cornerRadius(6)
                    }
                }
                .padding(.vertical, 4)
            }
            
            if !legalCase.items.isEmpty {
                Divider().opacity(0.5)
                VStack(alignment: .leading, spacing: 4) {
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

// MARK: - 概览卡片 (已融合提成配置)
private struct ProjectOverviewCard: View {
    let cases: [LegalCase]
    let title: String
    let commissionRate: Double
    let onConfigCommission: () -> Void
    
    var totalCap: Double { cases.reduce(0) { $0 + $1.revenueCap } }
    var totalIncome: Double { cases.reduce(0) { $0 + $1.totalIncome } }
    var totalPending: Double { totalCap - totalIncome }
    var count: Int { cases.count }
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text(title).font(.headline).bold().foregroundStyle(.black)
                Spacer()
                
                // 🔥 修改后的大按钮
                Button(action: onConfigCommission) {
                    HStack(spacing: 4) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 14))
                        Text("律所案件抽成：\(Int(commissionRate * 100))%")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.8))
                    .clipShape(Capsule())
                }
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
