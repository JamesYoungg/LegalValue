import SwiftUI
import SwiftData
import Charts

// 1. 独立指标模型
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
    // [删除] 移除了 allHearings 查询，因为庭审足迹模块已删除
    
    enum PeriodType: String, CaseIterable {
        case all = "全部", year = "年度", quarter = "季度", month = "月度"
    }
    
    @State private var selectedPeriod: PeriodType = .year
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
                            
                            let m = metrics
                            
                            // 1. 资金与效率全景
                            VStack(spacing: 16) {
                                HStack {
                                    Label("业务全景", systemImage: "yensign.square.fill").font(.headline).foregroundStyle(.black)
                                    Spacer()
                                    if selectedPeriod != .all { Text("较上期变动").font(.caption2).foregroundStyle(.secondary) }
                                }
                                
                                // 第一行：业绩总额
                                StatCard(
                                    title: "业绩总额",
                                    value: "¥\(Int(m.current.income).formatted())",
                                    icon: "chart.bar.fill",
                                    color: .black,
                                    growth: m.growth.income,
                                    showGrowth: selectedPeriod != .all,
                                    isFullWidth: true
                                )
                                
                                // 下方：2x2 网格
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                                    StatCard(title: "净利润", value: "¥\(Int(m.current.profit).formatted())", icon: "banknote", color: m.current.profit >= 0 ? Color(hex: "1B4D3E") : .red, growth: m.growth.profit, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "总支出", value: "¥\(Int(m.current.expense).formatted())", icon: "arrow.down.square", color: Color(hex: "C0392B"), growth: m.growth.expense, showGrowth: selectedPeriod != .all, inverseGrowthColor: true)
                                    StatCard(title: "工时投入", value: "\(Int(m.current.hours))h", icon: "clock", color: Color(hex: "475569"), growth: m.growth.hours, showGrowth: selectedPeriod != .all)
                                    StatCard(title: "平均时薪", value: "¥\(Int(m.current.hourlyRate))", icon: "hourglass", color: Color(hex: "475569"), growth: m.growth.hourlyRate, showGrowth: selectedPeriod != .all)
                                }
                                
                                Divider().padding(.vertical, 8)
                                
                                // A. 营收趋势图
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("营收趋势", systemImage: "chart.line.uptrend.xyaxis").font(.subheadline).bold().foregroundStyle(.black)
                                    if chartData.isEmpty {
                                        ContentUnavailableView("暂无数据", systemImage: "chart.xyaxis.line", description: Text("该周期内无记录")).frame(height: 150)
                                    } else {
                                        Chart(chartData) { item in
                                            AreaMark(x: .value("时间", item.date), y: .value("收入", item.income))
                                                .foregroundStyle(LinearGradient(colors: [.black.opacity(0.1), .clear], startPoint: .top, endPoint: .bottom))
                                                .interpolationMethod(.monotone)
                                            LineMark(x: .value("时间", item.date), y: .value("收入", item.income))
                                                .foregroundStyle(.black)
                                                .interpolationMethod(.monotone)
                                        }
                                        .frame(height: 160)
                                        .chartYAxis { AxisMarks(position: .leading) }
                                        .chartXAxis { smartXAxis }
                                        .chartXScale(domain: intervals.current.start ... intervals.current.end)
                                    }
                                }
                                
                                // B. 支出趋势图
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("支出趋势", systemImage: "chart.line.downtrend.xyaxis").font(.subheadline).bold().foregroundStyle(.secondary)
                                    if chartData.isEmpty {
                                        ContentUnavailableView("暂无数据", systemImage: "chart.xyaxis.line", description: Text("该周期内无记录")).frame(height: 150)
                                    } else {
                                        Chart(chartData) { item in
                                            AreaMark(x: .value("时间", item.date), y: .value("支出", item.expense))
                                                .foregroundStyle(LinearGradient(colors: [.gray.opacity(0.2), .clear], startPoint: .top, endPoint: .bottom))
                                                .interpolationMethod(.monotone)
                                            LineMark(x: .value("时间", item.date), y: .value("支出", item.expense))
                                                .foregroundStyle(.gray)
                                                .interpolationMethod(.monotone)
                                        }
                                        .frame(height: 160)
                                        .chartYAxis { AxisMarks(position: .leading) }
                                        .chartXAxis { smartXAxis }
                                        .chartXScale(domain: intervals.current.start ... intervals.current.end)
                                    }
                                }

                                // C. 工时趋势图 (改为折线平滑图)
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("工时投入趋势", systemImage: "clock.badge.checkmark.fill").font(.subheadline).bold().foregroundStyle(Color(hex: "475569"))
                                    if chartData.isEmpty || chartData.allSatisfy({ $0.hours == 0 }) {
                                        ContentUnavailableView("暂无工时记录", systemImage: "timer", description: Text("本期暂无投入工时记录")).frame(height: 150)
                                    } else {
                                        Chart(chartData) { item in
                                            AreaMark(x: .value("时间", item.date), y: .value("工时", item.hours))
                                                .foregroundStyle(LinearGradient(colors: [Color(hex: "475569").opacity(0.15), .clear], startPoint: .top, endPoint: .bottom))
                                                .interpolationMethod(.monotone)
                                            LineMark(x: .value("时间", item.date), y: .value("工时", item.hours))
                                                .foregroundStyle(Color(hex: "475569"))
                                                .interpolationMethod(.monotone)
                                        }
                                        .frame(height: 160)
                                        .chartYAxis { AxisMarks(position: .leading) }
                                        .chartXAxis { smartXAxis }
                                        .chartXScale(domain: intervals.current.start ... intervals.current.end)
                                    }
                                }
                            }
                            .padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
                            
                            // 2. 工作热力 (接案量)
                            VStack(alignment: .leading, spacing: 16) {
                                Label("工作热力 (接案量)", systemImage: "flame.fill").font(.headline).foregroundStyle(.orange)
                                if workHeatmapData.isEmpty {
                                    ContentUnavailableView("无接案记录", systemImage: "doc.append", description: Text("添加案件后显示")).frame(height: 120)
                                } else {
                                    Chart(workHeatmapData, id: \.date) { item in
                                        AreaMark(x: .value("时间", item.date), y: .value("数量", item.count))
                                            .interpolationMethod(.catmullRom)
                                            .foregroundStyle(LinearGradient(colors: [.orange, .red.opacity(0.8)], startPoint: .top, endPoint: .bottom))
                                        LineMark(x: .value("时间", item.date), y: .value("数量", item.count))
                                            .interpolationMethod(.catmullRom)
                                            .foregroundStyle(.orange)
                                            .lineStyle(StrokeStyle(lineWidth: 2))
                                    }
                                    .frame(height: 160)
                                    .padding(.horizontal, 5)
                                    .chartXAxis { smartXAxis }
                                    .chartXScale(domain: intervals.current.start ... intervals.current.end)
                                }
                            }
                            .padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
                            
                            // 3. 业务、工时与成本构成
                            VStack(spacing: 20) {
                                // A. 业务构成
                                VStack(alignment: .leading, spacing: 16) {
                                    Label("业务构成", systemImage: "chart.pie.fill").font(.headline)
                                    if caseTypeData.isEmpty {
                                        ContentUnavailableView("无业务记录", systemImage: "chart.pie", description: Text("添加案件后自动分析")).frame(height: 120)
                                    } else {
                                        HStack(alignment: .top, spacing: 20) {
                                            Chart(caseTypeData, id: \.type) { item in
                                                SectorMark(angle: .value("量", item.count), innerRadius: .ratio(0.6))
                                                    .foregroundStyle(by: .value("类型", item.type))
                                            }.frame(width: 100, height: 100).chartLegend(.hidden)
                                            VStack(spacing: 0) {
                                                ForEach(Array(caseTypeData.prefix(5).enumerated()), id: \.element.type) { index, item in
                                                    LegendRow(color: chartColor(index), name: item.type, value: "\(item.count)单")
                                                    if index < min(caseTypeData.count, 5) - 1 { Divider() }
                                                }
                                            }
                                        }
                                    }
                                }.padding(20).background(Color.white).cornerRadius(16)

                                // B. 工时结构 (新增)
                                VStack(alignment: .leading, spacing: 16) {
                                    Label("工时结构", systemImage: "timer.circle.fill").font(.headline).foregroundStyle(Color(hex: "475569"))
                                    if hourStructureData.isEmpty {
                                        ContentUnavailableView("无工时数据", systemImage: "timer", description: Text("记录工时后自动分析")).frame(height: 120)
                                    } else {
                                        HStack(alignment: .top, spacing: 20) {
                                            Chart(hourStructureData, id: \.type) { item in
                                                SectorMark(angle: .value("工时", item.value), innerRadius: .ratio(0.6))
                                                    .foregroundStyle(by: .value("类型", item.type))
                                            }.frame(width: 100, height: 100).chartLegend(.hidden)
                                            VStack(spacing: 0) {
                                                ForEach(Array(hourStructureData.prefix(5).enumerated()), id: \.element.type) { index, item in
                                                    LegendRow(color: chartColor(index + 5), name: item.type, value: "\(Int(item.value))h")
                                                    if index < min(hourStructureData.count, 5) - 1 { Divider() }
                                                }
                                            }
                                        }
                                    }
                                }.padding(20).background(Color.white).cornerRadius(16)
                                
                                // C. 成本结构
                                VStack(alignment: .leading, spacing: 16) {
                                    Label("成本结构", systemImage: "creditcard.fill").font(.headline)
                                    if costStructureData.isEmpty {
                                        ContentUnavailableView("无支出记录", systemImage: "creditcard", description: Text("本期暂无成本支出")).frame(height: 120)
                                    } else {
                                        HStack(alignment: .top, spacing: 20) {
                                            Chart(costStructureData, id: \.name) { item in
                                                SectorMark(angle: .value("金额", item.value), innerRadius: .ratio(0.6))
                                                    .foregroundStyle(by: .value("项目", item.name))
                                            }.frame(width: 100, height: 100).chartLegend(.hidden)
                                            VStack(spacing: 0) {
                                                ForEach(Array(costStructureData.prefix(5).enumerated()), id: \.element.name) { index, item in
                                                    LegendRow(color: chartColor(index + 3), name: item.name, value: "¥\(Int(item.value))")
                                                    if index < min(costStructureData.count, 5) - 1 { Divider() }
                                                }
                                            }
                                        }
                                    }
                                }.padding(20).background(Color.white).cornerRadius(16)
                            }.padding(.horizontal)
                            
                            // 4. 金牌项目
                            VStack(alignment: .leading, spacing: 16) {
                                Label("金牌项目 (本期营收)", systemImage: "crown.fill").font(.headline).foregroundStyle(.yellow)
                                VStack(spacing: 0) {
                                    if rankingData.revenue.isEmpty {
                                        ContentUnavailableView("暂无营收项目", systemImage: "trophy", description: Text("加油！创造更多价值")).frame(height: 120)
                                    } else {
                                        ForEach(Array(rankingData.revenue.prefix(5).enumerated()), id: \.element.caseID) { index, item in
                                            if let c = findCase(by: item.caseID) {
                                                NavigationLink(destination: ReceiptView(legalCase: c)) {
                                                    HStack {
                                                        Text("\(index + 1)")
                                                            .font(.headline)
                                                            .foregroundStyle(index < 3 ? .orange : .secondary)
                                                            .frame(width: 24)
                                                        
                                                        VStack(alignment: .leading, spacing: 2) {
                                                            Text(item.name)
                                                                .font(.subheadline)
                                                                .bold()
                                                                .foregroundStyle(.primary)
                                                                .lineLimit(1)
                                                            Text(c.caseType)
                                                                .font(.system(size: 10))
                                                                .padding(.horizontal, 4)
                                                                .padding(.vertical, 2)
                                                                .background(Color.gray.opacity(0.1))
                                                                .cornerRadius(4)
                                                                .foregroundStyle(.secondary)
                                                        }
                                                        
                                                        Spacer()
                                                        
                                                        Text("¥\(Int(item.value))")
                                                            .font(.subheadline)
                                                            .monospaced()
                                                            .bold()
                                                            .foregroundStyle(.green)
                                                        
                                                        Image(systemName: "chevron.right")
                                                            .font(.caption2)
                                                            .foregroundStyle(.gray.opacity(0.5))
                                                    }
                                                    .padding(.vertical, 12)
                                                    .contentShape(Rectangle())
                                                }
                                                .buttonStyle(.plain)
                                                
                                                if index < min(rankingData.revenue.count, 5) - 1 { Divider() }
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
    
    // MARK: - 智能 X 轴
    @AxisContentBuilder
    var smartXAxis: some AxisContent {
        switch selectedPeriod {
        case .year:
            AxisMarks(values: [calendarDate(month: 3), calendarDate(month: 6), calendarDate(month: 9)]) {
                AxisValueLabel(format: .dateTime.month(.defaultDigits))
                AxisTick()
            }
        case .quarter:
            let startM = (selectedQuarter - 1) * 3 + 1
            AxisMarks(values: [calendarDate(month: startM), calendarDate(month: startM + 1), calendarDate(month: startM + 2)]) {
                AxisValueLabel(format: .dateTime.month(.defaultDigits))
                AxisGridLine()
            }
        case .month:
            AxisMarks(values: [calendarDate(day: 1), calendarDate(day: 8), calendarDate(day: 15), calendarDate(day: 22)]) { value in
                if let date = value.as(Date.self) {
                    let d = Calendar.current.component(.day, from: date)
                    AxisValueLabel("\(d)日")
                }
            }
        case .all:
            AxisMarks(values: .stride(by: .year, count: 1)) { _ in AxisValueLabel(format: .dateTime.year()) }
        }
    }
    
    func calendarDate(month: Int) -> Date {
        var comps = DateComponents(year: selectedYear, month: month, day: 1)
        return Calendar.current.date(from: comps) ?? Date()
    }
    func calendarDate(day: Int) -> Date {
        var comps = DateComponents(year: selectedYear, month: selectedMonth, day: day)
        return Calendar.current.date(from: comps) ?? Date()
    }
    
    // MARK: - 数据处理逻辑
    func findCase(by id: PersistentIdentifier) -> LegalCase? { allCases.first { $0.persistentModelID == id } }
    func chartColor(_ index: Int) -> Color { [.blue, .green, .orange, .purple, .pink, .yellow, .teal][index % 7] }
    
    var filterSection: some View {
        VStack(spacing: 12) {
            Picker("周期", selection: $selectedPeriod) {
                ForEach(PeriodType.allCases, id: \.self) { type in Text(type.rawValue).tag(type) }
            }.pickerStyle(.segmented)
            if selectedPeriod != .all {
                HStack {
                    Menu { ForEach(years, id: \.self) { y in Button("\(y)年") { selectedYear = y } }
                    } label: { FilterChip(text: "\(selectedYear)年", icon: "calendar") }
                    if selectedPeriod == .quarter {
                        Menu { ForEach(quarters, id: \.self) { q in Button("第 \(q) 季度") { selectedQuarter = q } }
                        } label: { FilterChip(text: "Q\(selectedQuarter)", icon: "chart.pie") }
                    }
                    if selectedPeriod == .month {
                        Menu { ForEach(months, id: \.self) { m in Button("\(m)月") { selectedMonth = m } }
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
    
    struct TimeSeriesPoint: Identifiable { var id = UUID(); var date: Date; var income: Double = 0; var expense: Double = 0; var hours: Double = 0; var count: Int = 0 }
    
    var normalizedTimeSeries: [TimeSeriesPoint] {
        let calendar = Calendar.current
        let interval = intervals.current
        let step: Calendar.Component = (selectedPeriod == .month) ? .day : (selectedPeriod == .all ? .year : .month)
        var points: [TimeSeriesPoint] = []
        var cursor = interval.start
        let today = Date()
        let flowItems = allFlowItems.filter { $0.date >= interval.start && $0.date < interval.end }
        let cases = allCases.filter { $0.createDate >= interval.start && $0.createDate < interval.end }
        while cursor < interval.end {
            if cursor > today { break }
            let next = calendar.date(byAdding: step, value: 1, to: cursor)!
            let segmentFlows = flowItems.filter { $0.date >= cursor && $0.date < next }
            let inc = segmentFlows.filter { $0.type == .income }.reduce(0) { $0 + $1.value }
            let exp = segmentFlows.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }
            let hrs = segmentFlows.filter { $0.type == .time }.reduce(0) { $0 + $1.value }
            let segmentCases = cases.filter { $0.createDate >= cursor && $0.createDate < next }
            points.append(TimeSeriesPoint(date: cursor, income: inc, expense: exp, hours: hrs, count: segmentCases.count))
            cursor = next
        }
        return points
    }
    
    var chartData: [TimeSeriesPoint] { normalizedTimeSeries }
    var workHeatmapData: [TimeSeriesPoint] { normalizedTimeSeries }
    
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

    var hourStructureData: [(type: String, value: Double)] {
        let curI = intervals.current
        let timeItems = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end && $0.type == .time }
        let grouped = Dictionary(grouping: timeItems, by: { $0.legalCase?.caseType ?? "其他" })
        return grouped.map { ($0, $1.reduce(0){$0 + $1.value}) }.sorted { $0.1 > $1.1 }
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

enum StatCardStyle { case standard; case highlighted }

struct StatCard: View {
    let title: String; let value: String; let icon: String; let color: Color
    var growth: Double? = nil; var showGrowth: Bool = false; var inverseGrowthColor: Bool = false; var style: StatCardStyle = .standard; var isFullWidth: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon).font(.caption).foregroundStyle(style == .highlighted || isFullWidth ? .white.opacity(0.9) : color)
                    .padding(6).background(style == .highlighted || isFullWidth ? .white.opacity(0.2) : color.opacity(0.1)).clipShape(Circle())
                Text(title).font(.subheadline).fontWeight(.medium).foregroundStyle(style == .highlighted || isFullWidth ? .white.opacity(0.9) : .secondary)
                Spacer()
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(value).font(.system(isFullWidth ? .largeTitle : .title2, design: .rounded)).fontWeight(.bold).foregroundStyle(style == .highlighted || isFullWidth ? .white : color).lineLimit(1).minimumScaleFactor(0.5)
                if showGrowth, let g = growth {
                    HStack(spacing: 4) {
                        Image(systemName: g >= 0 ? "arrow.up" : "arrow.down")
                        Text(String(format: "%.1f%%", abs(g * 100)))
                        Text("较上期")
                    }
                    .font(.system(size: 11, weight: .bold)).padding(.horizontal, 8).padding(.vertical, 4)
                    .background(growthBgColor(g)).foregroundStyle(growthTextColor(g)).clipShape(Capsule())
                }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(backgroundView).cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(isFullWidth ? Color.clear : Color.gray.opacity(0.1), lineWidth: 1))
        .shadow(color: (isFullWidth || style == .highlighted) ? color.opacity(0.3) : Color.black.opacity(0.03), radius: 8, x: 0, y: 4)
    }
    
    @ViewBuilder var backgroundView: some View {
        if isFullWidth || style == .highlighted { color } else { Color.white }
    }
    
    func growthBgColor(_ g: Double) -> Color {
        if isFullWidth || style == .highlighted { return .white.opacity(0.2) }
        let isPositive = inverseGrowthColor ? g < 0 : g >= 0
        return isPositive ? Color.green.opacity(0.1) : Color.red.opacity(0.1)
    }
    
    func growthTextColor(_ g: Double) -> Color {
        if isFullWidth || style == .highlighted { return .white }
        let isPositive = inverseGrowthColor ? g < 0 : g >= 0
        return isPositive ? .green : .red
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

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(.sRGB, red: Double(r)/255, green: Double(g)/255, blue: Double(b)/255, opacity: Double(a)/255)
    }
}
