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
                            Menu { Picker("排序", selection: $sortOption) { Label("按时间", systemImage: "calendar").tag(SortOption.dateDesc); Label("按金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc) } } label: { Image(systemName: "arrow.up.arrow.down.circle").foregroundStyle(.black) }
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
            .searchable(text: $searchText, prompt: "搜索...")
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
    
    // MARK: - 🧪 真实数据 V11.0
    private func injectRealisticData() {
        do { try modelContext.delete(model: LegalCase.self); try modelContext.delete(model: FlowItem.self) } catch {}
        modelContext.autosaveEnabled = false
        
        let now = Date()
        // [修复点] 删除了未使用的 calendar
        func d(_ str: String) -> Date {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
            return f.date(from: str) ?? now
        }
        
        // 2024
        createCase(name: "张阿姨房屋漏水纠纷", type: "民事", date: d("2024-03-10"), revenue: 8000, archived: true) { c in
            addFlow(c, .income, 5000, "前期律师费", date: d("2024-03-12"))
            addFlow(c, .time, 4, "上门勘验", date: d("2024-03-15")); addFlow(c, .cost, 120, "打车往返", date: d("2024-03-15"))
            addFlow(c, .time, 10, "调解沟通", date: d("2024-03-20")); addFlow(c, .time, 6, "起草协议v1", date: d("2024-03-22")); addFlow(c, .time, 4, "修改协议v2", date: d("2024-03-23")); addFlow(c, .time, 3, "修改协议v3", date: d("2024-03-24"))
            addFlow(c, .income, 3000, "尾款", date: d("2024-04-10")); addFlow(c, .time, 2, "结案归卷", date: d("2024-04-15"))
        }
        createCase(name: "食全食美餐饮2024常法", type: "顾问", date: d("2024-04-01"), revenue: 20000, archived: true) { c in
            addFlow(c, .income, 20000, "年费", date: d("2024-04-05"))
            for i in 1...8 { addFlow(c, .time, 3, "合同审阅", date: d("2024-0\(i+4)-10")); addFlow(c, .cost, 50, "同城闪送", date: d("2024-0\(i+4)-11")) }
            addFlow(c, .time, 5, "员工纠纷处理", date: d("2024-09-12")); addFlow(c, .cost, 200, "打车", date: d("2024-09-12"))
        }
        createCase(name: "刘某交通事故人损赔偿", type: "民事", date: d("2024-06-15"), revenue: 30000, archived: true) { c in
            addFlow(c, .income, 30000, "全风险代理", date: d("2024-12-20"))
            addFlow(c, .time, 8, "立案排队", date: d("2024-06-20")); addFlow(c, .cost, 300, "复印病历", date: d("2024-06-20"))
            addFlow(c, .time, 10, "鉴定陪同", date: d("2024-08-15")); addFlow(c, .cost, 150, "交通费", date: d("2024-08-15")); addFlow(c, .time, 6, "开庭", date: d("2024-11-10"))
        }
        createCase(name: "赵某诉科技公司裁员", type: "仲裁", date: d("2024-09-01"), revenue: 15000, archived: true) { c in
            addFlow(c, .income, 15000, "全款", date: d("2024-09-05"))
            addFlow(c, .time, 15, "整理证据", date: d("2024-09-10")); addFlow(c, .cost, 500, "打印装订", date: d("2024-09-12")); addFlow(c, .time, 4, "开庭", date: d("2024-10-20"))
        }
        
        // 2025
        createCase(name: "王某涉嫌帮信罪辩护", type: "刑事", date: d("2025-01-10"), revenue: 50000, archived: true) { c in
            addFlow(c, .income, 50000, "一审全款", date: d("2025-01-15"))
            for i in 1...4 { addFlow(c, .time, 8, "会见", date: d("2025-0\(i+1)-20")); addFlow(c, .cost, 800, "往返油费", date: d("2025-0\(i+1)-20")) }
            addFlow(c, .time, 20, "阅卷", date: d("2025-03-10")); addFlow(c, .cost, 200, "刻录光盘", date: d("2025-03-10"))
        }
        createCase(name: "李女士离婚及抚养权", type: "民事", date: d("2025-03-01"), revenue: 60000, archived: true) { c in
            addFlow(c, .income, 30000, "首期", date: d("2025-03-05")); addFlow(c, .time, 10, "深夜电话沟通", date: d("2025-03-10"))
            addFlow(c, .time, 15, "起草起诉状v5", date: d("2025-03-20")); addFlow(c, .time, 5, "调查取证", date: d("2025-04-15")); addFlow(c, .cost, 500, "调档费", date: d("2025-04-15"))
            addFlow(c, .income, 30000, "尾款", date: d("2025-08-20")); addFlow(c, .time, 4, "整理案卷归档", date: d("2025-08-25"))
        }
        createCase(name: "星火科技2025常法", type: "顾问", date: d("2025-01-01"), revenue: 100000, archived: true) { c in
            addFlow(c, .income, 50000, "上半年", date: d("2025-01-20")); addFlow(c, .income, 50000, "下半年", date: d("2025-07-20"))
            for m in 1...12 { addFlow(c, .time, 4, "日常咨询", date: d("2025-\(String(format: "%02d", m))-15")); if m % 3 == 0 { addFlow(c, .cost, 300, "招待客户", date: d("2025-\(String(format: "%02d", m))-20")) } }
        }
        createCase(name: "华强建材工程款纠纷", type: "民事", date: d("2025-10-01"), revenue: 120000, archived: false) { c in
            addFlow(c, .income, 40000, "前期费", date: d("2025-10-10")); addFlow(c, .time, 40, "整理竣工资料", date: d("2025-11-01")); addFlow(c, .cost, 2000, "图纸复印", date: d("2025-11-05"))
            addFlow(c, .time, 10, "一审开庭", date: d("2026-01-15")); addFlow(c, .cost, 1500, "差旅住宿", date: d("2026-01-15"))
        }
        
        // 2026
        createCase(name: "蓝鲸智造A轮融资专项", type: "非诉", date: d("2026-01-05"), revenue: 150000, archived: false) { c in
            addFlow(c, .income, 80000, "首期款", date: d("2026-01-08")); addFlow(c, .time, 20, "法律尽调", date: d("2026-01-10")); addFlow(c, .cost, 2000, "差旅费", date: d("2026-01-12"))
            addFlow(c, .time, 30, "交易文件起草", date: d("2026-01-25")); addFlow(c, .time, 15, "多轮谈判", date: d("2026-02-05"))
        }
        createCase(name: "云端网络2026常法", type: "顾问", date: d("2026-01-01"), revenue: 80000, archived: false) { c in
            addFlow(c, .income, 40000, "半年费", date: d("2026-01-15")); addFlow(c, .time, 5, "劳动制度修订", date: d("2026-02-10"))
        }
        createCase(name: "周氏家族遗产继承", type: "民事", date: d("2026-02-01"), revenue: 50000, archived: false) { c in
            addFlow(c, .income, 20000, "前期费", date: d("2026-02-03")); addFlow(c, .time, 8, "起诉立案", date: d("2026-02-05")); addFlow(c, .cost, 200, "公证查询", date: d("2026-02-06"))
        }
        createCase(name: "郑某职务侵占案", type: "刑事", date: d("2026-02-12"), revenue: 60000, archived: false) { c in
            addFlow(c, .time, 3, "看守所预约", date: d("2026-02-13")); addFlow(c, .cost, 50, "快递委托书", date: d("2026-02-13"))
        }

        try? modelContext.save()
        modelContext.autosaveEnabled = true
        print("✅ 真实数据 V11.0 (无警告版) 注入完成")
    }
    
    private func createCase(name: String, type: String, date: Date, revenue: Double, archived: Bool, block: (LegalCase) -> Void) {
        let newCase = LegalCase(name: name, createDate: date, caseType: type, caseNote: "", revenueCap: revenue, costLimit: revenue * 0.2, isArchived: archived)
        modelContext.insert(newCase)
        block(newCase)
    }
    private func addFlow(_ c: LegalCase, _ type: ItemType, _ val: Double, _ name: String, date: Date) {
        c.items.append(FlowItem(date: date, name: name, type: type, value: val, note: ""))
    }
}
