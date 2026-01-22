import SwiftUI
import SwiftData

struct ArchivedListView: View {
    @Query(filter: #Predicate<LegalCase> { $0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var archivedCases: [LegalCase]
    @State private var searchText = ""
    @Environment(\.modelContext) private var modelContext
    @State private var showDeleteAlert = false
    @State private var caseToDelete: LegalCase?
    
    var body: some View {
        // [优化点 1] 使用 ScrollView 直接作为根视图，配合 background 稳定布局
        ScrollView {
            VStack(spacing: 16) {
                if !archivedCases.isEmpty {
                    MiniStatView(cases: archivedCases, title: "历史业绩")
                        .padding(.top, 10)
                        .padding(.horizontal)
                }
                
                LazyVStack(spacing: 12) {
                    ForEach(filteredCases) { c in
                        NavigationLink(value: c) {
                            ProjectCardView(legalCase: c).opacity(0.85)
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                caseToDelete = c
                                showDeleteAlert = true
                            } label: { Label("删除记录", systemImage: "trash") }
                        }
                    }
                }
                .padding(.horizontal)
            }
            // 底部留白，防止被 TabView 遮挡
            Color.clear.frame(height: 50)
        }
        .background(Color(red: 0.95, green: 0.95, blue: 0.95).ignoresSafeArea())
        .navigationTitle("历史归档")
        // [核心修复点 2] 显式指定搜索栏放置位置和显示模式
        // .navigationBarDrawer(displayMode: .always) 会强制搜索栏在进入时就处于展开状态
        // 这样可以消除系统在“折叠->展开”过程中的闪烁
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "搜索历史..."
        )
        .alert("确认删除？", isPresented: $showDeleteAlert) {
            Button("删除", role: .destructive) {
                if let c = caseToDelete { modelContext.delete(c) }
            }
            Button("取消", role: .cancel) {}
        }
    }
    
    var filteredCases: [LegalCase] {
        if searchText.isEmpty { return archivedCases }
        return archivedCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }
}
