import SwiftUI
import SwiftData

struct ArchivedListView: View {
    // 移除了 NavigationStack，因为它是从父页面 Push 进来的
    @Query(filter: #Predicate<LegalCase> { $0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var archivedCases: [LegalCase]
    
    // 统计指标
    var totalRealized: Double { archivedCases.reduce(0) { $0 + $1.totalIncome } }
    var totalCap: Double { archivedCases.reduce(0) { $0 + $1.revenueCap } }
    var count: Int { archivedCases.count }
    var avgIncome: Double { count > 0 ? totalRealized / Double(count) : 0 }
    
    // 统一配色
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    var body: some View {
        ZStack {
            Color(red: 0.95, green: 0.95, blue: 0.97).ignoresSafeArea()
            
            if archivedCases.isEmpty {
                ContentUnavailableView("暂无已办结案件", systemImage: "archivebox", description: Text("完成的案件将显示在这里"))
            } else {
                ScrollView {
                    VStack(spacing: 20) {
                        
                        // MARK: - 1. 历史业绩大卡片
                        VStack(spacing: 20) {
                            HStack {
                                Label("历史业绩", systemImage: "trophy.fill")
                                    .font(.headline)
                                    .foregroundStyle(carbonBlack)
                                Spacer()
                            }
                            
                            // 累计实收 (C位大卡片)
                            VStack(spacing: 8) {
                                Text("累计实收")
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.8))
                                Text("¥\(Int(totalRealized).formatted())")
                                    .font(.system(size: 36, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                
                                HStack {
                                    Image(systemName: "checkmark.seal.fill")
                                    Text("共办结 \(count) 个案件")
                                }
                                .font(.caption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(.white.opacity(0.2))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                                .padding(.top, 4)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                            .background(
                                LinearGradient(colors: [carbonBlack, carbonBlack.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing)
                            )
                            .cornerRadius(16)
                            .shadow(color: carbonBlack.opacity(0.2), radius: 10, x: 0, y: 5)
                            
                            // 次级指标行
                            HStack(spacing: 12) {
                                ArchivedStatRow(title: "已办结案件总额", value: "¥\(Int(totalCap).formatted())", icon: "chart.bar.doc.horizontal", color: .blue)
                                ArchivedStatRow(title: "案均实收", value: "¥\(Int(avgIncome).formatted())", icon: "divide.circle", color: .orange)
                            }
                        }
                        .padding(20)
                        .background(Color.white)
                        .cornerRadius(16)
                        .padding(.horizontal)
                        
                        // MARK: - 2. 归档列表大卡片 (包含小卡片)
                        VStack(spacing: 0) {
                            // 列表头
                            HStack {
                                Text("已办结明细列表")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                            .padding(.top, 20)
                            .padding(.bottom, 16)
                            .padding(.horizontal, 20)
                            
                            // 案件列表 (小卡片集合)
                            LazyVStack(spacing: 12) {
                                ForEach(archivedCases) { c in
                                    NavigationLink(value: c) {
                                        // 复用 ProjectCardView，isCard: false 获取基础布局
                                        ProjectCardView(legalCase: c, isCard: false)
                                            .background(Color(red: 0.97, green: 0.97, blue: 0.98)) // 浅灰背景
                                            .cornerRadius(12)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12)
                                                    .stroke(Color.black.opacity(0.03), lineWidth: 1)
                                            )
                                            .opacity(0.9) // 稍微降低透明度，表示已归档
                                            .grayscale(0.3) // 稍微置灰
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 20)
                        }
                        .background(Color.white)
                        .cornerRadius(16)
                        .padding(.horizontal)
                        .shadow(color: .black.opacity(0.03), radius: 8, x: 0, y: 4)
                        
                        // 底部留白
                        Color.clear.frame(height: 20)
                    }
                    .padding(.top)
                }
            }
        }
        .navigationTitle("已办结案件合集")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 私有辅助组件

// 归档页专用的次级统计行组件
private struct ArchivedStatRow: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.headline).bold().foregroundStyle(.primary)
            }
            Spacer()
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color.opacity(0.2))
        }
        .padding(12)
        .background(Color(red: 0.97, green: 0.97, blue: 0.98))
        .cornerRadius(10)
    }
}
