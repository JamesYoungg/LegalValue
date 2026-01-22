import SwiftUI
import SwiftData

struct ArchivedListView: View {
    // [修复] 移除了 @Environment(\.dismiss)，因为 Push 进来自带返回按钮
    
    @Query(filter: #Predicate<LegalCase> { $0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var archivedCases: [LegalCase]
    
    // 统计指标
    var totalRealized: Double { archivedCases.reduce(0) { $0 + $1.totalIncome } }
    var totalCap: Double { archivedCases.reduce(0) { $0 + $1.revenueCap } }
    var count: Int { archivedCases.count }
    var avgIncome: Double { count > 0 ? totalRealized / Double(count) : 0 }
    
    // [修复] 移除了 NavigationStack，直接作为子视图内容
    var body: some View {
        ZStack {
            Color(red: 0.95, green: 0.95, blue: 0.95).ignoresSafeArea()
            
            if archivedCases.isEmpty {
                ContentUnavailableView("暂无归档项目", systemImage: "archivebox", description: Text("完成的案件将显示在这里"))
            } else {
                ScrollView {
                    VStack(spacing: 20) {
                        
                        // MARK: - 历史业绩 (同步 1+2 布局)
                        VStack(spacing: 16) {
                            HStack {
                                Label("历史业绩", systemImage: "trophy.fill").font(.headline).foregroundStyle(.black)
                                Spacer()
                            }
                            
                            // 第一行：累计实收 (C位)
                            StatCardCompact(
                                title: "累计实收",
                                value: "¥\(Int(totalRealized).formatted())",
                                icon: "banknote.fill",
                                color: .black,
                                isFullWidth: true,
                                trailingText: "共 \(count) 个归档案件" // [优化] 右侧显示数量
                            )
                            
                            // 第二行：归档总额 & 案均实收
                            HStack(spacing: 12) {
                                StatCardCompact(
                                    title: "归档总额",
                                    value: "¥\(Int(totalCap).formatted())",
                                    icon: "chart.bar.doc.horizontal",
                                    color: .secondary,
                                    isFullWidth: false
                                )
                                
                                StatCardCompact(
                                    title: "案均实收",
                                    value: "¥\(Int(avgIncome).formatted())",
                                    icon: "divide.circle",
                                    color: .orange,
                                    isFullWidth: false
                                )
                            }
                        }
                        .padding(20)
                        .background(Color.white)
                        .cornerRadius(20)
                        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 5)
                        .padding(.horizontal)
                        
                        // MARK: - 列表
                        HStack {
                            Text("归档列表").font(.subheadline).foregroundStyle(.secondary)
                            Spacer()
                        }.padding(.horizontal)
                        
                        LazyVStack(spacing: 12) {
                            ForEach(archivedCases) { c in
                                // [修复] 使用 value: c 配合父级 NavigationDestination
                                NavigationLink(value: c) {
                                    ProjectCardView(legalCase: c)
                                        .opacity(0.8) // 归档项目稍微淡一点
                                        .grayscale(0.5) // 稍微置灰
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 40)
                    }
                    .padding(.top)
                }
            }
        }
        .navigationTitle("归档箱")
        .navigationBarTitleDisplayMode(.inline)
    }
}
