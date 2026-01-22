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
    
    // 性能优化：使用 localizedCaseInsensitiveContains 提升搜索效率
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        return list.sorted {
            sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap
        }
    }
    
    // MARK: - 🧪 律值 V16.0 全量实战测试数据
    private func injectRealisticData() {
        // 1. 清理旧数据
        try? modelContext.delete(model: LegalCase.self)
        try? modelContext.delete(model: FlowItem.self)
        try? modelContext.delete(model: CaseAttachment.self)
        try? modelContext.delete(model: Hearing.self)
        try? modelContext.delete(model: AttachmentFolder.self)
        
        let now = Date()
        let cal = Calendar.current
        let emptyData = Data() // 模拟空文件数据
        
        // ==========================================
        // 1. 高晟盈案 (复杂多阶段：一审胜诉 -> 二审待开庭)
        // ==========================================
        let active1 = LegalCase(name: "高晟盈房屋租赁合同纠纷", createDate: cal.date(byAdding: .month, value: -6, to: now)!, caseType: "民事", revenueCap: 150000, costLimit: 10000)
        active1.caseNumber = "(2025)苏05民初1204号"
        modelContext.insert(active1)
        
        // 财务
        active1.items.append(FlowItem(date: cal.date(byAdding: .month, value: -6, to: now)!, name: "一审律师费", type: .income, value: 50000))
        active1.items.append(FlowItem(date: now, name: "二审律师费", type: .income, value: 30000))
        active1.items.append(FlowItem(date: cal.date(byAdding: .day, value: -5, to: now)!, name: "前往苏州差旅", type: .cost, value: 450))
        
        // 庭审记录
        // 一审 (过去)
        let h1 = Hearing(date: cal.date(byAdding: .month, value: -3, to: now)!, location: "苏州市姑苏区法院", stage: .firstInstance, summary: "对方主张合同无效被驳回，我方胜诉", result: .win)
        active1.hearings.append(h1)
        // 二审 (未来)
        let h2 = Hearing(date: cal.date(byAdding: .day, value: 15, to: now)!, location: "苏州市中级人民法院", stage: .secondInstance, summary: nil, result: nil)
        active1.hearings.append(h2)
        // 同步最新
        active1.courtDate = h2.date
        active1.courtLocation = h2.location
        
        // 附件与文件夹
        let f1 = AttachmentFolder(name: "一审卷宗"); f1.legalCase = active1; active1.rootFolders.append(f1)
        let att1 = CaseAttachment(name: "民事判决书.pdf", type: .general, data: emptyData); att1.folder = f1; f1.files.append(att1)
        
        let f2 = AttachmentFolder(name: "二审材料"); f2.legalCase = active1; active1.rootFolders.append(f2)
        let att2 = CaseAttachment(name: "上诉状副本.pdf", type: .general, data: emptyData); att2.folder = f2; f2.files.append(att2)
        let att3 = CaseAttachment(name: "新证据目录.docx", type: .general, data: emptyData); att3.folder = f2; f2.files.append(att3)

        // ==========================================
        // 2. 蓝鲸智造 (进行中：立案 -> 庭前会议)
        // ==========================================
        let active2 = LegalCase(name: "蓝鲸智造货款纠纷", createDate: cal.date(byAdding: .day, value: -20, to: now)!, caseType: "民事", revenueCap: 150000, costLimit: 30000)
        active2.caseNumber = "(2026)苏01民初888号"
        modelContext.insert(active2)
        
        // 庭审
        // 庭前会议 (昨天)
        let h3 = Hearing(date: cal.date(byAdding: .day, value: -1, to: now)!, location: "线上法庭", stage: .preTrial, summary: "双方交换证据，对方对发货单真实性无异议", result: nil)
        active2.hearings.append(h3)
        // 一审 (下周)
        let h4 = Hearing(date: cal.date(byAdding: .day, value: 7, to: now)!, location: "南京市鼓楼区法院第三法庭", stage: .firstInstance)
        active2.hearings.append(h4)
        active2.courtDate = h4.date; active2.courtLocation = h4.location
        
        // 附件
        let f3 = AttachmentFolder(name: "证据原件扫描"); f3.legalCase = active2; active2.rootFolders.append(f3)
        f3.files.append(CaseAttachment(name: "2025年度供货合同.pdf", type: .general, data: emptyData))
        f3.files.append(CaseAttachment(name: "12月对账单.jpg", type: .general, data: emptyData))
        
        // ==========================================
        // 3. 半导体专项 (非诉：文件夹管理)
        // ==========================================
        let active3 = LegalCase(name: "半导体公司股权激励专项", createDate: cal.date(byAdding: .day, value: -10, to: now)!, caseType: "非诉", revenueCap: 200000, costLimit: 5000)
        modelContext.insert(active3)
        active3.items.append(FlowItem(date: now, name: "创始团队访谈", type: .time, value: 8))
        active3.items.append(FlowItem(date: now, name: "首期服务费", type: .income, value: 80000))
        
        let f4 = AttachmentFolder(name: "01_底稿文件"); f4.legalCase = active3; active3.rootFolders.append(f4)
        f4.files.append(CaseAttachment(name: "访谈记录_20260115.docx", type: .general, data: emptyData))
        
        let f5 = AttachmentFolder(name: "02_签署版协议"); f5.legalCase = active3; active3.rootFolders.append(f5)
        f5.files.append(CaseAttachment(name: "ESOP授予协议(张三).pdf", type: .general, data: emptyData))
        f5.files.append(CaseAttachment(name: "ESOP授予协议(李四).pdf", type: .general, data: emptyData))

        // ==========================================
        // 4. 归档案件 (历史回顾)
        // ==========================================
        let arch2 = LegalCase(name: "某小区加装电梯调解案", createDate: cal.date(from: DateComponents(year: 2024, month: 6, day: 10))!, caseType: "民事", revenueCap: 8000, costLimit: 1000)
        arch2.isArchived = true
        modelContext.insert(arch2)
        
        let h5 = Hearing(date: cal.date(from: DateComponents(year: 2024, month: 7, day: 1))!, location: "街道调解室", stage: .preTrial, summary: "第一次协调，低层住户反对强烈", result: nil)
        let h6 = Hearing(date: cal.date(from: DateComponents(year: 2024, month: 7, day: 15))!, location: "街道调解室", stage: .preTrial, summary: "达成补偿方案", result: .settlement)
        arch2.hearings.append(h5); arch2.hearings.append(h6)
        arch2.courtDate = h6.date
        
        arch2.items.append(FlowItem(date: arch2.createDate, name: "调解成功服务费", type: .income, value: 8000))
        arch2.attachments.append(CaseAttachment(name: "人民调解协议书.pdf", type: .general, data: emptyData))
        
        try? modelContext.save()
        print("✅ 律值 V16.0 深度测试数据注入成功 (含庭审/文件夹)")
    }
}
