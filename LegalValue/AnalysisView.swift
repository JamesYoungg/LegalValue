import SwiftUI
import SwiftData
import Charts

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
                            
                            // 资金全景
                            VStack(spacing: 20) {
                                HStack {
                                    Label("资金全景", systemImage: "yensign.square.fill").font(.headline).foregroundStyle(.black)
                                    Spacer()
                                    if selectedPeriod != .all { Text("较上期变动").font(.caption2).foregroundStyle(.secondary) }
                                }
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                    StatCard(title: "总营收", value: "¥\(Int(metrics.current.income).formatted())", color: .green, growth: metrics.growth.income, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "总支出", value: "¥\(Int(metrics.current.expense).formatted())", color: .red, growth: metrics.growth.expense, showGrowth: selectedPeriod != .all, inverseGrowthColor: true)
                                    StatCard(title: "净利润", value: "¥\(Int(metrics.current.profit).formatted())", color: metrics.current.profit >= 0 ? .black : .red, growth: metrics.growth.profit, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "利润率", value: String(format: "%.1f%%", metrics.current.margin * 100), color: .blue, growth: metrics.growth.margin, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "工时投入", value: "\(Int(metrics.current.hours))h", color: .orange, growth: metrics.growth.hours, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "平均时薪", value: "¥\(Int(metrics.current.hourlyRate))", color: .purple, growth: metrics.growth.hourlyRate, showGrowth: selectedPeriod != .all)
                                }
                                Divider()
                                // 趋势图
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("营收趋势", systemImage: "chart.line.uptrend.xyaxis").font(.subheadline).bold().foregroundStyle(.green)
                                    if chartData.isEmpty { ContentUnavailableView("无数据", systemImage: "chart.xyaxis.line").frame(height: 150) } else {
                                        Chart(chartData) { item in
                                            AreaMark(x: .value("时间", item.label), y: .value("收入", item.income)).foregroundStyle(LinearGradient(colors: [.green.opacity(0.2), .clear], startPoint: .top, endPoint: .bottom)).interpolationMethod(.monotone)
                                            LineMark(x: .value("时间", item.label), y: .value("收入", item.income)).foregroundStyle(.green).interpolationMethod(.monotone).symbol { Circle().fill(.green).frame(width: 5) }
                                        }.frame(height: 160)
                                    }
                                }
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("支出趋势", systemImage: "chart.line.downtrend.xyaxis").font(.subheadline).bold().foregroundStyle(.red)
                                    if chartData.isEmpty { ContentUnavailableView("无数据", systemImage: "chart.xyaxis.line").frame(height: 150) } else {
                                        Chart(chartData) { item in
                                            AreaMark(x: .value("时间", item.label), y: .value("支出", item.expense)).foregroundStyle(LinearGradient(colors: [.red.opacity(0.2), .clear], startPoint: .top, endPoint: .bottom)).interpolationMethod(.monotone)
                                            LineMark(x: .value("时间", item.label), y: .value("支出", item.expense)).foregroundStyle(.red).interpolationMethod(.monotone).symbol { Circle().fill(.red).frame(width: 5) }
                                        }.frame(height: 160)
                                    }
                                }
                            }.padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
                            
                            // 业务与成本 (全量列表)
                            VStack(spacing: 20) {
                                VStack(alignment: .leading, spacing: 16) {
                                    Label("业务构成", systemImage: "chart.pie.fill").font(.headline)
                                    if caseTypeData.isEmpty { Color.clear.frame(height: 50).overlay(Text("无数据").font(.caption).foregroundStyle(.secondary)) } else {
                                        HStack(alignment: .top, spacing: 20) {
                                            Chart(caseTypeData, id: \.type) { item in SectorMark(angle: .value("量", item.count), innerRadius: .ratio(0.6)).foregroundStyle(by: .value("类型", item.type)) }.frame(width: 100, height: 100).chartLegend(.hidden)
                                            VStack(spacing: 0) { ForEach(Array(caseTypeData.enumerated()), id: \.element.type) { index, item in LegendRow(color: chartColor(index), name: item.type, value: "\(item.count)单"); if index < caseTypeData.count - 1 { Divider() } } }
                                        }
                                    }
                                }.padding(20).background(Color.white).cornerRadius(16)
                                VStack(alignment: .leading, spacing: 16) {
                                    Label("成本结构", systemImage: "creditcard.fill").font(.headline)
                                    if costStructureData.isEmpty { Color.clear.frame(height: 50).overlay(Text("无支出").font(.caption).foregroundStyle(.secondary)) } else {
                                        HStack(alignment: .top, spacing: 20) {
                                            Chart(costStructureData, id: \.name) { item in SectorMark(angle: .value("金额", item.value), innerRadius: .ratio(0.6)).foregroundStyle(by: .value("项目", item.name)) }.frame(width: 100, height: 100).chartLegend(.hidden)
                                            VStack(spacing: 0) { ForEach(Array(costStructureData.enumerated()), id: \.element.name) { index, item in LegendRow(color: chartColor(index + 3), name: item.name, value: "¥\(Int(item.value))"); if index < costStructureData.count - 1 { Divider() } } }
                                        }
                                    }
                                }.padding(20).background(Color.white).cornerRadius(16)
                            }.padding(.horizontal)
                            
                            // 金牌项目
                            VStack(alignment: .leading, spacing: 16) {
                                Label("金牌项目 (本期营收)", systemImage: "crown.fill").font(.headline).foregroundStyle(.yellow)
                                VStack(spacing: 0) {
                                    if rankingData.revenue.isEmpty { Text("本期暂无营收").font(.caption).padding() }
                                    ForEach(Array(rankingData.revenue.prefix(10).enumerated()), id: \.element.caseID) { index, item in
                                        if let c = findCase(by: item.caseID) {
                                            NavigationLink(destination: ReceiptView(legalCase: c)) {
                                                HStack {
                                                    Text("\(index + 1)").font(.headline).foregroundStyle(index < 3 ? .orange : .secondary).frame(width: 24)
                                                    VStack(alignment: .leading, spacing: 2) { Text(item.name).font(.subheadline).bold().foregroundStyle(.primary).lineLimit(1); Text(c.caseType).font(.system(size: 10)).padding(.horizontal, 4).padding(.vertical, 2).background(Color.gray.opacity(0.1)).cornerRadius(4).foregroundStyle(.secondary) }
                                                    Spacer(); Text("¥\(Int(item.value))").font(.subheadline).monospaced().bold().foregroundStyle(.green); Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.gray.opacity(0.5))
                                                }.padding(.vertical, 12).contentShape(Rectangle())
                                            }.buttonStyle(.plain)
                                            if index < min(rankingData.revenue.count, 10) - 1 { Divider() }
                                        }
                                    }
                                }
                            }.padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
                            Color.clear.frame(height: 50)
                        }.padding(.top)
                    }
                } else {
                    VStack(spacing: 24) { Spacer(); Image(systemName: "lock.shield.fill").font(.system(size: 80)).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)).shadow(radius: 10); VStack(spacing: 12) { Text("数据决策 Pro").font(.title).bold(); Text("解锁全维度分析、周度/月度视图及可视化报表。").font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal) }; Button { withAnimation { isVIPUser = true } } label: { Text("解锁 Pro 功能").font(.headline).frame(maxWidth: .infinity).padding().background(Color(red: 0.11, green: 0.11, blue: 0.12)).foregroundStyle(.white).clipShape(Capsule()) }.padding(.horizontal, 40).padding(.top, 20); Spacer() }.background(Color.white)
                }
            }.navigationTitle("数据决策").navigationBarTitleDisplayMode(.inline)
        }
    }
    
    func findCase(by id: PersistentIdentifier) -> LegalCase? { allCases.first { $0.persistentModelID == id } }
    func chartColor(_ index: Int) -> Color { let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .yellow, .teal]; return colors[index % colors.count] }
    
    var filterSection: some View {
        VStack(spacing: 12) {
            Picker("周期", selection: $selectedPeriod) { ForEach(PeriodType.allCases, id: \.self) { type in Text(type.rawValue).tag(type) } }.pickerStyle(.segmented)
            if selectedPeriod != .all {
                HStack {
                    Menu { ForEach(years, id: \.self) { y in Button("\(y)年") { selectedYear = y } } } label: { FilterChip(text: "\(selectedYear)年", icon: "calendar") }
                    if selectedPeriod == .quarter { Menu { ForEach(quarters, id: \.self) { q in Button("第 \(q) 季度") { selectedQuarter = q } } } label: { FilterChip(text: "Q\(selectedQuarter)", icon: "chart.pie") } }
                    if selectedPeriod == .month { Menu { ForEach(months, id: \.self) { m in Button("\(m)月") { selectedMonth = m } } } label: { FilterChip(text: "\(selectedMonth)月", icon: "moon.stars") } }
                }.transition(.move(edge: .top).combined(with: .opacity))
            }
        }.padding(.horizontal).padding(.top, 10)
    }
    
    var intervals: (current: (start: Date, end: Date), previous: (start: Date, end: Date)) {
        let calendar = Calendar.current
        var components = DateComponents(); components.year = selectedYear
        let currentStart: Date, currentEnd: Date, prevStart: Date, prevEnd: Date
        switch selectedPeriod {
        case .all:
            let endYear = Calendar.current.component(.year, from: Date()); let startYear = endYear - 4
            currentStart = calendar.date(from: DateComponents(year: startYear))!; currentEnd = calendar.date(from: DateComponents(year: endYear + 1))!; prevStart = currentStart; prevEnd = currentEnd
        case .year:
            currentStart = calendar.date(from: components)!; currentEnd = calendar.date(byAdding: .year, value: 1, to: currentStart)!; prevStart = calendar.date(byAdding: .year, value: -1, to: currentStart)!; prevEnd = currentStart
        case .quarter:
            components.month = (selectedQuarter - 1) * 3 + 1; currentStart = calendar.date(from: components)!; currentEnd = calendar.date(byAdding: .month, value: 3, to: currentStart)!; prevStart = calendar.date(byAdding: .month, value: -3, to: currentStart)!; prevEnd = currentStart
        case .month:
            components.month = selectedMonth; currentStart = calendar.date(from: components)!; currentEnd = calendar.date(byAdding: .month, value: 1, to: currentStart)!; prevStart = calendar.date(byAdding: .month, value: -1, to: currentStart)!; prevEnd = currentStart
        }
        return ((currentStart, currentEnd), (prevStart, prevEnd))
    }
    
    var filteredFlowItems: [FlowItem] { let interval = intervals.current; return allFlowItems.filter { $0.date >= interval.start && $0.date < interval.end } }
    
    struct DashboardMetrics { var income: Double; var expense: Double; var profit: Double; var hours: Double; var margin: Double; var hourlyRate: Double }
    func calculateMetrics(for items: [FlowItem]) -> DashboardMetrics {
        let income = items.filter { $0.type == .income }.reduce(0) { $0 + $1.value }; let expense = items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }; let hours = items.filter { $0.type == .time }.reduce(0) { $0 + $1.value }
        let profit = income - expense; let margin = income > 0 ? (profit / income) : 0; let rate = hours > 0 ? (profit / hours) : 0
        return DashboardMetrics(income: income, expense: expense, profit: profit, hours: hours, margin: margin, hourlyRate: rate)
    }
    var metrics: (current: DashboardMetrics, growth: DashboardMetrics) {
        let currInterval = intervals.current; let prevInterval = intervals.previous
        let currItems = allFlowItems.filter { $0.date >= currInterval.start && $0.date < currInterval.end }; let prevItems = allFlowItems.filter { $0.date >= prevInterval.start && $0.date < prevInterval.end }
        let curr = calculateMetrics(for: currItems); let prev = calculateMetrics(for: prevItems)
        func growth(_ now: Double, _ old: Double) -> Double { old == 0 ? 0 : (now - old) / abs(old) }
        let growthMetrics = DashboardMetrics(income: growth(curr.income, prev.income), expense: growth(curr.expense, prev.expense), profit: growth(curr.profit, prev.profit), hours: growth(curr.hours, prev.hours), margin: growth(curr.margin, prev.margin), hourlyRate: growth(curr.hourlyRate, prev.hourlyRate))
        return (curr, growthMetrics)
    }
    
    struct ChartPoint: Identifiable { var id = UUID(); var label: String; var income: Double; var expense: Double }
    var chartData: [ChartPoint] {
        let calendar = Calendar.current; var result: [ChartPoint] = []; let interval = intervals.current; let now = Date()
        if selectedPeriod == .month {
            // [修复] 删除了无用的 startWeek
            for week in 1...6 {
                let items = filteredFlowItems.filter { calendar.component(.weekOfMonth, from: $0.date) == week }; let inc = items.filter { $0.type == .income }.reduce(0) { $0 + $1.value }; let exp = items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }
                if week <= 5 || inc > 0 || exp > 0 { result.append(ChartPoint(label: "第\(week)周", income: inc, expense: exp)) }
            }
        } else {
            let stepComponent: Calendar.Component = selectedPeriod == .all ? .year : .month; let format = selectedPeriod == .all ? "yyyy年" : "M月"
            var cursor = interval.start
            while cursor < interval.end {
                if cursor > now { break }; let nextCursor = calendar.date(byAdding: stepComponent, value: 1, to: cursor)!; let items = filteredFlowItems.filter { $0.date >= cursor && $0.date < nextCursor }
                let inc = items.filter { $0.type == .income }.reduce(0) { $0 + $1.value }; let exp = items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }
                let formatter = DateFormatter(); formatter.dateFormat = format; result.append(ChartPoint(label: formatter.string(from: cursor), income: inc, expense: exp))
                cursor = nextCursor
            }
        }
        return result
    }
    
    struct RankItem { var caseID: PersistentIdentifier; var name: String; var value: Double }
    struct RankingData { var revenue: [RankItem] }
    var rankingData: RankingData {
        let groupedItems = Dictionary(grouping: filteredFlowItems, by: { $0.legalCase }); var revs: [RankItem] = []
        for (legalCase, items) in groupedItems { guard let c = legalCase else { continue }; let inc = items.filter { $0.type == .income }.reduce(0) { $0 + $1.value }; if inc > 0 { revs.append(RankItem(caseID: c.persistentModelID, name: c.name, value: inc)) } }
        return RankingData(revenue: revs.sorted { $0.value > $1.value })
    }
    
    var caseTypeData: [(type: String, count: Int)] {
        let interval = intervals.current; let cases = allCases.filter { $0.createDate >= interval.start && $0.createDate < interval.end }; let grouped = Dictionary(grouping: cases, by: { $0.caseType })
        return grouped.map { ($0, $1.count) }.sorted { $0.1 > $1.1 }
    }
    var costStructureData: [(name: String, value: Double)] {
        let costs = filteredFlowItems.filter { $0.type == .cost }; let grouped = Dictionary(grouping: costs, by: { $0.name })
        return grouped.map { ($0, $1.reduce(0){$0 + $1.value}) }.sorted { $0.1 > $1.1 }
    }
}

