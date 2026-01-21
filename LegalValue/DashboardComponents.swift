import SwiftUI
import Charts

// 1. 高级分析面板
struct AdvancedDashboardView: View {
    let cases: [LegalCase]
    let isVIP: Bool
    
    var body: some View {
        ZStack {
            VStack(spacing: 24) {
                // 1. 核心 KPI (总合同额)
                VStack(spacing: 4) {
                    Text("总合同额 (预期业绩)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Text(totalContractValue)
                        .font(.system(size: 38, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.primary)
                }
                .padding(.top, 8)
                
                // 2. 关键指标矩阵 (2x2)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatVerticalCard(title: "实际回款", value: totalCollected, color: .green, bgStyle: .classic)
                    StatVerticalCard(title: "硬性支出", value: totalCostStr, color: .red, bgStyle: .classic)
                    StatVerticalCard(title: "实收时薪", value: "¥\(Int(avgCashHourlyRate))", color: .purple, bgStyle: .classic)
                    StatVerticalCard(title: "总投入", value: "\(Int(totalHours))h", color: .orange, bgStyle: .classic)
                }
                
                Divider()
                
                // 3. 图表区 (拆分为三个独立图表)
                if isVIP {
                    VStack(alignment: .leading, spacing: 32) {
                        
                        // 图表 A: 回款趋势 (绿)
                        VStack(alignment: .leading, spacing: 8) {
                            Label("回款趋势", systemImage: "yensign.circle.fill")
                                .font(.caption).bold().foregroundStyle(.secondary)
                            
                            Chart {
                                ForEach(monthlyData, id: \.date) { item in
                                    LineMark(x: .value("M", item.date, unit: .month), y: .value("收入", item.income))
                                        .foregroundStyle(Color.green)
                                        .interpolationMethod(.monotone) // 单调曲线，不浮夸
                                        .symbol { Circle().fill(Color.green).frame(width: 5) }
                                    
                                    AreaMark(x: .value("M", item.date, unit: .month), y: .value("收入", item.income))
                                        .foregroundStyle(LinearGradient(colors: [.green.opacity(0.1), .clear], startPoint: .top, endPoint: .bottom))
                                        .interpolationMethod(.monotone)
                                }
                            }
                            .frame(height: 100)
                            // [关键修复] X轴强制对齐月份，Y轴显示 leading
                            .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.defaultDigits).locale(Locale(identifier: "zh_CN")), centered: true) } }
                            .chartYAxis { AxisMarks(position: .leading) }
                        }
                        
                        // 图表 B: 支出趋势 (红) - 独立出来
                        VStack(alignment: .leading, spacing: 8) {
                            Label("支出趋势", systemImage: "creditcard.fill")
                                .font(.caption).bold().foregroundStyle(.secondary)
                            
                            Chart {
                                ForEach(monthlyData, id: \.date) { item in
                                    LineMark(x: .value("M", item.date, unit: .month), y: .value("支出", item.cost))
                                        .foregroundStyle(Color.red)
                                        .interpolationMethod(.monotone)
                                        .symbol { Circle().fill(Color.red).frame(width: 5) }
                                    
                                    AreaMark(x: .value("M", item.date, unit: .month), y: .value("支出", item.cost))
                                        .foregroundStyle(LinearGradient(colors: [.red.opacity(0.1), .clear], startPoint: .top, endPoint: .bottom))
                                        .interpolationMethod(.monotone)
                                }
                            }
                            .frame(height: 100)
                            .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.defaultDigits).locale(Locale(identifier: "zh_CN")), centered: true) } }
                            .chartYAxis { AxisMarks(position: .leading) }
                        }
                        
                        // 图表 C: 工作项热度 (紫)
                        VStack(alignment: .leading, spacing: 8) {
                            Label("工作项热度", systemImage: "flame.fill")
                                .font(.caption).bold().foregroundStyle(.secondary)
                            
                            Chart {
                                ForEach(monthlyCaseCounts, id: \.date) { item in
                                    LineMark(x: .value("M", item.date, unit: .month), y: .value("数量", item.count))
                                        .foregroundStyle(Color.purple)
                                        .interpolationMethod(.monotone)
                                        .symbol { Circle().fill(Color.purple).frame(width: 5) }
                                    
                                    AreaMark(x: .value("M", item.date, unit: .month), y: .value("数量", item.count))
                                        .foregroundStyle(LinearGradient(colors: [.purple.opacity(0.1), .clear], startPoint: .top, endPoint: .bottom))
                                        .interpolationMethod(.monotone)
                                }
                            }
                            .frame(height: 80)
                            .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.defaultDigits).locale(Locale(identifier: "zh_CN")), centered: true) } }
                            .chartYAxis { AxisMarks(position: .leading) { value in AxisGridLine(); AxisValueLabel() } } // 加上Y轴
                        }
                    }
                } else {
                    // VIP 遮罩
                    HStack { Spacer(); VStack(spacing: 8) { Image(systemName: "lock.circle.fill").font(.title2).foregroundStyle(.secondary); Text("升级 Pro 查看图表").font(.caption).foregroundStyle(.secondary) }; Spacer() }.padding(.vertical, 20).background(Color.gray.opacity(0.05)).cornerRadius(12)
                }
            }
            .padding(24)
            .background(Color.white)
            .cornerRadius(24)
            .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
        }
        .padding(.horizontal)
    }
    
    // Logic
    var totalContractValue: String { "¥\(Int(cases.reduce(0) { $0 + $1.revenueCap }).formatted())" }
    var totalCollected: String { "¥\(Int(cases.reduce(0) { $0 + $1.totalIncome }).formatted())" }
    var totalCostStr: String { "-¥\(Int(cases.reduce(0) { $0 + $1.totalCost }).formatted())" }
    var totalHours: Double { cases.reduce(0) { $0 + $1.totalHours } }
    
    var avgCashHourlyRate: Double {
        let inc = cases.reduce(0) { $0 + $1.totalIncome }; let cos = cases.reduce(0) { $0 + $1.totalCost }
        return totalHours > 0 ? max(0, (inc - cos) / totalHours) : 0
    }
    
    struct MonthlyFinance { var date: Date; var income: Double; var cost: Double }
    
    var monthlyData: [MonthlyFinance] {
        var res: [MonthlyFinance] = []
        let calendar = Calendar.current
        let now = Date()
        // [关键修复] 获取当前月份的1号，确保对齐
        let components = calendar.dateComponents([.year, .month], from: now)
        let startOfCurrentMonth = calendar.date(from: components)!
        
        for i in 0..<6 {
            // 倒推月份
            if let d = calendar.date(byAdding: .month, value: -5+i, to: startOfCurrentMonth) {
                // 筛选当月数据
                let items = cases.flatMap { $0.items }.filter { calendar.isDate($0.date, equalTo: d, toGranularity: .month) }
                let inc = items.filter { $0.type == .income }.reduce(0) { $0 + $1.value }
                let cos = items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }
                res.append(MonthlyFinance(date: d, income: inc, cost: cos))
            }
        }
        return res
    }
    
    struct MonthlyCount { var date: Date; var count: Int }
    var monthlyCaseCounts: [MonthlyCount] {
        var res: [MonthlyCount] = []
        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.year, .month], from: now)
        let startOfCurrentMonth = calendar.date(from: components)!
        
        for i in 0..<6 {
            if let d = calendar.date(byAdding: .month, value: -5+i, to: startOfCurrentMonth) {
                // 统计当月创建的案件数 (createDate)
                let count = cases.filter { calendar.isDate($0.createDate, equalTo: d, toGranularity: .month) }.count
                res.append(MonthlyCount(date: d, count: count))
            }
        }
        return res
    }
}

