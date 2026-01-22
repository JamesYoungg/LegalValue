import SwiftUI
import SwiftData
import Charts

// 性能优化：独立指标模型，减少重复计算
struct DashboardMetrics {
    var income: Double
    var expense: Double
    var profit: Double
    var hours: Double
    var margin: Double
    var hourlyRate: Double
}

struct AnalysisView: View {
    @AppStorage("isVIPUser") private var isVIPUser = false
    
    @Query private var allCases: [LegalCase]
    @Query private var allFlowItems: [FlowItem]
    
    enum PeriodType: String, CaseIterable {
        case all = "全部", year = "年度", quarter = "季度", month = "月度"
    }
    
    @State private var selectedPeriod: PeriodType = .all
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var selectedQuarter: Int = (Calendar.current.component(.month, from: Date()) - 1) / 3 + 1
    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())
    
    let years = Array(2023...2030).reversed()
    let quarters = [1, 2, 3, 4]
    let months = Array(1...12)
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.96, green: 0.96, blue: 0.97).ignoresSafeArea()
                
                if isVIPUser {
                    ScrollView {
                        VStack(spacing: 24) {
                            filterSection
                            
                            // 性能优化：单次获取聚合指标，避免 body 内重复 filter
                            let m = metrics
                            
                            // 资金全景
                            VStack(spacing: 20) {
                                HStack {
                                    Label("资金全景", systemImage: "yensign.square.fill").font(.headline).foregroundStyle(.black)
                                    Spacer()
                                    if selectedPeriod != .all { Text("较上期变动").font(.caption2).foregroundStyle(.secondary) }
                                }
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                    StatCard(title: "总营收", value: "¥\(Int(m.current.income).formatted())", color: .green, growth: m.growth.income, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "总支出", value: "¥\(Int(m.current.expense).formatted())", color: .red, growth: m.growth.expense, showGrowth: selectedPeriod != .all, inverseGrowthColor: true)
                                    StatCard(title: "净利润", value: "¥\(Int(m.current.profit).formatted())", color: m.current.profit >= 0 ? .black : .red, growth: m.growth.profit, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "利润率", value: String(format: "%.1f%%", m.current.margin * 100), color: .blue, growth: m.growth.margin, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "工时投入", value: "\(Int(m.current.hours))h", color: .orange, growth: m.growth.hours, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "平均时薪", value: "¥\(Int(m.current.hourlyRate))", color: .purple, growth: m.growth.hourlyRate, showGrowth: selectedPeriod != .all)
                                }
                                Divider()
                                
                                // 趋势图
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("营收趋势", systemImage: "chart.line.uptrend.xyaxis").font(.subheadline).bold().foregroundStyle(.green)
                                    if chartData.isEmpty {
                                        // 统一空状态
                                        ContentUnavailableView("暂无数据", systemImage: "chart.xyaxis.line", description: Text("该周期内无记录"))
                                            .frame(height: 150)
                                    } else {
                                        Chart(chartData) { item in
                                            AreaMark(x: .value("时间", item.label), y: .value("收入", item.income)).foregroundStyle(LinearGradient(colors: [.green.opacity(0.2), .clear], startPoint: .top, endPoint: .bottom)).interpolationMethod(.monotone)
                                            LineMark(x: .value("时间", item.label), y: .value("收入", item.income)).foregroundStyle(.green).interpolationMethod(.monotone).symbol { Circle().fill(.green).frame(width: 5) }
                                        }.frame(height: 160)
                                    }
                                }
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("支出趋势", systemImage: "chart.line.downtrend.xyaxis").font(.subheadline).bold().foregroundStyle(.red)
                                    if chartData.isEmpty {
                                        ContentUnavailableView("暂无数据", systemImage: "chart.xyaxis.line", description: Text("该周期内无记录"))
                                            .frame(height: 150)
                                    } else {
                                        Chart(chartData) { item in
                                            AreaMark(x: .value("时间", item.label), y: .value("支出", item.expense)).foregroundStyle(LinearGradient(colors: [.red.opacity(0.2), .clear], startPoint: .top, endPoint: .bottom)).interpolationMethod(.monotone)
                                            LineMark(x: .value("时间", item.label), y: .value("支出", item.expense)).foregroundStyle(.red).interpolationMethod(.monotone).symbol { Circle().fill(.red).frame(width: 5) }
                                        }.frame(height: 160)
                                    }
                                }
                            }.padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
                            
                            // 业务构成
                            VStack(spacing: 20) {
                                VStack(alignment: .leading, spacing: 16) {
                                    Label("业务构成", systemImage: "chart.pie.fill").font(.headline)
                                    if caseTypeData.isEmpty {
                                        // 统一空状态
                                        ContentUnavailableView("无业务记录", systemImage: "chart.pie", description: Text("添加案件后自动分析"))
                                            .frame(height: 120)
                                    } else {
                                        HStack(alignment: .top, spacing: 20) {
                                            Chart(caseTypeData, id: \.type) { item in SectorMark(angle: .value("量", item.count), innerRadius: .ratio(0.6)).foregroundStyle(by: .value("类型", item.type)) }.frame(width: 100, height: 100).chartLegend(.hidden)
                                            VStack(spacing: 0) {
                                                ForEach(Array(caseTypeData.enumerated()), id: \.element.type) { index, item in
                                                    LegendRow(color: chartColor(index), name: item.type, value: "\(item.count)单")
                                                    if index < caseTypeData.count - 1 { Divider() }
                                                }
                                            }
                                        }
                                    }
                                }.padding(20).background(Color.white).cornerRadius(16)
                                
                                VStack(alignment: .leading, spacing: 16) {
                                    Label("成本结构", systemImage: "creditcard.fill").font(.headline)
                                    if costStructureData.isEmpty {
                                        // 统一空状态
                                        ContentUnavailableView("无支出记录", systemImage: "creditcard", description: Text("本期暂无成本支出"))
                                            .frame(height: 120)
                                    } else {
                                        HStack(alignment: .top, spacing: 20) {
                                            Chart(costStructureData, id: \.name) { item in SectorMark(angle: .value("金额", item.value), innerRadius: .ratio(0.6)).foregroundStyle(by: .value("项目", item.name)) }.frame(width: 100, height: 100).chartLegend(.hidden)
                                            VStack(spacing: 0) {
                                                ForEach(Array(costStructureData.enumerated()), id: \.element.name) { index, item in
                                                    LegendRow(color: chartColor(index + 3), name: item.name, value: "¥\(Int(item.value))")
                                                    if index < costStructureData.count - 1 { Divider() }
                                                }
                                            }
                                        }
                                    }
                                }.padding(20).background(Color.white).cornerRadius(16)
                            }.padding(.horizontal)
                            
                            // 金牌项目
                            VStack(alignment: .leading, spacing: 16) {
                                Label("金牌项目 (本期营收)", systemImage: "crown.fill").font(.headline).foregroundStyle(.yellow)
                                VStack(spacing: 0) {
                                    if rankingData.revenue.isEmpty {
                                        // 统一空状态
                                        ContentUnavailableView("暂无营收项目", systemImage: "trophy", description: Text("加油！创造更多价值"))
                                            .frame(height: 120)
                                    } else {
                                        ForEach(Array(rankingData.revenue.prefix(10).enumerated()), id: \.element.caseID) { index, item in
                                            if let c = findCase(by: item.caseID) {
                                                NavigationLink(destination: ReceiptView(legalCase: c)) {
                                                    HStack {
                                                        Text("\(index + 1)").font(.headline).foregroundStyle(index < 3 ? .orange : .secondary).frame(width: 24)
                                                        VStack(alignment: .leading, spacing: 2) {
                                                            Text(item.name).font(.subheadline).bold().foregroundStyle(.primary).lineLimit(1)
                                                            Text(c.caseType).font(.system(size: 10)).padding(.horizontal, 4).padding(.vertical, 2).background(Color.gray.opacity(0.1)).cornerRadius(4).foregroundStyle(.secondary)
                                                        }
                                                        Spacer()
                                                        Text("¥\(Int(item.value))").font(.subheadline).monospaced().bold().foregroundStyle(.green)
                                                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.gray.opacity(0.5))
                                                    }.padding(.vertical, 12).contentShape(Rectangle())
                                                }.buttonStyle(.plain)
                                                if index < min(rankingData.revenue.count, 10) - 1 { Divider() }
                                            }
                                        }
                                    }
                                }
                            }.padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
                            Color.clear.frame(height: 50)
                        }.padding(.top)
                    }
                } else {
                    VStack(spacing: 24) {
                        Spacer()
                        Image(systemName: "lock.shield.fill").font(.system(size: 80)).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                        VStack(spacing: 12) {
                            Text("数据决策 Pro").font(.title).bold()
                            Text("解锁全维度分析及可视化报表。").font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal)
                        }
                        Button { withAnimation { isVIPUser = true } } label: {
                            Text("解锁 Pro 功能").font(.headline).frame(maxWidth: .infinity).padding().background(Color(red: 0.11, green: 0.11, blue: 0.12)).foregroundStyle(.white).clipShape(Capsule())
                        }.padding(.horizontal, 40)
                        Spacer()
                    }.background(Color.white)
                }
            }.navigationTitle("数据决策").navigationBarTitleDisplayMode(.inline)
        }
    }
    
    // MARK: - 计算逻辑与辅助方法
    
    func findCase(by id: PersistentIdentifier) -> LegalCase? { allCases.first { $0.persistentModelID == id } }
    
    func chartColor(_ index: Int) -> Color {
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .yellow, .teal]
        return colors[index % colors.count]
    }
    
    var filterSection: some View {
        VStack(spacing: 12) {
            Picker("周期", selection: $selectedPeriod) {
                ForEach(PeriodType.allCases, id: \.self) { type in Text(type.rawValue).tag(type) }
            }.pickerStyle(.segmented)
            if selectedPeriod != .all {
                HStack {
                    Menu {
                        ForEach(years, id: \.self) { y in Button("\(y)年") { selectedYear = y } }
                    } label: { FilterChip(text: "\(selectedYear)年", icon: "calendar") }
                    
                    if selectedPeriod == .quarter {
                        Menu {
                            ForEach(quarters, id: \.self) { q in Button("第 \(q) 季度") { selectedQuarter = q } }
                        } label: { FilterChip(text: "Q\(selectedQuarter)", icon: "chart.pie") }
                    }
                    
                    if selectedPeriod == .month {
                        Menu {
                            ForEach(months, id: \.self) { m in Button("\(m)月") { selectedMonth = m } }
                        } label: { FilterChip(text: "\(selectedMonth)月", icon: "moon.stars") }
                    }
                }
            }
        }.padding(.horizontal).padding(.top, 10)
    }
    
    var intervals: (current: (start: Date, end: Date), previous: (start: Date, end: Date)) {
        let calendar = Calendar.current
        var components = DateComponents(); components.year = selectedYear
        let currentStart: Date, currentEnd: Date, prevStart: Date, prevEnd: Date
        switch selectedPeriod {
        case .all:
            currentStart = calendar.date(from: DateComponents(year: 2023))!; currentEnd = Date(); prevStart = currentStart; prevEnd = currentEnd
        case .year:
            currentStart = calendar.date(from: components)!; currentEnd = calendar.date(byAdding: .year, value: 1, to: currentStart)!; prevStart = calendar.date(byAdding: .year, value: -1, to: currentStart)!; prevEnd = currentStart
        case .quarter:
            components.month = (selectedQuarter - 1) * 3 + 1; currentStart = calendar.date(from: components)!; currentEnd = calendar.date(byAdding: .month, value: 3, to: currentStart)!; prevStart = calendar.date(byAdding: .month, value: -3, to: currentStart)!; prevEnd = currentStart
        case .month:
            components.month = selectedMonth; currentStart = calendar.date(from: components)!; currentEnd = calendar.date(byAdding: .month, value: 1, to: currentStart)!; prevStart = calendar.date(byAdding: .month, value: -1, to: currentStart)!; prevEnd = currentStart
        }
        return ((currentStart, currentEnd), (prevStart, prevEnd))
    }
    
    var metrics: (current: DashboardMetrics, growth: DashboardMetrics) {
        let curI = intervals.current; let preI = intervals.previous
        let curItems = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end }
        let preItems = allFlowItems.filter { $0.date >= preI.start && $0.date < preI.end }
        let c = calculateMetrics(for: curItems); let p = calculateMetrics(for: preItems)
        func g(_ n: Double, _ o: Double) -> Double { o == 0 ? 0 : (n - o) / abs(o) }
        return (c, DashboardMetrics(income: g(c.income, p.income), expense: g(c.expense, p.expense), profit: g(c.profit, p.profit), hours: g(c.hours, p.hours), margin: g(c.margin, p.margin), hourlyRate: g(c.hourlyRate, p.hourlyRate)))
    }
    
    func calculateMetrics(for items: [FlowItem]) -> DashboardMetrics {
        let inc = items.filter { $0.type == .income }.reduce(0) { $0 + $1.value }
        let exp = items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }
        let hrs = items.filter { $0.type == .time }.reduce(0) { $0 + $1.value }
        let prf = inc - exp
        return DashboardMetrics(income: inc, expense: exp, profit: prf, hours: hrs, margin: inc > 0 ? prf/inc : 0, hourlyRate: hrs > 0 ? prf/hrs : 0)
    }
    
    var chartData: [ChartPoint] {
        let calendar = Calendar.current; var result: [ChartPoint] = []; let interval = intervals.current; let now = Date()
        let step: Calendar.Component = (selectedPeriod == .month) ? .day : (selectedPeriod == .all ? .year : .month)
        var cursor = interval.start
        while cursor < interval.end && cursor <= now {
            let next = calendar.date(byAdding: step, value: (selectedPeriod == .month ? 7 : 1), to: cursor)!
            let items = allFlowItems.filter { $0.date >= cursor && $0.date < next }
            let inc = items.filter { $0.type == .income }.reduce(0) { $0 + $1.value }
            let exp = items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }
            let f = DateFormatter(); f.dateFormat = (selectedPeriod == .all ? "yyyy" : (selectedPeriod == .month ? "W周" : "M月"))
            result.append(ChartPoint(label: f.string(from: cursor), income: inc, expense: exp))
            cursor = next
        }
        return result
    }
    
    struct ChartPoint: Identifiable { var id = UUID(); var label: String; var income: Double; var expense: Double }
    
    struct RankItem { var caseID: PersistentIdentifier; var name: String; var value: Double }
    
    var rankingData: (revenue: [RankItem], nothing: Bool) {
        let curI = intervals.current
        let items = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end }
        let grouped = Dictionary(grouping: items, by: { $0.legalCase })
        var revs: [RankItem] = []
        for (lc, its) in grouped {
            guard let c = lc else { continue }
            let inc = its.filter { $0.type == .income }.reduce(0) { $0 + $1.value }
            if inc > 0 { revs.append(RankItem(caseID: c.persistentModelID, name: c.name, value: inc)) }
        }
        return (revs.sorted { $0.value > $1.value }, revs.isEmpty)
    }
    
    var caseTypeData: [(type: String, count: Int)] {
        let curI = intervals.current
        let cases = allCases.filter { $0.createDate >= curI.start && $0.createDate < curI.end }
        return Dictionary(grouping: cases, by: { $0.caseType }).map { ($0, $1.count) }.sorted { $0.1 > $1.1 }
    }
    
    var costStructureData: [(name: String, value: Double)] {
        let curI = intervals.current
        let costs = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end && $0.type == .cost }
        return Dictionary(grouping: costs, by: { $0.name }).map { ($0, $1.reduce(0){$0 + $1.value}) }.sorted { $0.1 > $1.1 }
    }
}

// MARK: - 辅助子组件

struct FilterChip: View {
    let text: String; let icon: String
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption)
            Text(text).font(.subheadline).bold()
            Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Color.white).cornerRadius(20)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        .foregroundStyle(.primary)
    }
}

struct StatCard: View {
    let title: String; let value: String; let color: Color
    var growth: Double? = nil; var showGrowth: Bool = false; var inverseGrowthColor: Bool = false
    
    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(.headline, design: .monospaced)).bold().foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
            if showGrowth, let g = growth {
                HStack(spacing: 2) {
                    Image(systemName: g >= 0 ? "arrow.up" : "arrow.down")
                    Text(String(format: "%.1f%%", abs(g * 100)))
                }
                .font(.system(size: 9))
                .foregroundStyle(g >= 0 ? (inverseGrowthColor ? .green : .red) : (inverseGrowthColor ? .red : .green))
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(color.opacity(0.05)).cornerRadius(10)
    }
}

struct LegendRow: View {
    let color: Color; let name: String; let value: String
    var body: some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(name).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline).bold().monospaced()
        }
        .padding(.vertical, 8)
    }
}
