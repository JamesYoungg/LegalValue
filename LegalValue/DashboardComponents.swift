import SwiftUI
import SwiftData

struct MiniStatView: View {
    let cases: [LegalCase]
    let title: String
    
    // 计算指标
    var totalCap: Double { cases.reduce(0) { $0 + $1.revenueCap } }
    var totalIncome: Double { cases.reduce(0) { $0 + $1.totalIncome } }
    var totalPending: Double { totalCap - totalIncome }
    var count: Int { cases.count }
    
    // 需求 1 & 2：筛选未来一个月内的所有日程，并包含所属案件用于跳转
    var upcomingHearings: [(hearing: Hearing, parentCase: LegalCase)] {
        let now = Date()
        let oneMonthLater = Calendar.current.date(byAdding: .month, value: 1, to: now)!
        
        var list: [(Hearing, LegalCase)] = []
        for c in cases {
            for h in c.hearings {
                if h.date >= now && h.date <= oneMonthLater {
                    list.append((h, c))
                }
            }
        }
        return list.sorted { $0.0.date < $1.0.date }
    }
    
    var body: some View {
        VStack(spacing: 16) {
            // 标题
            HStack {
                Text(title).font(.headline).bold().foregroundStyle(.black)
                Spacer()
            }
            
            // --- 核心指标区 (1 + 2 布局) ---
            VStack(spacing: 12) {
                StatCardCompact(
                    title: "预估合同总额",
                    value: "¥\(Int(totalCap).formatted())",
                    icon: "chart.bar.fill",
                    color: .black,
                    isFullWidth: true,
                    trailingText: "进行中案件: \(count)"
                )
                
                HStack(spacing: 12) {
                    StatCardCompact(
                        title: "已收律师费",
                        value: "¥\(Int(totalIncome).formatted())",
                        icon: "checkmark.circle.fill",
                        color: Color(hex: "1B4D3E"),
                        isFullWidth: false
                    )
                    
                    StatCardCompact(
                        title: "待收尾款",
                        value: "¥\(Int(totalPending).formatted())",
                        icon: "clock.arrow.circlepath",
                        color: Color(hex: "C0392B"),
                        isFullWidth: false
                    )
                }
            }
            
            // --- 近期急办 (红色渐变排版 + 点击跳转) ---
            if !upcomingHearings.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Label("近期急办 (30日内)", systemImage: "flame.fill")
                        .font(.caption).bold().foregroundStyle(.red).padding(.top, 4)
                    
                    ForEach(Array(upcomingHearings.enumerated()), id: \.element.hearing.id) { index, pair in
                        let h = pair.hearing
                        let c = pair.parentCase
                        
                        // 需求 2：支持点击跳转到对应案件
                        NavigationLink(destination: ReceiptView(legalCase: c)) {
                            HStack(spacing: 10) {
                                // 1. 日期
                                Text(h.date.formatted(.dateTime.month().day()))
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 6).padding(.vertical, 3)
                                    .background(.white.opacity(0.3)).cornerRadius(4)
                                
                                // 2. 类型 + 地点 (全显不换行)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(h.type.rawValue) | \(h.location.isEmpty ? "地点待定" : h.location)")
                                        .font(.system(size: 12, weight: .bold))
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                    
                                    Text(c.name)
                                        .font(.system(size: 9))
                                        .opacity(0.8)
                                }
                                
                                Spacer()
                                
                                // 3. 几天后
                                let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: h.date)).day ?? 0
                                Text(days == 0 ? "今天" : "\(days)天后")
                                    .font(.system(size: 11, weight: .heavy)).italic()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .foregroundStyle(.white)
                            // 需求 1：色块红色渐变，第一行最红，后面变淡
                            .background(redGradientFor(index: index))
                            .cornerRadius(10)
                            .shadow(color: Color.red.opacity(0.15), radius: 4, x: 0, y: 2)
                        }
                    }
                }
            }
        }
        .padding(20)
        .background(Color.white)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 5)
    }
    
    // 红色渐变生成逻辑：索引越大，透明度越低
    func redGradientFor(index: Int) -> LinearGradient {
        let opacityStart = max(0.3, 1.0 - Double(index) * 0.2)
        let opacityEnd = max(0.2, 0.8 - Double(index) * 0.2)
        
        return LinearGradient(
            colors: [
                Color.red.opacity(opacityStart),
                Color.red.opacity(opacityEnd)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

// 迷你卡片组件
struct StatCardCompact: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    var isFullWidth: Bool
    var trailingText: String? = nil
    
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .font(.caption2)
                        .padding(5)
                        .background(isFullWidth ? .white.opacity(0.2) : color.opacity(0.1))
                        .clipShape(Circle())
                        .foregroundStyle(isFullWidth ? .white : color)
                    
                    Text(title)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(isFullWidth ? .white.opacity(0.9) : .secondary)
                }
                
                Text(value)
                    .font(isFullWidth ? .title3 : .headline)
                    .fontWeight(.bold)
                    .foregroundStyle(isFullWidth ? .white : color)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
            
            Spacer()
            
            if let text = trailingText {
                Text(text)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(isFullWidth ? .white.opacity(0.8) : .secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isFullWidth ? color : color.opacity(0.03))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isFullWidth ? Color.clear : Color.gray.opacity(0.1), lineWidth: 1)
        )
    }
}
