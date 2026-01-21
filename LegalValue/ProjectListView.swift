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
    
    // MARK: - 🧪 真实数据 V13.0 (高精度时间版)
    private func injectRealisticData() {
        // 清空旧数据
        do { try modelContext.delete(model: LegalCase.self); try modelContext.delete(model: FlowItem.self) } catch {}
        modelContext.autosaveEnabled = false
        
        let now = Date()
        
        // [核心升级] 支持 "yyyy-MM-dd HH:mm" 的高精度时间解析
        func dt(_ str: String) -> Date {
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd HH:mm"
            // 如果解析失败，回退到当前时间，防止崩溃
            return f.date(from: str) ?? now
        }
        
        // ================= 2024年 (起步期：琐碎、深夜工作多) =================
        
        // 1. [已归档] 社区邻里纠纷 (典型的钱少事多)
        createCase(name: "张阿姨房屋漏水纠纷", type: "民事", date: dt("2024-03-10 09:30"), revenue: 8000, archived: true) { c in
            addFlow(c, .income, 5000, "前期律师费", date: dt("2024-03-12 14:20"), cat: .fee)
            addFlow(c, .time, 4, "上门勘验现场", date: dt("2024-03-15 10:00"))
            addFlow(c, .cost, 120, "往返打车", date: dt("2024-03-15 13:45"))
            addFlow(c, .time, 10, "社区调解会", date: dt("2024-03-20 14:00")) // 下午耗了一整天
            addFlow(c, .time, 6, "起草和解协议v1", date: dt("2024-03-22 21:30")) // 晚上加班写
            addFlow(c, .time, 4, "修改协议v2", date: dt("2024-03-23 22:15"))
            addFlow(c, .income, 200, "客户发红包感谢", date: dt("2024-03-25 09:05"), cat: .bonus) // [红包]
            addFlow(c, .income, 3000, "尾款结清", date: dt("2024-04-10 11:30"), cat: .fee)
            addFlow(c, .time, 2, "整理案卷归档", date: dt("2024-04-15 16:00"))
        }
        
        // 2. [已归档] 小微企业常法 (初期客户)
        createCase(name: "食全食美餐饮2024常法", type: "顾问", date: dt("2024-04-01 10:00"), revenue: 20000, archived: true) { c in
            addFlow(c, .income, 20000, "全年顾问费", date: dt("2024-04-05 15:45"), cat: .fee)
            // 每月10号审合同，下午时间
            for i in 1...8 {
                addFlow(c, .time, 3, "月度合同审阅", date: dt("2024-0\(i+4)-10 14:30"))
                addFlow(c, .cost, 50, "合同快递费", date: dt("2024-0\(i+4)-11 09:20"))
            }
            addFlow(c, .time, 5, "突发劳资纠纷处理", date: dt("2024-09-12 19:00")) // 突发状况
            addFlow(c, .cost, 200, "紧急打车前往门店", date: dt("2024-09-12 18:30"))
        }
        
        // 3. [已归档] 交通事故 (跑断腿)
        createCase(name: "刘某交通事故人损赔偿", type: "民事", date: dt("2024-06-15 08:30"), revenue: 30000, archived: true) { c in
            // 全风险代理，年底才回款
            addFlow(c, .time, 8, "交警队立案排队", date: dt("2024-06-20 08:00")) // 一大早去
            addFlow(c, .cost, 300, "复印全套病历", date: dt("2024-06-20 11:30"))
            addFlow(c, .time, 10, "司法鉴定中心陪同", date: dt("2024-08-15 09:00"))
            addFlow(c, .cost, 150, "鉴定路费", date: dt("2024-08-15 17:00"))
            addFlow(c, .time, 6, "一审开庭", date: dt("2024-11-10 13:30"))
            addFlow(c, .income, 30000, "执行回款分成", date: dt("2024-12-20 16:50"), cat: .fee)
        }
        
        // 4. [已归档] 劳动仲裁
        createCase(name: "赵某诉科技公司裁员", type: "仲裁", date: dt("2024-09-01 10:00"), revenue: 15000, archived: true) { c in
            addFlow(c, .income, 15000, "全额代理费", date: dt("2024-09-05 14:00"), cat: .fee)
            addFlow(c, .time, 15, "整理60页证据", date: dt("2024-09-10 23:00")) // 深夜整理
            addFlow(c, .cost, 500, "图文店打印装订", date: dt("2024-09-12 10:30"))
            addFlow(c, .time, 4, "仲裁庭开庭", date: dt("2024-10-20 09:00"))
        }
        
        // ================= 2025年 (成长期：出差增多，出现报销) =================
        
        // 5. [已归档] 刑事案件 (异地办案)
        createCase(name: "王某涉嫌帮信罪辩护", type: "刑事", date: dt("2025-01-10 11:00"), revenue: 50000, archived: true) { c in
            addFlow(c, .income, 50000, "一审全款", date: dt("2025-01-15 10:00"), cat: .fee)
            for i in 1...4 {
                // 每次会见都是一大早出发
                addFlow(c, .time, 8, "看守所会见", date: dt("2025-0\(i+1)-20 08:30"))
                addFlow(c, .cost, 800, "往返油费过路费", date: dt("2025-0\(i+1)-20 19:00"))
            }
            addFlow(c, .income, 3200, "家属报销差旅费", date: dt("2025-05-01 12:00"), cat: .reimbursement) // [报销]
            addFlow(c, .time, 20, "阅卷(电子卷宗)", date: dt("2025-03-10 14:00"))
            addFlow(c, .cost, 200, "刻录光盘费", date: dt("2025-03-10 16:30"))
        }
        
        // 6. [已归档] 离婚纠纷 (高情绪消耗)
        createCase(name: "李女士离婚及抚养权", type: "民事", date: dt("2025-03-01 15:00"), revenue: 60000, archived: true) { c in
            addFlow(c, .income, 30000, "前期律师费", date: dt("2025-03-05 10:00"), cat: .fee)
            addFlow(c, .time, 2, "深夜电话安抚情绪", date: dt("2025-03-10 23:45")) // 深夜电话
            addFlow(c, .time, 15, "起草起诉状(反复修改)", date: dt("2025-03-20 16:00"))
            addFlow(c, .time, 5, "银行流水调查", date: dt("2025-04-15 09:30"))
            addFlow(c, .cost, 500, "异地调档费", date: dt("2025-04-15 11:00"))
            addFlow(c, .income, 30000, "胜诉尾款", date: dt("2025-08-20 15:30"), cat: .fee)
            addFlow(c, .income, 2000, "客户额外感谢金", date: dt("2025-08-22 20:00"), cat: .bonus) // [奖金]
        }
        
        // 7. [已归档] 优质常法
        createCase(name: "星火科技2025常法", type: "顾问", date: dt("2025-01-01 09:00"), revenue: 100000, archived: true) { c in
            addFlow(c, .income, 50000, "上半年服务费", date: dt("2025-01-20 10:30"), cat: .fee)
            addFlow(c, .income, 50000, "下半年服务费", date: dt("2025-07-20 10:30"), cat: .fee)
            for m in 1...12 {
                addFlow(c, .time, 4, "日常法律咨询", date: dt("2025-\(String(format: "%02d", m))-15 10:00"))
                if m % 3 == 0 { addFlow(c, .cost, 300, "季度客户招待", date: dt("2025-\(String(format: "%02d", m))-20 18:30")) }
            }
        }
        
        // 8. [进行中] 建设工程纠纷 (大案)
        createCase(name: "华强建材工程款纠纷", type: "民事", date: dt("2025-10-01 14:00"), revenue: 120000, archived: false) { c in
            addFlow(c, .income, 40000, "前期启动费", date: dt("2025-10-10 09:00"), cat: .fee)
            addFlow(c, .time, 40, "整理竣工结算资料", date: dt("2025-11-01 09:00")) // 耗时大户
            addFlow(c, .cost, 2000, "工程图纸复印", date: dt("2025-11-05 15:00"))
            addFlow(c, .time, 10, "一审全天开庭", date: dt("2026-01-15 09:00"))
            addFlow(c, .cost, 1500, "出差住宿费", date: dt("2026-01-15 20:00"))
        }
        
        // ================= 2026年 (当前爆发期：高净值业务) =================
        
        // 9. [进行中] 股权融资
        createCase(name: "蓝鲸智造A轮融资专项", type: "非诉", date: dt("2026-01-05 10:00"), revenue: 150000, archived: false) { c in
            addFlow(c, .income, 80000, "首期律师费", date: dt("2026-01-08 11:00"), cat: .fee)
            addFlow(c, .time, 20, "进场法律尽调", date: dt("2026-01-10 09:00"))
            addFlow(c, .cost, 2000, "差旅费(垫付)", date: dt("2026-01-12 18:00"))
            addFlow(c, .income, 2000, "差旅实报实销", date: dt("2026-01-20 14:30"), cat: .reimbursement) // [报销]
            addFlow(c, .time, 30, "交易文件起草", date: dt("2026-01-25 15:00"))
            addFlow(c, .time, 15, "多轮投资谈判", date: dt("2026-02-05 14:00"))
        }
        
        // 10. [进行中] 2026常法
        createCase(name: "云端网络2026常法", type: "顾问", date: dt("2026-01-01 09:00"), revenue: 80000, archived: false) { c in
            addFlow(c, .income, 40000, "上半年费用", date: dt("2026-01-15 10:00"), cat: .fee)
            addFlow(c, .time, 5, "员工手册修订", date: dt("2026-02-10 14:00"))
        }
        
        // 11. [进行中] 遗产继承
        createCase(name: "周氏家族遗产继承", type: "民事", date: dt("2026-02-01 10:30"), revenue: 50000, archived: false) { c in
            addFlow(c, .income, 20000, "前期律师费", date: dt("2026-02-03 16:00"), cat: .fee)
            addFlow(c, .time, 8, "法院立案", date: dt("2026-02-05 09:00"))
            addFlow(c, .cost, 200, "公证处查询", date: dt("2026-02-06 14:30"))
        }
        
        // 12. [进行中] 职务侵占 (最新案子)
        createCase(name: "郑某职务侵占案", type: "刑事", date: dt("2026-02-12 15:00"), revenue: 60000, archived: false) { c in
            // 还没回款
            addFlow(c, .time, 3, "看守所预约排队", date: dt("2026-02-13 08:00"))
            addFlow(c, .cost, 50, "快递委托书手续", date: dt("2026-02-13 10:00"))
        }

        try? modelContext.save()
        modelContext.autosaveEnabled = true
        print("✅ 真实数据 V13.0 (高精度时间版) 注入完成")
    }
    
    private func createCase(name: String, type: String, date: Date, revenue: Double, archived: Bool, block: (LegalCase) -> Void) {
        let newCase = LegalCase(name: name, createDate: date, caseType: type, caseNote: "", revenueCap: revenue, costLimit: revenue * 0.2, isArchived: archived)
        modelContext.insert(newCase)
        block(newCase)
    }
    
    // [适配] 增加 cat 参数，默认 nil
    private func addFlow(_ c: LegalCase, _ type: ItemType, _ val: Double, _ name: String, date: Date, cat: IncomeCategory? = nil) {
        c.items.append(FlowItem(date: date, name: name, type: type, value: val, note: "", incomeCategory: cat))
    }
}
