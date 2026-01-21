import SwiftUI
import SwiftData

enum SortOption { case dateDesc, moneyDesc }

struct ProjectListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<LegalCase> { !$0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var activeCases: [LegalCase]
    
    @State private var showAddSheet = false
    @State private var searchText = ""
    @State private var sortOption: SortOption = .dateDesc
    @State private var showArchivedList = false
    @AppStorage("isVIPUser") private var isVIPUser = false
    @State private var showDeleteAlert = false
    @State private var caseToDelete: LegalCase?
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.95, green: 0.95, blue: 0.95).ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        AdvancedDashboardView(cases: activeCases, isVIP: isVIPUser).padding(.top, 10)
                        HStack {
                            Text("进行中 (\(filteredCases.count))").font(.headline).foregroundStyle(.secondary)
                            Spacer()
                            Menu { Picker("排序", selection: $sortOption) { Label("按时间", systemImage: "calendar").tag(SortOption.dateDesc); Label("按金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc) } } label: { Image(systemName: "arrow.up.arrow.down.circle").foregroundStyle(.black) }
                            Button { showArchivedList = true } label: { Image(systemName: "archivebox").foregroundStyle(.black) }
                        }.padding(.horizontal)
                        LazyVStack(spacing: 16) {
                            ForEach(filteredCases) { c in
                                NavigationLink { ReceiptView(legalCase: c) } label: { ProjectCardView(legalCase: c) }
                                .contextMenu { Button(role: .destructive) { caseToDelete = c; showDeleteAlert = true } label: { Label("删除工作", systemImage: "trash") } }
                            }
                        }.padding(.horizontal).padding(.bottom, 80)
                    }
                }
            }
            .navigationTitle("工作台").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "搜索工作...")
            .navigationDestination(isPresented: $showArchivedList) { ArchivedListView() }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button { injectRealisticData() } label: { Image(systemName: "ladybug.fill").foregroundStyle(.purple) } }
                ToolbarItem(placement: .primaryAction) { Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(.black) } }
            }
            .sheet(isPresented: $showAddSheet) { AddWorkSheet() }
            .alert("确认删除？", isPresented: $showDeleteAlert) {
                Button("删除", role: .destructive) { if let c = caseToDelete { modelContext.delete(c) } }
                Button("取消", role: .cancel) {}
            } message: { Text("删除后无法恢复，且该工作下的所有记录都会被清除。") }
        }
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.contains(searchText) }
        return list.sorted { sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap }
    }
    
    // MARK: - 🧪 真实生活模拟数据 V5.0 (全场景覆盖版)
    private func injectRealisticData() {
        do {
            try modelContext.delete(model: LegalCase.self)
            try modelContext.delete(model: FlowItem.self)
        } catch { print("清理失败: \(error)") }
        modelContext.autosaveEnabled = false
        
        // ================= 归档区 (历史战绩) =================
        
        // 1. [S级-零成本] 完美的法律顾问
        createCase(name: "星河科技2025年度常法", type: "顾问", monthsAgo: 13, revenue: 150_000, costLimit: 2_000, archived: true, note: "客户配合度极高，主要通过线上沟通，零差旅，利润率极高。") { c in
            addFlow(c, .income, 150000, "全额汇款", "一次性付清", daysAgo: 380)
            addFlow(c, .time, 15.0, "起草", "期权激励计划", daysAgo: 300)
            addFlow(c, .time, 5.0, "沟通", "线上高管会议", daysAgo: 250)
            addFlow(c, .time, 8.0, "阅卷", "审核采购合同包", daysAgo: 200)
            // 无任何硬性支出
        }
        
        // 2. [A级-低成本] 短平快的尽调
        createCase(name: "蓝鲸资本A轮融资尽调", type: "尽调", monthsAgo: 8, revenue: 80_000, costLimit: 5_000, archived: true, note: "项目地就在本市，只需打车，效率很高。") { c in
            addFlow(c, .income, 40000, "定金", "", daysAgo: 240)
            addFlow(c, .time, 20.0, "会见", "现场访谈高管", daysAgo: 235)
            addFlow(c, .cost, 200, "餐饮", "工作午餐", daysAgo: 235)
            addFlow(c, .cost, 150, "查档费", "工商调档", daysAgo: 230)
            addFlow(c, .time, 30.0, "起草", "撰写尽调报告", daysAgo: 220)
            addFlow(c, .income, 40000, "尾款", "报告交付即付", daysAgo: 210)
        }
        
        // 3. [B级-中规中矩] 普通民事诉讼
        createCase(name: "张某诉李某房屋买卖纠纷", type: "民事", monthsAgo: 10, revenue: 50_000, costLimit: 3_000, archived: true, note: "常规案件，经历了一审和二审，成本控制尚可。") { c in
            addFlow(c, .income, 25000, "首笔汇款", "", daysAgo: 300)
            addFlow(c, .time, 5.0, "起草", "起诉状", daysAgo: 290)
            addFlow(c, .cost, 50, "快递费", "寄送立案材料", daysAgo: 285)
            addFlow(c, .time, 8.0, "开庭", "一审开庭", daysAgo: 200)
            addFlow(c, .cost, 200, "餐饮", "庭后简餐", daysAgo: 200)
            addFlow(c, .income, 25000, "尾款", "二审判决后", daysAgo: 60)
        }
        
        // 4. [C级-严重超支] 亏损的刑事案
        createCase(name: "陈某涉嫌跨国电信诈骗", type: "刑事", monthsAgo: 12, revenue: 60_000, costLimit: 10_000, archived: true, note: "当事人羁押在边境城市，且家属要求每周会见，差旅费严重超支，实际亏损。") { c in
            addFlow(c, .income, 60000, "全额汇款", "家属已付", daysAgo: 360)
            for i in 1...8 {
                addFlow(c, .cost, 2500, "差旅费", "第\(i)次往返机票+住宿", daysAgo: 350 - (i * 30))
                addFlow(c, .time, 12.0, "路途", "转机+大巴", daysAgo: 350 - (i * 30))
                addFlow(c, .time, 2.0, "会见", "看守所排队", daysAgo: 350 - (i * 30))
            }
            addFlow(c, .cost, 5000, "招待", "必要的当地协调", daysAgo: 100)
        }
        
        // 5. [B级-成本略高] 复杂的劳动仲裁
        createCase(name: "王五诉科技公司劳动仲裁", type: "民事", monthsAgo: 6, revenue: 20_000, costLimit: 1_000, archived: true, note: "标的额不大，但证据极其繁杂，打印费惊人。") { c in
            addFlow(c, .income, 20000, "全额汇款", "", daysAgo: 180)
            addFlow(c, .time, 10.0, "阅卷", "梳理3年打卡记录", daysAgo: 170)
            addFlow(c, .cost, 800, "打印费", "五套证据材料", daysAgo: 160)
            addFlow(c, .time, 4.0, "开庭", "仲裁庭激辩", daysAgo: 150)
        }
        
        // ================= 进行中 (时间 > 2025.8) =================
        
        // 1. [刚开始-回款0%] 意向明确的刑事案
        createCase(name: "赵六涉嫌职务侵占罪", type: "刑事", monthsAgo: 0, revenue: 100_000, costLimit: 10_000, archived: false, note: "刚签委托书，正在申请取保候审，家属正在筹钱。") { c in
            addFlow(c, .time, 3.0, "沟通", "家属初次咨询", daysAgo: 2)
            addFlow(c, .time, 4.0, "会见", "看守所首次会见", daysAgo: 1)
            // 暂无回款
        }
        
        // 2. [初期-回款30%] 知识产权纠纷
        createCase(name: "美邦服饰商标侵权纠纷", type: "非诉", monthsAgo: 1, revenue: 200_000, costLimit: 5_000, archived: false, note: "已收到定金，正在做侵权比对分析。") { c in
            addFlow(c, .income, 60000, "定金", "合同签订即付", daysAgo: 20)
            addFlow(c, .time, 10.0, "检索", "商标局数据库", daysAgo: 15)
            addFlow(c, .time, 8.0, "起草", "侵权分析报告", daysAgo: 10)
            addFlow(c, .cost, 300, "购买样品", "取证", daysAgo: 10)
        }
        
        // 3. [中期-回款50%] 破产重整项目
        createCase(name: "绿野置业破产重整申报", type: "非诉", monthsAgo: 3, revenue: 500_000, costLimit: 20_000, archived: false, note: "已入驻现场，工作量巨大，中期款已到账。") { c in
            addFlow(c, .income, 100000, "首笔汇款", "", daysAgo: 85)
            addFlow(c, .income, 150000, "中期进度款", "债权申报截止", daysAgo: 30)
            
            addFlow(c, .time, 40.0, "会见", "职工代表大会", daysAgo: 60)
            addFlow(c, .time, 50.0, "阅卷", "财务凭证审计", daysAgo: 50)
            addFlow(c, .cost, 3000, "差旅费", "外地债权人会议", daysAgo: 30)
            addFlow(c, .cost, 2000, "打印费", "债权清册", daysAgo: 20)
        }
        
        // 4. [后期-回款80%] 离婚后财产纠纷
        createCase(name: "周某离婚后财产纠纷二审", type: "民事", monthsAgo: 4, revenue: 60_000, costLimit: 5_000, archived: false, note: "二审已开庭，等待判决书，基本胜诉。") { c in
            addFlow(c, .income, 30000, "首笔汇款", "", daysAgo: 110)
            addFlow(c, .income, 18000, "中期进度款", "二审开庭前", daysAgo: 20)
            
            addFlow(c, .time, 6.0, "起草", "上诉状", daysAgo: 100)
            addFlow(c, .cost, 50, "快递费", "寄给高院", daysAgo: 95)
            addFlow(c, .time, 5.0, "开庭", "二审谈话", daysAgo: 10)
        }
        
        // 5. [日常-月结] 新签的顾问单位
        createCase(name: "云端网络2026常法(筹备)", type: "顾问", monthsAgo: 2, revenue: 120_000, costLimit: 2_000, archived: false, note: "新客户，事儿比较多，正在建立合同模板库。") { c in
            addFlow(c, .income, 30000, "首笔汇款", "Q1服务费", daysAgo: 50)
            for i in 1...5 {
                addFlow(c, .time, 2.0, "起草", "劳动合同模板 v\(i)", daysAgo: 40 - i)
            }
            addFlow(c, .time, 1.0, "沟通", "HR 电话咨询", daysAgo: 5)
        }

        try? modelContext.save()
        modelContext.autosaveEnabled = true
        print("✅ 真实生活测试数据 V5.0 (全场景版) 注入完成")
    }
    
    private func createCase(name: String, type: String, monthsAgo: Int, revenue: Double, costLimit: Double, archived: Bool, note: String, block: (LegalCase) -> Void) {
        let calendar = Calendar.current
        // [修正] 基于当前日期往前推
        let date = calendar.date(byAdding: .month, value: -monthsAgo, to: Date())!
        let newCase = LegalCase(name: name, createDate: date, caseType: type, caseNote: note, revenueCap: revenue, costLimit: costLimit, isArchived: archived)
        modelContext.insert(newCase)
        block(newCase)
    }
    
    private func addFlow(_ c: LegalCase, _ type: ItemType, _ val: Double, _ name: String, _ note: String, daysAgo: Int) {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date())!
        let item = FlowItem(date: date, name: name, type: type, value: val, note: note)
        c.items.append(item)
    }
}
