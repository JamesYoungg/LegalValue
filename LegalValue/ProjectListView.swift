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
                ScrollView {
                    VStack(spacing: 16) {
                        MiniStatView(cases: activeCases, title: "进行中概览")
                            .padding(.top, 10)
                            .padding(.horizontal)
                        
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
            .navigationTitle("工作台")
            .navigationBarTitleDisplayMode(.inline)
            // [核心修复] displayMode: .always 确保进页面就看到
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
            // [汉化修复] 强制中文环境
            .environment(\.locale, .init(identifier: "zh-Hans"))
        }
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.contains(searchText) }
        return list.sorted {
            sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap
        }
    }
    
    // MARK: - 🧪 律值 V15.0 混合实战测试数据 (全量恢复)
    private func injectRealisticData() {
        // 清理旧数据
        try? modelContext.delete(model: LegalCase.self)
        try? modelContext.delete(model: FlowItem.self)
        try? modelContext.delete(model: CaseAttachment.self)
        
        let now = Date()
        let cal = Calendar.current
        
        // --- SECTION 1: 进行中的工作 ---
        
        // 1. 高晟盈案
        let active1 = LegalCase(name: "高晟盈房屋租赁合同纠纷",
                                createDate: now,
                                caseType: "民事",
                                revenueCap: 150000,
                                costLimit: 10000)
        active1.caseNumber = ""
        active1.courtDate = nil
        active1.courtLocation = ""
        modelContext.insert(active1)
        active1.items.append(FlowItem(date: now, name: "预收律师费", type: .income, value: 30000))
        active1.items.append(FlowItem(date: now, name: "起草民事起诉状", type: .time, value: 2.5))
        
        // 2. 蓝鲸智造
        let active2 = LegalCase(name: "蓝鲸智造货款纠纷",
                                createDate: cal.date(byAdding: .day, value: -10, to: now)!,
                                caseType: "民事",
                                revenueCap: 150000,
                                costLimit: 30000)
        active2.caseNumber = "(2026)苏01民初888号"
        active2.courtDate = cal.date(byAdding: .day, value: 2, to: now)
        active2.courtLocation = "南京市鼓楼区法院第三法庭"
        modelContext.insert(active2)

        // 3. 半导体专项
        let active3 = LegalCase(name: "半导体公司股权激励专项",
                                createDate: cal.date(byAdding: .day, value: -5, to: now)!,
                                caseType: "非诉",
                                revenueCap: 200000,
                                costLimit: 5000)
        modelContext.insert(active3)
        active3.items.append(FlowItem(date: now, name: "创始团队访谈", type: .time, value: 8))
        active3.items.append(FlowItem(date: now, name: "持股平台架构设计", type: .time, value: 12))
        active3.items.append(FlowItem(date: now, name: "首期服务费", type: .income, value: 80000))

        // --- SECTION 2: 归档的工作 (数据分析测试) ---
        
        // 4. 街道办顾问案
        let arch1 = LegalCase(name: "江宁区某街道办法律顾问",
                              createDate: cal.date(from: DateComponents(year: 2025, month: 1, day: 5))!,
                              caseType: "顾问", revenueCap: 60000, costLimit: 2000)
        arch1.isArchived = true
        modelContext.insert(arch1)
        let items1 = [("合同合规性审查", 15.0), ("信访投诉案件研判", 8.5), ("行政执法指导", 12.0), ("专题法律讲座", 4.0), ("现场值班法律咨询", 20.0), ("紧急突发事件处置", 6.0)]
        for i in items1 { arch1.items.append(FlowItem(date: arch1.createDate, name: i.0, type: .time, value: i.1)) }
        arch1.items.append(FlowItem(date: arch1.createDate, name: "全年顾问费", type: .income, value: 60000))
        
        // 5. 电梯调解案
        let arch2 = LegalCase(name: "某小区加装电梯调解案",
                              createDate: cal.date(from: DateComponents(year: 2024, month: 6, day: 10))!,
                              caseType: "民事", revenueCap: 8000, costLimit: 1000)
        arch2.isArchived = true
        modelContext.insert(arch2)
        let items2 = [("入户走访调解", 10.0), ("多部门联席会", 6.0), ("法律意见书起草", 4.0), ("邻里关系修复会", 5.0)]
        for i in items2 { arch2.items.append(FlowItem(date: arch2.createDate, name: i.0, type: .time, value: i.1)) }
        arch2.items.append(FlowItem(date: arch2.createDate, name: "调解费", type: .income, value: 8000))
        
        // 6. 上海金融处置 (成本倒挂测试)
        let arch4 = LegalCase(name: "上海某金融机构资产处置",
                              createDate: cal.date(from: DateComponents(year: 2025, month: 2, day: 10))!,
                              caseType: "非诉", revenueCap: 30000, costLimit: 5000)
        arch4.isArchived = true
        modelContext.insert(arch4)
        arch4.items.append(FlowItem(date: arch4.createDate, name: "咨询服务费", type: .income, value: 30000))
        for _ in 1...5 {
            arch4.items.append(FlowItem(date: arch4.createDate, name: "往返上海高铁/住宿", type: .cost, value: 4500))
            arch4.items.append(FlowItem(date: arch4.createDate, name: "客户业务招待餐费", type: .cost, value: 4500))
        }
        arch4.items.append(FlowItem(date: arch4.createDate, name: "尽职调查工时", type: .time, value: 60))

        // 7. 苏州跨境并购
        let arch5 = LegalCase(name: "苏州上市公司跨境并购案",
                              createDate: cal.date(from: DateComponents(year: 2025, month: 3, day: 15))!,
                              caseType: "非诉", revenueCap: 300000, costLimit: 20000)
        arch5.isArchived = true
        modelContext.insert(arch5)
        arch5.items.append(FlowItem(date: arch5.createDate, name: "主协议律师费", type: .income, value: 300000, incomeCategory: .fee))
        arch5.items.append(FlowItem(date: arch5.createDate, name: "交割顺利奖金", type: .income, value: 50000, incomeCategory: .bonus))
        arch5.items.append(FlowItem(date: arch5.createDate, name: "核心法律尽调", type: .time, value: 40))
        
        try? modelContext.save()
        print("✅ 律值 V15.0 融合版实战测试数据注入成功")
    }
}
