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
    @State private var showDeleteAlert = false
    @State private var caseToDelete: LegalCase?
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.95, green: 0.95, blue: 0.95).ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        MiniStatView(cases: activeCases, title: "进行中概览").padding(.top, 10).padding(.horizontal)
                        
                        HStack {
                            Text("项目列表").font(.headline).foregroundStyle(.secondary)
                            Spacer()
                            Menu {
                                Picker("排序", selection: $sortOption) {
                                    Label("按时间", systemImage: "calendar").tag(SortOption.dateDesc)
                                    Label("按金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc)
                                }
                            } label: { Image(systemName: "arrow.up.arrow.down.circle").foregroundStyle(.black) }
                            Button { showArchivedList = true } label: { Image(systemName: "archivebox").foregroundStyle(.black) }
                        }.padding(.horizontal)
                        
                        LazyVStack(spacing: 12) {
                            ForEach(filteredCases) { c in
                                NavigationLink { ReceiptView(legalCase: c) } label: { ProjectCardView(legalCase: c) }
                                .contextMenu { Button(role: .destructive) { caseToDelete = c; showDeleteAlert = true } label: { Label("删除工作", systemImage: "trash") } }
                            }
                        }.padding(.horizontal).padding(.bottom, 80)
                    }
                }
            }
            .navigationTitle("工作台").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "搜索项目名称...")
            .navigationDestination(isPresented: $showArchivedList) { ArchivedListView() }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button { injectRealisticData() } label: { Image(systemName: "ladybug.fill").foregroundStyle(.purple) } }
                ToolbarItem(placement: .primaryAction) { Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(.black) } }
            }
            .sheet(isPresented: $showAddSheet) { AddWorkSheet() }
            .alert("确认删除？", isPresented: $showDeleteAlert) {
                Button("删除", role: .destructive) { if let c = caseToDelete { modelContext.delete(c) } }
                Button("取消", role: .cancel) {}
            } message: { Text("删除操作不可恢复。") }
        }
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.contains(searchText) }
        return list.sorted { sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap }
    }
    
    // MARK: - 🧪 律值实战测试数据 V15.0 (极端压力+多维度分析版)
    private func injectRealisticData() {
        // 清理数据库
        try? modelContext.delete(model: LegalCase.self)
        try? modelContext.delete(model: FlowItem.self)
        try? modelContext.delete(model: CaseAttachment.self)
        
        let now = Date()
        let cal = Calendar.current
        
        // --- SECTION 1: 进行中的工作 (用于测试交互与功能) ---
        
        // 1. [传票上传识别位] 高晟盈房屋租赁合同纠纷 (清空诉讼字段)
        // 专门留白用于测试 的识别功能
        let active1 = LegalCase(name: "高晟盈房屋租赁合同纠纷",
                                createDate: now,
                                caseType: "民事",
                                revenueCap: 150000,
                                costLimit: 10000)
        active1.caseNumber = "" // 移除预设案号
        active1.courtDate = nil // 移除预设日期
        active1.courtLocation = "" // 移除预设地点
        modelContext.insert(active1)
        active1.items.append(FlowItem(date: now, name: "预收律师费", type: .income, value: 30000))
        active1.items.append(FlowItem(date: now, name: "起草民事起诉状", type: .time, value: 2.5))
        
        // 2. [复杂事项位] 南京某半导体公司股权激励专项
        let active2 = LegalCase(name: "半导体公司股权激励专项",
                                createDate: cal.date(byAdding: .day, value: -5, to: now)!,
                                caseType: "非诉",
                                revenueCap: 200000,
                                costLimit: 5000)
        modelContext.insert(active2)
        active2.items.append(FlowItem(date: now, name: "创始团队访谈", type: .time, value: 8))
        active2.items.append(FlowItem(date: now, name: "持股平台架构设计", type: .time, value: 12))
        active2.items.append(FlowItem(date: now, name: "首期服务费", type: .income, value: 80000))
        
        // --- SECTION 2: 归档的工作 (用于测试数据分析 AnalysisView) ---
        
        // 3. [25年1月南京复杂顾问案] 江宁区某街道办事处常年顾问
        let arch1 = LegalCase(name: "江宁区某街道办法律顾问",
                              createDate: cal.date(from: DateComponents(year: 2025, month: 1, day: 5))!,
                              caseType: "顾问", revenueCap: 60000, costLimit: 2000)
        arch1.isArchived = true
        modelContext.insert(arch1)
        // 极度繁杂的事项
        let items1 = [("合同合规性审查", 15.0), ("信访投诉案件研判", 8.5), ("行政执法指导", 12.0), ("专题法律讲座", 4.0), ("现场值班法律咨询", 20.0), ("紧急突发事件处置", 6.0)]
        for i in items1 { arch1.items.append(FlowItem(date: arch1.createDate, name: i.0, type: .time, value: i.1)) }
        arch1.items.append(FlowItem(date: arch1.createDate, name: "全年顾问费", type: .income, value: 60000))
        
        // 4. [24年南京低价批量案1] 鼓楼区某老旧小区加装电梯纠纷
        let arch2 = LegalCase(name: "某小区加装电梯调解案",
                              createDate: cal.date(from: DateComponents(year: 2024, month: 6, day: 10))!,
                              caseType: "民事", revenueCap: 8000, costLimit: 1000)
        arch2.isArchived = true
        modelContext.insert(arch2)
        let items2 = [("入户走访调解", 10.0), ("多部门联席会", 6.0), ("法律意见书起草", 4.0), ("邻里关系修复会", 5.0)]
        for i in items2 { arch2.items.append(FlowItem(date: arch2.createDate, name: i.0, type: .time, value: i.1)) }
        arch2.items.append(FlowItem(date: arch2.createDate, name: "调解费", type: .income, value: 8000))
        
        // 5. [24年南京低价批量案2] 雨花台区某物业费批量追缴单体案
        let arch3 = LegalCase(name: "某物业批量追缴单体案",
                              createDate: cal.date(from: DateComponents(year: 2024, month: 11, day: 20))!,
                              caseType: "民事", revenueCap: 3000, costLimit: 500)
        arch3.isArchived = true
        modelContext.insert(arch3)
        let items3 = [("材料整理", 2.0), ("电子投递", 1.0), ("开庭质证", 3.0), ("文书送达确认", 1.5)]
        for i in items3 { arch3.items.append(FlowItem(date: arch3.createDate, name: i.0, type: .time, value: i.1)) }
        arch3.items.append(FlowItem(date: arch3.createDate, name: "诉讼代理费", type: .income, value: 3000))

        // 6. [25年上海极端成本案] 上海某金融机构不良资产处置专项
        // 极端测试：成本(4.5w) > 收入(3w)，且远超成本红线(5k)
        let arch4 = LegalCase(name: "上海某金融机构资产处置",
                              createDate: cal.date(from: DateComponents(year: 2025, month: 2, day: 10))!,
                              caseType: "非诉", revenueCap: 30000, costLimit: 5000)
        arch4.isArchived = true
        modelContext.insert(arch4)
        arch4.items.append(FlowItem(date: arch4.createDate, name: "咨询服务费", type: .income, value: 30000))
        // 频繁出差与请客吃饭，无报销
        for _ in 1...5 {
            arch4.items.append(FlowItem(date: arch4.createDate, name: "往返上海高铁/住宿", type: .cost, value: 4500))
            arch4.items.append(FlowItem(date: arch4.createDate, name: "客户业务招待餐费", type: .cost, value: 4500))
        }
        arch4.items.append(FlowItem(date: arch4.createDate, name: "尽职调查工时", type: .time, value: 60))

        // 7. [25年苏州标杆案] 苏州某上市公司跨境并购顾问
        // 正向测试：包含额外奖金
        let arch5 = LegalCase(name: "苏州上市公司跨境并购案",
                              createDate: cal.date(from: DateComponents(year: 2025, month: 3, day: 15))!,
                              caseType: "非诉", revenueCap: 300000, costLimit: 20000)
        arch5.isArchived = true
        modelContext.insert(arch5)
        arch5.items.append(FlowItem(date: arch5.createDate, name: "主协议律师费", type: .income, value: 300000, incomeCategory: .fee))
        arch5.items.append(FlowItem(date: arch5.createDate, name: "交割顺利奖金", type: .income, value: 50000, incomeCategory: .bonus))
        arch5.items.append(FlowItem(date: arch5.createDate, name: "核心法律尽调", type: .time, value: 40))
        
        try? modelContext.save()
        print("✅ 律值 V15.0 全场景实战测试数据注入成功")
    }
}
