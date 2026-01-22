import SwiftUI

struct MiniStatView: View {
    let cases: [LegalCase]
    let title: String
    
    // 计算指标
    var totalCap: Double { cases.reduce(0) { $0 + $1.revenueCap } }
    var totalIncome: Double { cases.reduce(0) { $0 + $1.totalIncome } }
    var totalPending: Double { totalCap - totalIncome }
    var count: Int { cases.count }
    
    // 筛选最近的3个未来待办事项
    var upcomingHearings: [Hearing] {
        cases.flatMap { $0.hearings }
            .filter { $0.date >= Date() }
            .sorted { $0.date < $1.date }
            .prefix(3)
            .map { $0 }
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
                // 第一行：核心指标 - 预估总额 (带项目数)
                StatCardCompact(
                    title: "预估总额",
                    value: "¥\(Int(totalCap).formatted())",
                    icon: "chart.bar.fill",
                    color: .black,
                    isFullWidth: true,
                    trailingText: "共 \(count) 个项目" // [新增] 右侧补充信息
                )
                
                // 第二行：辅助指标 - 已收 & 待收
                HStack(spacing: 12) {
                    StatCardCompact(
                        title: "已收金额",
                        value: "¥\(Int(totalIncome).formatted())",
                        icon: "checkmark.circle.fill",
                        color: Color(hex: "1B4D3E"), // 深绿
                        isFullWidth: false
                    )
                    
                    StatCardCompact(
                        title: "待收尾款",
                        value: "¥\(Int(totalPending).formatted())",
                        icon: "clock.arrow.circlepath",
                        color: Color(hex: "C0392B"), // 砖红
                        isFullWidth: false
                    )
                }
            }
            
            // --- 近期急办 (渐变色三行) ---
            if !upcomingHearings.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("近期急办").font(.caption).bold().foregroundStyle(.secondary).padding(.top, 4)
                    
                    ForEach(Array(upcomingHearings.enumerated()), id: \.element.id) { index, h in
                        HStack {
                            // 日期胶囊
                            Text(h.date.formatted(.dateTime.month().day()))
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(.white.opacity(0.3))
                                .cornerRadius(4)
                            
                            // 事项标题
                            Text(h.summary ?? h.location)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                            
                            Spacer()
                            
                            // 倒计时
                            let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: h.date)).day ?? 0
                            Text(days == 0 ? "今天" : "\(days)天后")
                                .font(.caption2).bold()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .foregroundStyle(.white)
                        .background(gradientFor(index: index))
                        .cornerRadius(10)
                        .shadow(color: shadowColor(index: index), radius: 4, x: 0, y: 2)
                    }
                }
            }
        }
        .padding(20)
        .background(Color.white)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 5)
    }
    
    // 渐变色生成器
    func gradientFor(index: Int) -> LinearGradient {
        let colors: [Color]
        switch index {
        case 0: colors = [Color(hex: "FF512F"), Color(hex: "DD2476")] // 红紫
        case 1: colors = [Color(hex: "4776E6"), Color(hex: "8E54E9")] // 蓝紫
        default: colors = [Color(hex: "11998e"), Color(hex: "38ef7d")] // 绿青
        }
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }
    
    func shadowColor(index: Int) -> Color {
        switch index {
        case 0: return Color(hex: "FF512F").opacity(0.3)
        case 1: return Color(hex: "4776E6").opacity(0.3)
        default: return Color(hex: "11998e").opacity(0.3)
        }
    }
}

// 迷你卡片组件 (升级版)
struct StatCardCompact: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    var isFullWidth: Bool
    var trailingText: String? = nil // [新增]
    
    var body: some View {
        HStack(alignment: .center) { // 改为 HStack 以支持左右布局
            // 左侧信息区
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
            
            // [新增] 右侧补充文字 (仅在 FullWidth 时显示效果最好)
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
