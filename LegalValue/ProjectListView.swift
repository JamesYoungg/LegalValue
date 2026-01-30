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
    // 首页只显示未归档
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
                            
                            // MARK: - 2. 核心概览
                            if searchText.isEmpty && !isSearchFocused {
                                ProjectOverviewCard(
                                    cases: activeCases,
                                    title: "工作台概览",
                                    commissionRate: commissionRate,
                                    onConfigCommission: { showCommissionSheet = true }
                                )
                                .padding(.horizontal)
                                .transition(.move(edge: .top).combined(with: .opacity))
                                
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
                if target == .archived { ArchivedListView() } // 需确保 ArchivedListView 存在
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
    
    var limitProgressBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("免费体验额度", systemImage: "info.circle").font(.caption2).bold().foregroundStyle(.secondary)
                Spacer()
                Text("\(totalCases.count) / 5").font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
            }
            ProgressView(value: min(Double(totalCases.count), 5.0), total: 5.0)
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
    
    // MARK: - 💉 真实数据注入 (5 Active + 5 Archived)
    // MARK: - 💉 真实数据注入 (修复卡死崩溃版)
    private func injectRealisticData() {
        print("⚡️ 开始重置并注入数据...")
        
        // 1. 放在 Task 中执行，避免阻塞主线程动画
        Task { @MainActor in
            do {
                // MARK: - 第一步：彻底清空数据
                // 🔥 修复：SwiftData 批量删除在有关系约束时会失败
                // 改为手动逐个删除，确保级联删除正确执行
                modelContext.autosaveEnabled = false
                
                // 获取所有 LegalCase 并逐个删除（会自动级联删除关联对象）
                let fetchDescriptor = FetchDescriptor<LegalCase>()
                if let allCases = try? modelContext.fetch(fetchDescriptor) {
                    for legalCase in allCases {
                        modelContext.delete(legalCase)
                    }
                }
                
                // 清理可能的孤立对象
                let invoiceDescriptor = FetchDescriptor<InvoiceItem>()
                if let allInvoices = try? modelContext.fetch(invoiceDescriptor) {
                    for invoice in allInvoices {
                        modelContext.delete(invoice)
                    }
                }
                
                // 🔥 关键点：立即保存！让 UI 感知到数据已清空，停止渲染旧对象
                try modelContext.save()
                print("✅ 旧数据已清除")
                
            } catch {
                print("❌ 清除失败: \(error)")
            }
            
            // MARK: - 第二步：重新生成数据
            // 这里不需要 try-catch 包裹所有逻辑，分步执行更安全
            let calendar = Calendar.current
            let now = Date()
            
            // 辅助函数 (保持不变)
            @MainActor
            func addFlow(_ c: LegalCase, day: Int, name: String, type: ItemType, value: Double, note: String = "") {
                guard let d = calendar.date(byAdding: .day, value: day, to: now) else { return }
                let item = FlowItem(date: d, name: name, type: type, value: value, note: note)
                item.legalCase = c
                modelContext.insert(item)
            }
            
            @MainActor
            func addHear(_ c: LegalCase, day: Int, hour: Int, loc: String, type: EventType, sum: String, pinned: Bool = false) {
                guard let dDay = calendar.date(byAdding: .day, value: day, to: now),
                      let d = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dDay) else { return }
                
                let h = Hearing(name: "\(c.name) \(type.rawValue)", date: d, location: loc, stage: .other, type: type, summary: sum, isPinned: pinned)
                h.legalCase = c
                modelContext.insert(h)
            }
            
            // ... (以下是你的 10 条数据生成逻辑，完全保持原样，直接粘贴即可) ...
            
            // --- 1. 劳动仲裁 (雨花台) Active ---
            let c1 = LegalCase(name: "张某诉某科技公司违法辞退仲裁", createDate: calendar.date(byAdding: .month, value: -2, to: now)!, caseType: "仲裁", revenueCap: 8000, costLimit: 800)
            c1.caseNumber = "宁雨劳人仲案(2026) 302号"; modelContext.insert(c1)
            addFlow(c1, day: -58, name: "前期律师费", type: .income, value: 5000)
            addFlow(c1, day: -55, name: "地铁通勤(1号线)", type: .cost, value: 4, note: "往返天隆寺")
            addFlow(c1, day: -50, name: "材料打印费", type: .cost, value: 35)
            addFlow(c1, day: -45, name: "工商局查档", type: .cost, value: 20)
            addFlow(c1, day: -40, name: "顺丰同城急送", type: .cost, value: 18)
            addFlow(c1, day: -2, name: "工作午餐", type: .cost, value: 28, note: "罗森便利店")
            for i in 1...6 { addFlow(c1, day: -60 + i*5, name: "案头工作-\(i)", type: .time, value: 3.0) }
            addHear(c1, day: -40, hour: 9, loc: "雨花台劳动仲裁委", type: .other, sum: "提交立案材料")
            addHear(c1, day: -20, hour: 14, loc: "律所会议室", type: .meeting, sum: "证据交换前沟通")
            addHear(c1, day: 2, hour: 9, loc: "仲裁委第二庭", type: .hearing, sum: "正式开庭审理", pinned: true)
            addHear(c1, day: 5, hour: 10, loc: "线上", type: .other, sum: "调解沟通")
            addHear(c1, day: 30, hour: 17, loc: "-", type: .deadline, sum: "举证期限届满")
            
            // --- 2. 交通事故 (江宁) Active ---
            let c2 = LegalCase(name: "刘某交通事故人身损害赔偿", createDate: calendar.date(byAdding: .month, value: -3, to: now)!, caseType: "民事", revenueCap: 15000, costLimit: 2000)
            c2.caseNumber = "(2025) 苏0115 民初 1211号"; modelContext.insert(c2)
            addFlow(c2, day: -85, name: "启动资金", type: .income, value: 5000)
            addFlow(c2, day: -80, name: "滴滴出行", type: .cost, value: 65, note: "去江宁交警大队")
            addFlow(c2, day: -75, name: "医院调档复印", type: .cost, value: 50)
            addFlow(c2, day: -70, name: "邮寄立案", type: .cost, value: 12)
            addFlow(c2, day: -60, name: "鉴定费垫付", type: .cost, value: 2000)
            addFlow(c2, day: -30, name: "停车费", type: .cost, value: 15)
            for i in 1...7 { addFlow(c2, day: -85 + i*5, name: "准备工作-\(i)", type: .time, value: 4.0) }
            addHear(c2, day: -80, hour: 14, loc: "江宁交警大队", type: .other, sum: "调取事故认定书")
            addHear(c2, day: -60, hour: 9, loc: "司法鉴定所", type: .other, sum: "伤残等级鉴定")
            addHear(c2, day: -10, hour: 9, loc: "江宁开发区法院", type: .meeting, sum: "庭前谈话")
            addHear(c2, day: 7, hour: 14, loc: "江宁法院第五法庭", type: .hearing, sum: "一审开庭", pinned: true)
            addHear(c2, day: 20, hour: 9, loc: "律所", type: .meeting, sum: "判决书领取及分析")
            
            // --- 3. 刑事辩护 (鼓楼) Active ---
            let c3 = LegalCase(name: "王某涉嫌帮信罪辩护", createDate: calendar.date(byAdding: .day, value: -25, to: now)!, caseType: "刑事", revenueCap: 20000, costLimit: 1500)
            modelContext.insert(c3)
            addFlow(c3, day: -24, name: "全额律师费", type: .income, value: 20000)
            addFlow(c3, day: -23, name: "打车去看守所", type: .cost, value: 45)
            addFlow(c3, day: -23, name: "打印阅卷笔录", type: .cost, value: 16)
            addFlow(c3, day: -20, name: "给家属寄信", type: .cost, value: 22)
            addFlow(c3, day: -15, name: "阅卷光盘刻录", type: .cost, value: 10)
            addFlow(c3, day: -10, name: "差旅住宿", type: .cost, value: 350)
            for i in 1...6 { addFlow(c3, day: -24 + i*2, name: "阅卷会见-\(i)", type: .time, value: 5.0) }
            addHear(c3, day: -23, hour: 14, loc: "南京市第三看守所", type: .meeting, sum: "首次会见嫌疑人")
            addHear(c3, day: -15, hour: 9, loc: "鼓楼区检察院", type: .other, sum: "阅卷")
            addHear(c3, day: -10, hour: 10, loc: "检察院", type: .meeting, sum: "提交法律意见书")
            addHear(c3, day: 3, hour: 9, loc: "鼓楼法院", type: .hearing, sum: "开庭审理", pinned: true)
            addHear(c3, day: 30, hour: 17, loc: "-", type: .deadline, sum: "上诉期届满")
            
            // --- 4. 离婚纠纷 (玄武) Active ---
            let c4 = LegalCase(name: "陈某离婚纠纷", createDate: calendar.date(byAdding: .month, value: -1, to: now)!, caseType: "民事", revenueCap: 12000, costLimit: 1000)
            modelContext.insert(c4)
            addFlow(c4, day: -25, name: "首期费用", type: .income, value: 6000)
            addFlow(c4, day: -20, name: "现场勘验打车", type: .cost, value: 35)
            addFlow(c4, day: -15, name: "彩色照片打印", type: .cost, value: 60)
            addFlow(c4, day: -10, name: "保全保险费", type: .cost, value: 500)
            addFlow(c4, day: -5, name: "法院传票邮寄", type: .cost, value: 12)
            for i in 1...8 { addFlow(c4, day: -25 + i*2, name: "文书起草-\(i)", type: .time, value: 3.0) }
            addHear(c4, day: -20, hour: 10, loc: "客户家", type: .other, sum: "现场取证")
            addHear(c4, day: -15, hour: 9, loc: "玄武法院", type: .other, sum: "提交立案")
            addHear(c4, day: -5, hour: 9, loc: "玄武法院", type: .hearing, sum: "第一次开庭")
            addHear(c4, day: 10, hour: 14, loc: "线上", type: .meeting, sum: "与法官沟通调解")
            addHear(c4, day: 30, hour: 9, loc: "法院", type: .other, sum: "领取判决书")
            
            // --- 5. 常年顾问 (新街口) Active ---
            let c5 = LegalCase(name: "某文化传媒公司2026常法", createDate: calendar.date(byAdding: .day, value: -10, to: now)!, caseType: "顾问", revenueCap: 30000, costLimit: 500)
            modelContext.insert(c5)
            addFlow(c5, day: -9, name: "顾问费(半年)", type: .income, value: 15000)
            addFlow(c5, day: -8, name: "合同装订封皮", type: .cost, value: 25)
            addFlow(c5, day: -5, name: "地铁通勤", type: .cost, value: 2)
            addFlow(c5, day: -5, name: "星巴克会议", type: .cost, value: 68)
            addFlow(c5, day: -2, name: "闪送文件", type: .cost, value: 16)
            for i in 1...8 { addFlow(c5, day: -9 + i, name: "合同审改-\(i)", type: .time, value: 3.5) }
            addHear(c5, day: -5, hour: 14, loc: "新街口得基广场", type: .meeting, sum: "管理层会议")
            addHear(c5, day: 10, hour: 14, loc: "客户公司", type: .other, sum: "全员法律培训")
            addHear(c5, day: 30, hour: 9, loc: "-", type: .deadline, sum: "月度服务报告")
            addHear(c5, day: 60, hour: 9, loc: "-", type: .deadline, sum: "季度合同库更新")
            addHear(c5, day: 90, hour: 9, loc: "客户公司", type: .meeting, sum: "季度复盘")
            
            // --- 6. 建设工程 (秦淮) Archived ---
            let c6 = LegalCase(name: "某建筑公司工程款纠纷", createDate: calendar.date(byAdding: .month, value: -14, to: now)!, caseType: "民事", revenueCap: 50000, costLimit: 5000, isArchived: true)
            modelContext.insert(c6)
            addFlow(c6, day: -400, name: "律师费", type: .income, value: 50000)
            addFlow(c6, day: -300, name: "差旅", type: .cost, value: 2000); addFlow(c6, day: -200, name: "保全", type: .cost, value: 5000)
            addFlow(c6, day: -100, name: "复印", type: .cost, value: 200); addFlow(c6, day: -50, name: "快递", type: .cost, value: 50)
            for i in 1...10 { addFlow(c6, day: -400 + i*30, name: "办案工时-\(i)", type: .time, value: 5.0) }
            addHear(c6, day: -350, hour: 9, loc: "秦淮法院", type: .hearing, sum: "一审")
            addHear(c6, day: -300, hour: 9, loc: "南京中院", type: .hearing, sum: "二审")
            addHear(c6, day: -200, hour: 10, loc: "律所", type: .meeting, sum: "结案沟通")
            addHear(c6, day: -150, hour: 9, loc: "法院", type: .other, sum: "领判决")
            addHear(c6, day: -100, hour: 9, loc: "律所", type: .other, sum: "归档")
            
            // --- 7. 民间借贷 (浦口) Archived ---
            let c7 = LegalCase(name: "李四民间借贷追偿", createDate: calendar.date(byAdding: .month, value: -8, to: now)!, caseType: "民事", revenueCap: 8000, costLimit: 500, isArchived: true)
            modelContext.insert(c7)
            addFlow(c7, day: -230, name: "律师费", type: .income, value: 8000)
            addFlow(c7, day: -220, name: "交通", type: .cost, value: 50); addFlow(c7, day: -210, name: "打印", type: .cost, value: 20)
            addFlow(c7, day: -200, name: "公告费", type: .cost, value: 300); addFlow(c7, day: -180, name: "快递", type: .cost, value: 15)
            for i in 1...8 { addFlow(c7, day: -230 + i*10, name: "起诉准备-\(i)", type: .time, value: 3.0) }
            addHear(c7, day: -220, hour: 9, loc: "浦口法院", type: .other, sum: "立案")
            addHear(c7, day: -190, hour: 9, loc: "浦口法院", type: .hearing, sum: "开庭")
            addHear(c7, day: -150, hour: 10, loc: "执行局", type: .meeting, sum: "执行谈话")
            addHear(c7, day: -120, hour: 9, loc: "律所", type: .other, sum: "回款确认")
            addHear(c7, day: -100, hour: 9, loc: "档案室", type: .other, sum: "归档")
            
            // --- 8. 知识产权 (中院) Archived ---
            let c8 = LegalCase(name: "某图片侵权批量维权", createDate: calendar.date(byAdding: .month, value: -12, to: now)!, caseType: "民事", revenueCap: 45000, costLimit: 3000, isArchived: true)
            modelContext.insert(c8)
            addFlow(c8, day: -350, name: "风险代理费", type: .income, value: 45000)
            addFlow(c8, day: -340, name: "公证费", type: .cost, value: 2000); addFlow(c8, day: -330, name: "购买样图", type: .cost, value: 500)
            addFlow(c8, day: -320, name: "打印", type: .cost, value: 100); addFlow(c8, day: -300, name: "交通", type: .cost, value: 200)
            for i in 1...12 { addFlow(c8, day: -350 + i*20, name: "取证-\(i)", type: .time, value: 4.0) }
            addHear(c8, day: -330, hour: 14, loc: "公证处", type: .other, sum: "取证公证")
            addHear(c8, day: -300, hour: 9, loc: "南京中院", type: .other, sum: "立案")
            addHear(c8, day: -250, hour: 9, loc: "南京中院", type: .hearing, sum: "开庭")
            addHear(c8, day: -200, hour: 14, loc: "线上", type: .meeting, sum: "调解")
            addHear(c8, day: -150, hour: 9, loc: "-", type: .deadline, sum: "结案")
            
            // --- 9. 商铺租赁 (栖霞) Archived ---
            let c9 = LegalCase(name: "仙林某商铺租赁合同纠纷", createDate: calendar.date(byAdding: .month, value: -6, to: now)!, caseType: "民事", revenueCap: 15000, costLimit: 1000, isArchived: true)
            modelContext.insert(c9)
            addFlow(c9, day: -170, name: "律师费", type: .income, value: 15000)
            addFlow(c9, day: -160, name: "打车", type: .cost, value: 40); addFlow(c9, day: -150, name: "打印", type: .cost, value: 30)
            addFlow(c9, day: -140, name: "快递", type: .cost, value: 15); addFlow(c9, day: -130, name: "餐费", type: .cost, value: 50)
            for i in 1...9 { addFlow(c9, day: -170 + i*15, name: "工作-\(i)", type: .time, value: 3.0) }
            addHear(c9, day: -160, hour: 10, loc: "现场", type: .other, sum: "查看场地")
            addHear(c9, day: -140, hour: 9, loc: "栖霞法院", type: .other, sum: "立案")
            addHear(c9, day: -100, hour: 9, loc: "栖霞法院", type: .hearing, sum: "开庭")
            addHear(c9, day: -50, hour: 14, loc: "律所", type: .meeting, sum: "收到判决")
            addHear(c9, day: -10, hour: 9, loc: "档案室", type: .other, sum: "归档")
            
            // --- 10. 遗产继承 (建邺) Archived ---
            let c10 = LegalCase(name: "王某遗产继承纠纷", createDate: calendar.date(byAdding: .month, value: -10, to: now)!, caseType: "民事", revenueCap: 30000, costLimit: 2000, isArchived: true)
            modelContext.insert(c10)
            addFlow(c10, day: -290, name: "律师费", type: .income, value: 30000)
            addFlow(c10, day: -280, name: "调档", type: .cost, value: 100); addFlow(c10, day: -270, name: "交通", type: .cost, value: 80)
            addFlow(c10, day: -260, name: "打印", type: .cost, value: 50); addFlow(c10, day: -250, name: "公证费", type: .cost, value: 1000)
            for i in 1...10 { addFlow(c10, day: -290 + i*25, name: "沟通-\(i)", type: .time, value: 4.5) }
            addHear(c10, day: -280, hour: 9, loc: "派出所", type: .other, sum: "调户籍")
            addHear(c10, day: -250, hour: 14, loc: "不动产中心", type: .other, sum: "查房产")
            addHear(c10, day: -200, hour: 9, loc: "建邺法院", type: .hearing, sum: "开庭")
            addHear(c10, day: -150, hour: 10, loc: "律所", type: .meeting, sum: "家庭会议")
            addHear(c10, day: -100, hour: 9, loc: "-", type: .other, sum: "结案")
            
            // 恢复自动保存
            modelContext.autosaveEnabled = true
            try? modelContext.save()
            print("✅ 注入完成")
        }
    }
}

