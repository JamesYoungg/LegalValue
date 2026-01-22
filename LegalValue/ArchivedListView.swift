import SwiftUI
import SwiftData

struct ArchivedListView: View {
    @Query(filter: #Predicate<LegalCase> { $0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var archivedCases: [LegalCase]
    @State private var searchText = ""
    @Environment(\.modelContext) private var modelContext
    @State private var showDeleteAlert = false
    @State private var caseToDelete: LegalCase?
    
    var body: some View {
        ZStack {
            Color(red: 0.95, green: 0.95, blue: 0.95).ignoresSafeArea()
            
            if filteredCases.isEmpty {
                // [新增] 统一缺省页
                if searchText.isEmpty {
                    ContentUnavailableView(
                        "无归档历史",
                        systemImage: "archivebox",
                        description: Text("完成并结算的项目会出现在这里")
                    )
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        MiniStatView(cases: archivedCases, title: "历史业绩")
                            .padding(.top, 10)
                            .padding(.horizontal)
                        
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
                    Color.clear.frame(height: 50)
                }
            }
        }
        .navigationTitle("历史归档")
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
        .environment(\.locale, Locale(identifier: "zh-Hans"))
    }
    
    var filteredCases: [LegalCase] {
        if searchText.isEmpty { return archivedCases }
        return archivedCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }
}
