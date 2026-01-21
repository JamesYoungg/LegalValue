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
    
    // MARK: - 🧪 真实数据 V13.6 (苏州实战案号版)
        private func injectRealisticData() {
            try? modelContext.delete(model: LegalCase.self)
            try? modelContext.delete(model: FlowItem.self)
            try? modelContext.delete(model: CaseAttachment.self)
            
            let now = Date()
            let cal = Calendar.current
            
            // 1. [实战案例] 苏州工业园区案 - 模拟已解析状态
            let case1 = LegalCase(name: "体格体育破产清算案",
                                  createDate: cal.date(byAdding: .month, value: -1, to: now)!,
                                  caseType: "民事",
                                  revenueCap: 80000,
                                  costLimit: 15000)
            case1.caseNumber = "(2022)苏0591破申73号"
            // 由于是2022年的案子，这里我们手动设为一个过去的时间，演示“已开庭”效果
            let components = DateComponents(year: 2022, month: 7, day: 18, hour: 10, minute: 0)
            case1.courtDate = cal.date(from: components)
            case1.courtLocation = "智慧苏州视频约谈"
            modelContext.insert(case1)
            
            // 2. [紧急预警案] 蓝鲸智造 - 模拟 2 天后开庭
            let case2 = LegalCase(name: "蓝鲸智造货款纠纷",
                                  createDate: cal.date(byAdding: .day, value: -10, to: now)!,
                                  caseType: "民事",
                                  revenueCap: 150000,
                                  costLimit: 30000)
            case2.caseNumber = "(2026)苏01民初888号"
            case2.courtDate = cal.date(byAdding: .day, value: 2, to: now) // 触发红色倒计时
            case2.courtLocation = "南京市鼓楼区法院第三法庭"
            modelContext.insert(case2)

            // 3. [空白测试位] 李典行政诉讼案 - 保持干净，用于你后续测试 PDF 上传
            let case3 = LegalCase(name: "李典行政诉讼案",
                                  createDate: now,
                                  caseType: "民事",
                                  revenueCap: 50000,
                                  costLimit: 10000)
            modelContext.insert(case3)
            
            // 4. [刑事案件] 郑某职务侵占案
            let case4 = LegalCase(name: "郑某职务侵占案",
                                  createDate: cal.date(byAdding: .day, value: -5, to: now)!,
                                  caseType: "刑事",
                                  revenueCap: 60000,
                                  costLimit: 12000)
            case4.caseNumber = "(2026)津0106刑初99号"
            case4.courtDate = cal.date(byAdding: .day, value: 10, to: now)
            case4.courtLocation = "天津市红桥区法院第十二法庭"
            modelContext.insert(case4)

            try? modelContext.save()
            print("✅ 苏州实战版测试数据注入成功")
        }
}
