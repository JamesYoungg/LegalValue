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
            ScrollView {
                VStack(spacing: 16) {
                    MiniStatView(cases: archivedCases, title: "历史业绩")
                        .padding(.top, 10)
                        .padding(.horizontal)
                    
                    LazyVStack(spacing: 12) {
                        ForEach(filteredCases) { c in
                            NavigationLink { ReceiptView(legalCase: c) } label: {
                                ProjectCardView(legalCase: c).opacity(0.85)
                            }
                            .contextMenu { Button(role: .destructive) { caseToDelete = c; showDeleteAlert = true } label: { Label("删除记录", systemImage: "trash") } }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
        .navigationTitle("历史归档")
        .searchable(text: $searchText, prompt: "搜索历史...")
        .alert("确认删除？", isPresented: $showDeleteAlert) {
            Button("删除", role: .destructive) { if let c = caseToDelete { modelContext.delete(c) } }
            Button("取消", role: .cancel) {}
        }
    }
    
    var filteredCases: [LegalCase] {
        if searchText.isEmpty { return archivedCases }
        return archivedCases.filter { $0.name.contains(searchText) }
    }
}