// MARK: - 空状态视图
struct EmptyStateView: View {
    @Binding var showAddSheet: Bool
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.magnifyingglass").font(.system(size: 40)).foregroundStyle(.gray.opacity(0.3))
            VStack(spacing: 6) {
                Text("暂无进行中案件").font(.subheadline).foregroundStyle(.secondary)
                Button("立即新增") { showAddSheet = true }.font(.caption).foregroundStyle(.blue)
            }
        }.frame(maxWidth: .infinity).padding(.top, 60)
    }
}

// MARK: - 基础组件
struct ProjectCardView: View {
    let legalCase: LegalCase
    var isCard: Bool = true
    
    var upcomingEvents: [Hearing] {
        let now = Date(); let calendar = Calendar.current
        return legalCase.hearings.filter { $0.date >= now || calendar.isDateInToday($0.date) }.sorted { $0.date < $1.date }
    }
    
    func getCaseTypeIcon(_ type: String) -> String {
        if type.contains("民事") { return "person.2.fill" }
        if type.contains("刑事") { return "hammer.fill" }
        if type.contains("顾问") { return "building.columns.fill" }
        if type.contains("仲裁") { return "checkmark.seal.fill" }
        return "briefcase.fill"
    }
    
    func getTimeRemaining(_ date: Date) -> String {
        let calendar = Calendar.current; let now = Date()
        if calendar.isDateInToday(date) {
            let hours = calendar.dateComponents([.hour], from: now, to: date).hour ?? 0
            return hours > 0 ? "剩 \(hours) 小时" : "即将/进行中"
        } else {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
            return "剩 \(days) 天"
        }
    }
    
