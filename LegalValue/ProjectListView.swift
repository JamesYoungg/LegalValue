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
    
    // MARK: - 🧪 固定化测试数据 (Fixed Data)
    private func injectRealisticData() {
        do {
            try modelContext.delete(model: LegalCase.self)
            try modelContext.delete(model: FlowItem.self)
        } catch { print("清理失败: \(error)") }
        modelContext.autosaveEnabled = false
        
        // [关键] 这里不再使用 Random，而是写死天数 daysAgo，确保每次点击生成的数据一模一样
        // 从而保证时薪计算稳定
        
        // 场景 A: 腾讯反垄断案 (进行中，回款 50%)
        createCase(name: "腾讯反垄断案", type: "刑事", monthsAgo: 1, revenue: 150_000, costLimit: 10_000, archived: false) { c in
            addFlow(c, .income, 75000, "首笔汇款", "", daysAgo: 30) // 回款50%
            addFlow(c, .time, 10.0, "会见", "看守所", daysAgo: 28)
            addFlow(c, .time, 5.0, "阅卷", "第一册", daysAgo: 25)
            addFlow(c, .cost, 1200, "差旅费", "深圳往返", daysAgo: 28)
            addFlow(c, .time, 3.0, "检索", "类案检索", daysAgo: 10)
        }
        
        // 场景 B: 字节跳动年度常法 (进行中，回款 20%)
        createCase(name: "字节跳动年度常法", type: "顾问", monthsAgo: 2, revenue: 360_000, costLimit: 5_000, archived: false) { c in
            addFlow(c, .income, 72000, "Q1顾问费", "", daysAgo: 60)
            addFlow(c, .time, 2.0, "合同审查", "劳动合同", daysAgo: 50)
            addFlow(c, .time, 1.5, "电话咨询", "HR合规", daysAgo: 40)
            addFlow(c, .time, 4.0, "现场会议", "数据合规", daysAgo: 20)
        }
        
        // 场景 C: 某AI公司A轮尽调 (已归档，回款 100%)
        createCase(name: "某AI公司A轮尽调", type: "非诉", monthsAgo: 3, revenue: 80_000, costLimit: 8_000, archived: true) { c in
            addFlow(c, .income, 40000, "定金", "", daysAgo: 90)
            addFlow(c, .income, 40000, "尾款", "", daysAgo: 10)
            addFlow(c, .time, 20.0, "尽职调查", "现场办公", daysAgo: 80)
            addFlow(c, .time, 10.0, "起草报告", "初稿", daysAgo: 60)
            addFlow(c, .cost, 3000, "差旅费", "北京住宿", daysAgo: 80)
        }
        
        // 场景 D: 小张离婚纠纷 (烂尾，亏损)
        createCase(name: "小张离婚纠纷", type: "民事", monthsAgo: 4, revenue: 10_000, costLimit: 2_000, archived: true) { c in
            addFlow(c, .income, 2000, "定金", "", daysAgo: 120) // 只收了定金
            addFlow(c, .time, 5.0, "沟通", "情绪安抚", daysAgo: 110)
            addFlow(c, .time, 5.0, "谈判", "协议离婚", daysAgo: 100)
            addFlow(c, .cost, 500, "餐饮", "请客户吃饭", daysAgo: 100)
        }

        try? modelContext.save()
        modelContext.autosaveEnabled = true
        print("✅ 固定测试数据注入完成")
    }
    
    private func createCase(name: String, type: String, monthsAgo: Int, revenue: Double, costLimit: Double, archived: Bool, block: (LegalCase) -> Void) {
        let calendar = Calendar.current
        let date = calendar.date(byAdding: .month, value: -monthsAgo, to: Date())!
        let newCase = LegalCase(name: name, createDate: date, caseType: type, caseNote: "", revenueCap: revenue, costLimit: costLimit, isArchived: archived)
        modelContext.insert(newCase)
        block(newCase)
    }
    
    private func addFlow(_ c: LegalCase, _ type: ItemType, _ val: Double, _ name: String, _ note: String, daysAgo: Int) {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date())!
        let item = FlowItem(date: date, name: name, type: type, value: val, note: note)
        c.items.append(item)
    }
}
