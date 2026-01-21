import SwiftUI
import Charts

// MARK: - 1. 极简指标栏 (工作台顶部)
struct MiniStatView: View {
    let cases: [LegalCase]
    let title: String
    
    var body: some View {
        VStack(spacing: 16) {
            // 标题区
            HStack {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(cases.count) 个项目")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(8)
            }
            
            // 核心指标行
            HStack(spacing: 12) {
                // [新增] 预估总额 (画的大饼)
                MiniStatCard(
                    title: "预估总额",
                    value: "¥\(Int(totalRevenueCap).formatted())",
                    color: .blue,
                    icon: "doc.text.fill"
                )
                
                // 实收 (落袋为安)
                MiniStatCard(
                    title: "实际回款",
                    value: "¥\(Int(totalIncome).formatted())",
                    color: .green,
                    icon: "yensign.circle.fill"
                )
                
                // 支出 (花掉的)
                MiniStatCard(
                    title: "硬性支出",
                    value: "¥\(Int(totalCost).formatted())",
                    color: .red,
                    icon: "creditcard.fill"
                )
            }
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }
    
    var totalRevenueCap: Double { cases.reduce(0) { $0 + $1.revenueCap } }
    var totalIncome: Double { cases.reduce(0) { $0 + $1.totalIncome } }
    var totalCost: Double { cases.reduce(0) { $0 + $1.totalCost } }
}

struct MiniStatCard: View {
    let title: String
    let value: String
    let color: Color
    let icon: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(color.opacity(0.6))
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            
            Text(value)
                .font(.system(.callout, design: .monospaced))
                .fontWeight(.bold)
                .foregroundStyle(color)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(color.opacity(0.05))
        .cornerRadius(10)
    }
}

// MARK: - 2. 项目卡片 (ProjectCardView - 深度美化版)
struct ProjectCardView: View {
    let legalCase: LegalCase
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // A. 头部：标题 + 标签 + 日期
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(legalCase.name)
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundStyle(carbonBlack)
                        .lineLimit(1)
                    
                    HStack(spacing: 6) {
                        // [修改] 彩色标签
                        TagView(text: legalCase.caseType, color: tagColor(for: legalCase.caseType))
                        
                        // [修改] 日期加图标
                        HStack(spacing: 4) {
                            Image(systemName: "calendar")
                            Text(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day()))
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                
                // 资金概览
                VStack(alignment: .trailing, spacing: 2) {
                    Text("¥\(Int(legalCase.revenueCap).formatted())")
                        .font(.subheadline)
                        .bold()
                        .monospaced()
                    
                    if legalCase.totalIncome > 0 {
                        Text("实收 ¥\(Int(legalCase.totalIncome))")
                            .font(.caption2)
                            .monospaced()
                            .foregroundStyle(.green)
                    } else {
                        Text("暂无回款")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            // B. 进度条
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.gray.opacity(0.1)).frame(height: 4)
                    let progress = min(legalCase.totalIncome / max(legalCase.revenueCap, 1), 1.0)
                    Capsule().fill(Color.green).frame(width: geo.size.width * progress, height: 4)
                }
            }.frame(height: 4)
            
            // C. [新增] 中间数据行 (历经天数 | 投入时间)
            HStack(spacing: 16) {
                Label("\(legalCase.durationDays)天", systemImage: "clock.arrow.circlepath")
                Label(String(format: "%.1fh", legalCase.totalHours), systemImage: "hourglass")
                Spacer()
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            
            // D. [回归] 近期动态 (Fade Out 效果)
            VStack(alignment: .leading, spacing: 6) {
                if !legalCase.items.isEmpty {
                    Divider().padding(.bottom, 4)
                    let recentItems = Array(legalCase.items.sorted { $0.date < $1.date }.suffix(3).reversed())
                    
                    ForEach(Array(recentItems.enumerated()), id: \.element.id) { index, item in
                        HStack {
                            Image(systemName: getIcon(for: item.type))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(item.name)
                                .font(.caption)
                                .foregroundStyle(carbonBlack)
                            Spacer()
                            Text(getValueStr(item))
                                .font(.caption2)
                                .monospaced()
                                .foregroundStyle(getColor(for: item.type))
                        }
                        .opacity(getOpacity(index: index)) // 1.0 -> 0.6 -> 0.3
                    }
                } else {
                    Text("暂无记录").font(.caption).foregroundStyle(.secondary).padding(.vertical, 8)
                }
            }
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.03), radius: 6, x: 0, y: 3)
    }
    
    // 辅助函数
    func getIcon(for type: ItemType) -> String { switch type { case .time: return "clock"; case .cost: return "creditcard"; case .income: return "yensign.circle" } }
    func getValueStr(_ item: FlowItem) -> String { switch item.type { case .time: return "\(String(format: "%.1f", item.value))h"; case .cost: return "-¥\(Int(item.value))"; case .income: return "+¥\(Int(item.value))" } }
    func getColor(for type: ItemType) -> Color { switch type { case .time: return .primary; case .cost: return .red; case .income: return .green } }
    
    // 渐变透明度
    func getOpacity(index: Int) -> Double {
        switch index {
        case 0: return 1.0
        case 1: return 0.6
        case 2: return 0.3
        default: return 0.1
        }
    }
    
    // [新增] 标签颜色映射
    func tagColor(for type: String) -> Color {
        if type.contains("民事") { return .blue }
        if type.contains("刑事") { return .orange }
        if type.contains("顾问") || type.contains("常法") { return .purple }
        if type.contains("非诉") || type.contains("尽调") { return .teal }
        return .gray
    }
}

struct TagView: View {
    let text: String
    let color: Color
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(color.opacity(0.1))
            .foregroundStyle(color)
            .cornerRadius(4)
    }
}