// MARK: - 子组件
struct FilterChip: View {
    let text: String; let icon: String
    var body: some View { HStack(spacing: 4) { Image(systemName: icon).font(.caption); Text(text).font(.subheadline).bold(); Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary) }.padding(.horizontal, 12).padding(.vertical, 8).background(Color.white).cornerRadius(20).shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1).foregroundStyle(.primary) }
}

struct StatCard: View {
    let title: String; let value: String; let color: Color; var growth: Double? = nil; var showGrowth: Bool = false; var inverseGrowthColor: Bool = false
    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(.headline, design: .monospaced)).bold().foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
            if showGrowth, let g = growth {
                HStack(spacing: 2) { Image(systemName: g >= 0 ? "arrow.up" : "arrow.down"); Text(String(format: "%.1f%%", abs(g * 100))) }
                    .font(.system(size: 9)).foregroundStyle(growthColor(g)).padding(.top, 2)
            } else if showGrowth { Text("-").font(.system(size: 9)).foregroundStyle(.secondary).padding(.top, 2) }
        }.frame(maxWidth: .infinity).padding(.vertical, 12).background(color.opacity(0.05)).cornerRadius(10)
    }
    
    // [修复] 逻辑修正：不再有多余的 return
    func growthColor(_ g: Double) -> Color {
        return g >= 0 ? .red : .green // 统一逻辑：涨显示红色(符合A股习惯)
    }
}

struct LegendRow: View {
    let color: Color; let name: String; let value: String
    var body: some View {
        HStack { Circle().fill(color).frame(width: 8, height: 8); Text(name).font(.subheadline).foregroundStyle(.secondary); Spacer(); Text(value).font(.subheadline).bold().monospaced() }.padding(.vertical, 8)
    }
}
