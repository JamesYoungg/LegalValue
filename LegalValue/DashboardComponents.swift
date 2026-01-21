import SwiftUI
import Charts

// MARK: - 1. 极简指标栏 (保持不变)
struct MiniStatView: View {
    let cases: [LegalCase]
    let title: String
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text(title).font(.headline).foregroundStyle(.secondary)
                Spacer()
                Text("\(cases.count) 个项目").font(.caption).padding(.horizontal, 8).padding(.vertical, 4).background(Color.gray.opacity(0.1)).cornerRadius(8)
            }
            HStack(spacing: 12) {
                MiniStatCard(title: "预估总额", value: "¥\(Int(totalRevenueCap).formatted())", color: .blue, icon: "doc.text.fill")
                MiniStatCard(title: "实际回款", value: "¥\(Int(totalIncome).formatted())", color: .green, icon: "yensign.circle.fill")
                MiniStatCard(title: "硬性支出", value: "¥\(Int(totalCost).formatted())", color: .red, icon: "creditcard.fill")
            }
        }
        .padding(16).background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }
    var totalRevenueCap: Double { cases.reduce(0) { $0 + $1.revenueCap } }
    var totalIncome: Double { cases.reduce(0) { $0 + $1.totalIncome } }
    var totalCost: Double { cases.reduce(0) { $0 + $1.totalCost } }
}

struct MiniStatCard: View {
    let title: String; let value: String; let color: Color; let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption2).foregroundStyle(color.opacity(0.6))
                Text(title).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Text(value).font(.system(.callout, design: .monospaced)).fontWeight(.bold).foregroundStyle(color).minimumScaleFactor(0.7).lineLimit(1)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(color.opacity(0.05)).cornerRadius(10)
    }
}

// MARK: - 2. 项目卡片 (核心重构版)
struct ProjectCardView: View {
    let legalCase: LegalCase
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    // [逻辑] 判断是否显示诉讼提醒模式 (仅限民事/刑事且有数据时)
    var showLitigationMode: Bool {
        let isLitigation = ["民事", "刑事", "行政", "仲裁"].contains(legalCase.caseType)
        let hasData = !legalCase.caseNumber.isEmpty || legalCase.courtDate != nil
        return isLitigation && hasData
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // A. 顶部：标题与资金
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(legalCase.name).font(.headline).fontWeight(.bold).foregroundStyle(carbonBlack).lineLimit(1)
                    HStack(spacing: 6) {
                        TagView(text: legalCase.caseType, color: tagColor(for: legalCase.caseType))
                        HStack(spacing: 4) {
                            Image(systemName: "calendar")
                            Text(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day()))
                        }.font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("¥\(Int(legalCase.revenueCap).formatted())").font(.subheadline).bold().monospaced()
                    Text(legalCase.totalIncome > 0 ? "实收 ¥\(Int(legalCase.totalIncome))" : "暂无回款")
                        .font(.caption2).monospaced().foregroundStyle(legalCase.totalIncome > 0 ? .green : .secondary)
                }
            }
            
            // B. 中间层：诉讼提醒 vs 普通进度条
            if showLitigationMode {
                VStack(alignment: .leading, spacing: 8) {
                    Divider()
                    // 案号展示
                    if !legalCase.caseNumber.isEmpty {
                        Text(legalCase.caseNumber).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    
                    if let courtDate = legalCase.courtDate {
                        HStack {
                            // 倒计时计算
                            let days = Calendar.current.dateComponents([.day], from: Date(), to: courtDate).day ?? 0
                            let isUrgent = days >= 0 && days <= 3
                            
                            InfoBadge(icon: "clock.fill", text: courtDate.formatted(date: .numeric, time: .shortened), color: .blue)
                            
                            // 状态标签
                            if days >= 0 {
                                Text(days == 0 ? "今天开庭" : "剩 \(days) 天")
                                    .font(.system(size: 10, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(isUrgent ? Color.red.opacity(0.1) : Color.gray.opacity(0.1))
                                    .foregroundStyle(isUrgent ? .red : .secondary).cornerRadius(4)
                            } else {
                                Text("已开庭").font(.caption2).foregroundStyle(.secondary).padding(.horizontal, 6).padding(.vertical, 2).background(Color.gray.opacity(0.1)).cornerRadius(4)
                            }
                            
                            if !legalCase.courtLocation.isEmpty {
                                Spacer()
                                InfoBadge(icon: "mappin.and.ellipse", text: legalCase.courtLocation, color: .gray)
                            }
                        }
                    }
                }.padding(.vertical, 2)
            } else {
                // 普通项目显示进度条
                VStack(alignment: .leading, spacing: 8) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.gray.opacity(0.1)).frame(height: 4)
                            let progress = min(legalCase.totalIncome / max(legalCase.revenueCap, 1), 1.0)
                            Capsule().fill(Color.green).frame(width: geo.size.width * progress, height: 4)
                        }
                    }.frame(height: 4)
                    
                    HStack(spacing: 16) {
                        Label("\(legalCase.durationDays)天", systemImage: "clock.arrow.circlepath")
                        Label(String(format: "%.1fh", legalCase.totalHours), systemImage: "hourglass")
                        Spacer()
                    }.font(.caption2).foregroundStyle(.secondary)
                }
            }
            
            // C. 底部：近期动态
            if !legalCase.items.isEmpty {
                Divider()
                let recentItems = Array(legalCase.items.sorted { $0.date < $1.date }.suffix(2).reversed())
                ForEach(Array(recentItems.enumerated()), id: \.element.id) { index, item in
                    HStack {
                        Image(systemName: getIcon(for: item.type)).font(.caption2).foregroundStyle(.secondary)
                        Text(item.name).font(.caption).foregroundStyle(carbonBlack).lineLimit(1)
                        Spacer()
                        Text(getValueStr(item)).font(.caption2).monospaced().foregroundStyle(getColor(for: item.type))
                    }.opacity(index == 0 ? 1.0 : 0.5)
                }
            }
        }
        .padding(16).background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.03), radius: 6, x: 0, y: 3)
    }
    
    func getIcon(for type: ItemType) -> String { switch type { case .time: return "clock"; case .cost: return "creditcard"; case .income: return "yensign.circle" } }
    func getValueStr(_ item: FlowItem) -> String { switch item.type { case .time: return "\(String(format: "%.1f", item.value))h"; case .cost: return "-¥\(Int(item.value))"; case .income: return "+¥\(Int(item.value))" } }
    func getColor(for type: ItemType) -> Color { switch type { case .time: return .primary; case .cost: return .red; case .income: return .green } }
    func tagColor(for type: String) -> Color {
        if type.contains("民事") { return .blue }
        if type.contains("刑事") { return .orange }
        if type.contains("顾问") { return .purple }
        return .gray
    }
}

// MARK: - 3. 辅助组件
struct TagView: View {
    let text: String; let color: Color
    var body: some View {
        Text(text).font(.system(size: 10, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(4)
    }
}

struct InfoBadge: View {
    let icon: String; let text: String; let color: Color
    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: icon)
            Text(text)
        }.font(.caption2).foregroundStyle(color).lineLimit(1)
    }
}
