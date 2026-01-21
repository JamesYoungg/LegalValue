import SwiftUI
import SwiftData

struct ArchivedListView: View {
    @Query(filter: #Predicate<LegalCase> { $0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var archivedCases: [LegalCase]
    @AppStorage("isVIPUser") private var isVIPUser = false
    @State private var searchText = ""
    
    // [新增] 删除状态
    @Environment(\.modelContext) private var modelContext
    @State private var showDeleteAlert = false
    @State private var caseToDelete: LegalCase?
    
    var body: some View {
        ZStack {
            Color(red: 0.95, green: 0.95, blue: 0.95).ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 20) {
                    AdvancedDashboardView(cases: archivedCases, isVIP: isVIPUser)
                        .padding(.top, 10)
                    
                    Text("共 \(filteredCases.count) 个历史项目")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                    
                    LazyVStack(spacing: 16) {
                        ForEach(filteredCases) { c in
                            NavigationLink {
                                ReceiptView(legalCase: c)
                            } label: {
                                ProjectCardView(legalCase: c)
                                    .opacity(0.8)
                            }
                            // [新增] 删除菜单
                            .contextMenu {
                                Button(role: .destructive) {
                                    caseToDelete = c
                                    showDeleteAlert = true
                                } label: {
                                    Label("删除记录", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
        .navigationTitle("历史归档")
        .searchable(text: $searchText, prompt: "搜索历史记录")
        // [新增] 弹窗
        .alert("确认删除归档？", isPresented: $showDeleteAlert) {
            Button("删除", role: .destructive) {
                if let c = caseToDelete {
                    modelContext.delete(c)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后无法恢复。")
        }
    }
    
    var filteredCases: [LegalCase] {
        if searchText.isEmpty { return archivedCases }
        return archivedCases.filter { $0.name.contains(searchText) }
    }
}