// 辅助组件 (保持不变)
struct StatVerticalCard: View {
    enum BGStyle { case classic, modern }
    let title: String; let value: String; let color: Color; var bgStyle: BGStyle = .classic
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text(title).font(.system(size: 11)).foregroundStyle(.secondary); Spacer(); Circle().fill(color.opacity(0.3)).frame(width: 6, height: 6) }
            Text(value).font(.system(.callout, design: .monospaced)).fontWeight(.bold).foregroundStyle(Color.primary).minimumScaleFactor(0.7).lineLimit(1)
        }.padding(16).background(color.opacity(0.08)).cornerRadius(16)
    }
}

struct ProjectCardView: View {
    let legalCase: LegalCase; let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(legalCase.name).font(.title3).fontWeight(.bold).foregroundStyle(carbonBlack).lineLimit(1)
                    HStack(spacing: 8) {
                        Text(legalCase.caseType).font(.system(size: 10, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 3).background(Color.gray.opacity(0.1)).cornerRadius(4)
                        HStack(spacing: 2) { Image(systemName: "calendar"); Text(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day())) }.font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("¥\(Int(legalCase.revenueCap))").font(.headline).bold().monospaced()
                    if legalCase.totalIncome > 0 { Text("实收 ¥\(Int(legalCase.totalIncome))").font(.caption2).monospaced().foregroundStyle(.green).bold() } else { Text("暂无回款").font(.caption2).foregroundStyle(.secondary) }
                    ProgressView(value: min(legalCase.totalIncome / max(legalCase.revenueCap, 1), 1.0)).tint(.green).scaleEffect(x: 1, y: 0.5, anchor: .center).frame(width: 60)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                if !legalCase.items.isEmpty {
                    let recentItems = Array(legalCase.items.sorted { $0.date < $1.date }.suffix(3).reversed())
                    VStack(spacing: 8) {
                        ForEach(Array(recentItems.enumerated()), id: \.element.id) { index, item in
                            HStack {
                                Image(systemName: getIcon(for: item.type)).font(.caption2).foregroundStyle(.secondary)
                                Text(item.name).font(.system(size: 13 - CGFloat(index))).foregroundStyle(carbonBlack)
                                Spacer()
                                Text(getValueStr(item)).font(.system(size: 12 - CGFloat(index), design: .monospaced)).foregroundStyle(getColor(for: item.type))
                            }.opacity(1.0 - (Double(index) * 0.3))
                        }
                    }
                } else { Text("暂无记录").font(.caption).foregroundStyle(.secondary).padding(.vertical, 8) }
            }
        }.padding(20).background(Color.white).cornerRadius(20).shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }
    func getIcon(for type: ItemType) -> String { switch type { case .time: return "clock"; case .cost: return "creditcard"; case .income: return "yensign.circle" } }
    func getValueStr(_ item: FlowItem) -> String { switch item.type { case .time: return "\(String(format: "%.1f", item.value))h"; case .cost: return "-¥\(Int(item.value))"; case .income: return "+¥\(Int(item.value))" } }
    func getColor(for type: ItemType) -> Color { switch type { case .time: return .primary; case .cost: return .red; case .income: return .green } }
}