    func getOpacity(for index: Int) -> Double { max(0.04, 0.12 - (Double(index) * 0.02)) }
    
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
                            Image(systemName: getCaseTypeIcon(legalCase.caseType)).font(.system(size: 10)).foregroundStyle(.red).opacity(0.8)
                            Text(event.name.isEmpty ? event.type.rawValue : event.name).font(.system(size: 11, weight: .bold)).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)).lineLimit(1)
                            Spacer()
                            Text(getTimeRemaining(event.date)).font(.system(size: 10, weight: .bold, design: .rounded)).foregroundStyle(.red)
                        }.padding(.horizontal, 10).padding(.vertical, 6).background(Color.red.opacity(getOpacity(for: index))).cornerRadius(6)
                    }
                }.padding(.vertical, 4)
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
    func getValueStr(_ item: FlowItem) -> String { switch item.type { case .time: return "\(item.value)h"; case .cost: return "-¥\(Int(item.value))"; case .income: return "+¥\(Int(item.value))" } }
    func tagColor(for type: String) -> Color { if type.contains("民事") { return .blue }; if type.contains("刑事") { return .orange }; if type.contains("顾问") { return .purple }; return .gray }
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

// MARK: - 概览卡片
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
                        Image(systemName: "gearshape.fill").font(.system(size: 14))
                        Text("律所案件抽成：\(Int(commissionRate * 100))%").font(.system(size: 14, weight: .medium, design: .rounded))
                    }
                    .foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 8).background(Color.black.opacity(0.8)).clipShape(Capsule())
                }
            }
            VStack(spacing: 12) {
                ProjectStatCard(title: "当前预计创收总额", value: "¥\(Int(totalCap).formatted())", icon: "chart.bar.fill", color: .black, isFullWidth: true, trailingText: "进行中案件: \(count)")
                HStack(spacing: 12) {
                    ProjectStatCard(title: "已收律师费", value: "¥\(Int(totalIncome).formatted())", icon: "checkmark.circle.fill", color: .red, isFullWidth: false)
                    ProjectStatCard(title: "待收尾款", value: "¥\(Int(totalPending).formatted())", icon: "clock.arrow.circlepath", color: Color(hex: "1B4D3E"), isFullWidth: false)
                }
            }
        }.padding(20).background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 5)
    }
}

private struct ProjectStatCard: View {
    let title: String; let value: String; let icon: String; let color: Color; var isFullWidth: Bool; var trailingText: String? = nil
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon).font(.caption2).padding(5).background(isFullWidth ? .white.opacity(0.2) : color.opacity(0.1)).clipShape(Circle()).foregroundStyle(isFullWidth ? .white : color)
                    Text(title).font(.caption).fontWeight(.medium).foregroundStyle(isFullWidth ? .white.opacity(0.9) : .secondary)
                }
                Text(value).font(isFullWidth ? .title3 : .headline).fontWeight(.bold).foregroundStyle(isFullWidth ? .white : color).minimumScaleFactor(0.5).lineLimit(1)
            }
            Spacer()
            if let text = trailingText { Text(text).font(.caption).fontWeight(.medium).foregroundStyle(isFullWidth ? .white.opacity(0.8) : .secondary) }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading).background(isFullWidth ? color : color.opacity(0.03)).cornerRadius(12).overlay(RoundedRectangle(cornerRadius: 12).stroke(isFullWidth ? Color.clear : Color.gray.opacity(0.1), lineWidth: 1))
    }
}
