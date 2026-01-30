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
    
    enum PeriodType: String, CaseIterable {
        case all = "全部", year = "年度", quarter = "季度", month = "月度"
    }
    
    @State private var selectedPeriod: PeriodType = .year
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var selectedQuarter: Int = (Calendar.current.component(.month, from: Date()) - 1) / 3 + 1
    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())
    
    // MARK: - 性能优化：计算结果缓存
    @State private var cachedMetrics: (current: DashboardMetrics, growth: DashboardMetrics)?
    @State private var cachedChartData: [TimeSeriesPoint] = []
    @State private var cachedWorkHeatmapData: [TimeSeriesPoint] = []
    @State private var cachedCaseTypeData: [(type: String, count: Int)] = []
    @State private var cachedHourStructureData: [(type: String, value: Double)] = []
    @State private var cachedCostStructureData: [(name: String, value: Double)] = []
    @State private var cachedRankingData: (revenue: [RankItem], nothing: Bool) = ([], true)
    
    // MARK: - 核心修复：预渲染图片缓存
    // 只要这个变量有值，导出按钮就会点亮，且导出的图片绝对不是空白的
    @State private var cachedUIImage: UIImage?
    
    // MARK: - 数据源定义
    let years = Array((2023...2030).reversed())
    let quarters = [1, 2, 3, 4]
    let months = Array(1...12)
    
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.97)
    
    var body: some View {
        NavigationStack {
            ZStack {
                paperWhite.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // MARK: - 1. 顶部控制台 (传入 cachedUIImage)
                    ControlDeck(
                        selectedPeriod: $selectedPeriod,
                        selectedYear: $selectedYear,
                        selectedQuarter: $selectedQuarter,
                        selectedMonth: $selectedMonth,
                        exportImage: cachedUIImage, // 传入预生成的图片
                        years: years,
                        quarters: quarters,
                        months: months
                    )
                    .padding(.bottom, 10)
                    .background(paperWhite)
                    .zIndex(1)
                    
                    ScrollView {
                        VStack(spacing: 24) {
                            // 实时预览视图 (使用缓存数据)
                            if let metrics = cachedMetrics {
                                ReportTemplateView(
                                    metrics: metrics,
                                    chartData: cachedChartData,
                                    workHeatmapData: cachedWorkHeatmapData,
                                    caseTypeData: cachedCaseTypeData,
                                    hourStructureData: cachedHourStructureData,
                                    costStructureData: cachedCostStructureData,
                                    rankingData: cachedRankingData,
                                    selectedPeriod: selectedPeriod,
                                    intervals: intervals,
                                    smartXAxis: smartXAxis,
                                    findCase: findCase
                                )
                            } else {
                                ProgressView("加载中...")
                                    .frame(maxWidth: .infinity, minHeight: 400)
                            }
                        }
                        .padding(.bottom, 40)
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            
            // MARK: - 性能优化：统一的数据更新入口
            .task(id: "\(selectedPeriod)-\(selectedYear)-\(selectedQuarter)-\(selectedMonth)") {
                updateAllCachedData()
            }
            .onAppear {
                // 首次进入时，给予 Charts 引擎 0.5秒 的布局时间
                Task {
                    try? await Task.sleep(nanoseconds: 500 * 1_000_000) // 0.5s
                    updateAllCachedData()
                }
            }
        }
    }
    
    // MARK: - 性能优化：统一数据计算与缓存
    @MainActor
    private func updateAllCachedData() {
        // 一次性计算所有数据并缓存，避免重复计算
        cachedMetrics = computeMetrics()
        cachedChartData = computeNormalizedTimeSeries()
        cachedWorkHeatmapData = cachedChartData  // 工作热力图使用相同数据
        cachedCaseTypeData = computeCaseTypeData()
        cachedHourStructureData = computeHourStructureData()
        cachedCostStructureData = computeCostStructureData()
        cachedRankingData = computeRankingData()
        
        // 数据更新后，重新生成导出图片
        generateSnapshot()
    }
    
    // MARK: - 核心修复：快照生成逻辑（使用缓存数据）
    @MainActor
    private func generateSnapshot() {
        // 使用已缓存的数据，无需重新计算
        guard let metrics = cachedMetrics else { return }
        
        // 创建用于渲染的静态 View
        let contentToExport = ReportTemplateView(
            metrics: metrics,
            chartData: cachedChartData,
            workHeatmapData: cachedWorkHeatmapData,
            caseTypeData: cachedCaseTypeData,
            hourStructureData: cachedHourStructureData,
            costStructureData: cachedCostStructureData,
            rankingData: cachedRankingData,
            selectedPeriod: selectedPeriod,
            intervals: intervals,
            smartXAxis: smartXAxis,
            findCase: findCase
        )
        .frame(width: 375)
        .background(Color(red: 0.96, green: 0.96, blue: 0.97))
        .environment(\.colorScheme, .light)
        
        let renderer = ImageRenderer(content: contentToExport)
        renderer.scale = UIScreen.main.scale
        renderer.proposedSize = .init(width: 375, height: nil)
        
        if let image = renderer.uiImage {
            self.cachedUIImage = image
        }
    }
    
    // MARK: - 数据计算逻辑 (重构为独立函数)
    
    func computeMetrics() -> (current: DashboardMetrics, growth: DashboardMetrics) {
        let curI = intervals.current
        let preI = intervals.previous
        let curItems = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end }
        let preItems = allFlowItems.filter { $0.date >= preI.start && $0.date < preI.end }
        let c = calculateMetrics(for: curItems)
        let p = calculateMetrics(for: preItems)
        func g(_ n: Double, _ o: Double) -> Double { o == 0 ? 0 : (n - o) / abs(o) }
        return (c, DashboardMetrics(income: g(c.income, p.income), expense: g(c.expense, p.expense), profit: g(c.profit, p.profit), hours: g(c.hours, p.hours), margin: g(c.margin, p.margin), hourlyRate: g(c.hourlyRate, p.hourlyRate)))
    }
    
    func computeNormalizedTimeSeries() -> [TimeSeriesPoint] {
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
            points.append(TimeSeriesPoint(
                date: cursor,
                income: segmentFlows.filter { $0.type == .income }.reduce(0) { $0 + $1.value },
                expense: segmentFlows.filter { $0.type == .cost }.reduce(0) { $0 + $1.value },
                hours: segmentFlows.filter { $0.type == .time }.reduce(0) { $0 + $1.value },
                count: cases.filter { $0.createDate >= cursor && $0.createDate < next }.count
            ))
            cursor = next
        }
        return points
    }
    
    func computeRankingData() -> (revenue: [RankItem], nothing: Bool) {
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
    
    func computeCaseTypeData() -> [(type: String, count: Int)] {
        let curI = intervals.current
        let cases = allCases.filter { $0.createDate >= curI.start && $0.createDate < curI.end }
        return Dictionary(grouping: cases, by: { $0.caseType }).map { (type: $0, count: $1.count) }.sorted { $0.count > $1.count }
    }
    
    func computeHourStructureData() -> [(type: String, value: Double)] {
        let curI = intervals.current
        let timeItems = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end && $0.type == .time }
        return Dictionary(grouping: timeItems, by: { $0.legalCase?.caseType ?? "其他" }).map { ($0, $1.reduce(0){$0 + $1.value}) }.sorted { $0.1 > $1.1 }
    }
    
    func computeCostStructureData() -> [(name: String, value: Double)] {
        let curI = intervals.current
        let costs = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end && $0.type == .cost }
        return Dictionary(grouping: costs, by: { $0.name }).map { ($0, $1.reduce(0){$0 + $1.value}) }.sorted { $0.1 > $1.1 }
    }
    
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
        let comps = DateComponents(year: selectedYear, month: month, day: 1)
        return Calendar.current.date(from: comps) ?? Date()
    }
    func calendarDate(day: Int) -> Date {
        let comps = DateComponents(year: selectedYear, month: selectedMonth, day: day)
        return Calendar.current.date(from: comps) ?? Date()
    }
    
    func findCase(by id: PersistentIdentifier) -> LegalCase? { allCases.first { $0.persistentModelID == id } }
    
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
            points.append(TimeSeriesPoint(
                date: cursor,
                income: segmentFlows.filter { $0.type == .income }.reduce(0) { $0 + $1.value },
                expense: segmentFlows.filter { $0.type == .cost }.reduce(0) { $0 + $1.value },
                hours: segmentFlows.filter { $0.type == .time }.reduce(0) { $0 + $1.value },
                count: cases.filter { $0.createDate >= cursor && $0.createDate < next }.count
            ))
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
        return Dictionary(grouping: cases, by: { $0.caseType }).map { (type: $0, count: $1.count) }.sorted { $0.count > $1.count }
    }

    var hourStructureData: [(type: String, value: Double)] {
        let curI = intervals.current
        let timeItems = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end && $0.type == .time }
        return Dictionary(grouping: timeItems, by: { $0.legalCase?.caseType ?? "其他" }).map { ($0, $1.reduce(0){$0 + $1.value}) }.sorted { $0.1 > $1.1 }
    }
    
    var costStructureData: [(name: String, value: Double)] {
        let curI = intervals.current
        let costs = allFlowItems.filter { $0.date >= curI.start && $0.date < curI.end && $0.type == .cost }
        return Dictionary(grouping: costs, by: { $0.name }).map { ($0, $1.reduce(0){$0 + $1.value}) }.sorted { $0.1 > $1.1 }
    }
}

// MARK: - 独立的报表模板视图 (保持纯净)
struct ReportTemplateView<Axis: AxisContent>: View {
    let metrics: (current: DashboardMetrics, growth: DashboardMetrics)
    let chartData: [AnalysisView.TimeSeriesPoint]
    let workHeatmapData: [AnalysisView.TimeSeriesPoint]
    let caseTypeData: [(type: String, count: Int)]
    let hourStructureData: [(type: String, value: Double)]
    let costStructureData: [(name: String, value: Double)]
    let rankingData: (revenue: [AnalysisView.RankItem], nothing: Bool)
    let selectedPeriod: AnalysisView.PeriodType
    let intervals: (current: (start: Date, end: Date), previous: (start: Date, end: Date))
    let smartXAxis: Axis
    let findCase: (PersistentIdentifier) -> LegalCase?

    var body: some View {
        VStack(spacing: 24) {
            let m = metrics
            
            // 1. 资金与效率全景
            VStack(spacing: 16) {
                HStack {
                    Label("业务全景", systemImage: "yensign.square.fill").font(.headline).foregroundStyle(.black)
                    Spacer()
                    if selectedPeriod != .all { Text("较上期变动").font(.caption2).foregroundStyle(.secondary) }
                }
                
                StatCard(
                    title: "业绩总额",
                    value: "¥\(Int(m.current.income).formatted())",
                    icon: "chart.bar.fill",
                    color: .red,
                    growth: m.growth.income,
                    showGrowth: selectedPeriod != .all,
                    isFullWidth: true
                )
                
                Grid(horizontalSpacing: 16, verticalSpacing: 16) {
                    GridRow {
                        StatCard(title: "净利润", value: "¥\(Int(m.current.profit).formatted())", icon: "banknote", color: m.current.profit >= 0 ? .red : Color(hex: "1B4D3E"), growth: m.growth.profit, showGrowth: selectedPeriod != .all)
                        StatCard(title: "总支出", value: "¥\(Int(m.current.expense).formatted())", icon: "arrow.down.square", color: Color(hex: "1B4D3E"), growth: m.growth.expense, showGrowth: selectedPeriod != .all, inverseGrowthColor: true)
                    }
                    GridRow {
                        StatCard(title: "精力分配", value: "\(Int(m.current.hours))h", icon: "clock", color: Color(hex: "475569"), growth: m.growth.hours, showGrowth: selectedPeriod != .all)
                        StatCard(title: "平均时薪", value: "¥\(Int(m.current.hourlyRate))", icon: "hourglass", color: Color(hex: "475569"), growth: m.growth.hourlyRate, showGrowth: selectedPeriod != .all)
                    }
                }
                
                Divider().padding(.vertical, 8)
                
                TrendChartSection(title: "营收趋势", icon: "chart.line.uptrend.xyaxis", data: chartData, keyPath: \.income, color: .red, intervals: intervals, smartXAxis: smartXAxis)
                TrendChartSection(title: "支出趋势", icon: "chart.line.downtrend.xyaxis", data: chartData, keyPath: \.expense, color: Color(hex: "1B4D3E"), intervals: intervals, smartXAxis: smartXAxis)
                TrendChartSection(title: "接案趋势", icon: "clock.badge.checkmark.fill", data: chartData, keyPath: \.hours, color: Color(hex: "475569"), intervals: intervals, smartXAxis: smartXAxis)
            }
            .padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
            
            // 2. 热力图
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
                    .chartXAxis { smartXAxis }
                    .chartXScale(domain: intervals.current.start ... intervals.current.end)
                }
            }
            .padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
            
            // 3. 结构图
            VStack(spacing: 20) {
                StructureSection(title: "业务构成", icon: "chart.pie.fill", data: caseTypeData.map { (type: $0.type, value: Double($0.count)) }, colorOffset: 0, unit: "单")
                StructureSection(title: "工时结构", icon: "timer.circle.fill", data: hourStructureData, colorOffset: 5, unit: "h", themeColor: Color(hex: "475569"))
                StructureSection(title: "成本结构", icon: "creditcard.fill", data: costStructureData.map { (type: $0.name, value: $0.value) }, colorOffset: 3, unit: "¥", themeColor: Color(hex: "1B4D3E"))
            }.padding(.horizontal)
            
            // 4. 排行榜
            VStack(alignment: .leading, spacing: 16) {
                Label("创收排行", systemImage: "crown.fill").font(.headline).foregroundStyle(.yellow)
                VStack(spacing: 0) {
                    if rankingData.revenue.isEmpty {
                        ContentUnavailableView("暂无营收项目", systemImage: "trophy", description: Text("加油！创造更多价值")).frame(height: 120)
                    } else {
                        ForEach(Array(rankingData.revenue.prefix(5).enumerated()), id: \.element.caseID) { index, item in
                            if let c = findCase(item.caseID) {
                                NavigationLink(destination: ReceiptView(legalCase: c)) {
                                    HStack {
                                        Text("\(index + 1)").font(.headline).foregroundStyle(index < 3 ? .red : .secondary).frame(width: 24)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.name).font(.subheadline).bold().lineLimit(1).foregroundStyle(.primary)
                                            Text(c.caseType).font(.system(size: 10)).padding(.horizontal, 4).padding(.vertical, 2).background(Color.gray.opacity(0.1)).cornerRadius(4).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text("¥\(Int(item.value))").font(.subheadline).monospaced().bold().foregroundStyle(.red)
                                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.gray.opacity(0.5))
                                    }.padding(.vertical, 12).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                if index < min(rankingData.revenue.count, 5) - 1 { Divider() }
                            }
                        }
                    }
                }
            }.padding(20).background(Color.white).cornerRadius(16).padding(.horizontal)
            
            VStack(spacing: 4) {
                Text("由 律值 生成").font(.caption2).bold()
                Text("量化你的法律价值").font(.system(size: 8)).tracking(2)
            }
        }
    }
}

// MARK: - 修复后的 ControlDeck
struct ControlDeck: View {
    @Binding var selectedPeriod: AnalysisView.PeriodType
    @Binding var selectedYear: Int
    @Binding var selectedQuarter: Int
    @Binding var selectedMonth: Int
    
    // 接收预生成的图片，而不是回调闭包
    let exportImage: UIImage?
    
    let years: [Int]
    let quarters: [Int]
    let months: [Int]
    
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Menu {
                Picker("视图模式", selection: $selectedPeriod) {
                    ForEach(AnalysisView.PeriodType.allCases, id: \.self) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
                .pickerStyle(.inline)
                
                if selectedPeriod != .all {
                    Divider()
                    Menu {
                        ForEach(years, id: \.self) { y in
                            Button { selectedYear = y } label: {
                                if y == selectedYear { Label("\(y)年", systemImage: "checkmark") }
                                else { Text("\(y)年") }
                            }
                        }
                    } label: {
                        Label("年份: \(selectedYear)", systemImage: "calendar")
                    }
                    
                    if selectedPeriod == .quarter {
                        Menu {
                            ForEach(quarters, id: \.self) { q in
                                Button { selectedQuarter = q } label: {
                                    if q == selectedQuarter { Label("Q\(q)", systemImage: "checkmark") }
                                    else { Text("Q\(q)") }
                                }
                            }
                        } label: {
                            Label("季度: Q\(selectedQuarter)", systemImage: "chart.pie")
                        }
                    }
                    
                    if selectedPeriod == .month {
                        Menu {
                            ForEach(months, id: \.self) { m in
                                Button { selectedMonth = m } label: {
                                    if m == selectedMonth { Label("\(m)月", systemImage: "checkmark") }
                                    else { Text("\(m)月") }
                                }
                            }
                        } label: {
                            Label("月份: \(selectedMonth)月", systemImage: "calendar.badge.clock")
                        }
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(periodSubtitle).font(.caption).fontWeight(.medium).foregroundStyle(.secondary).textCase(.uppercase)
                        HStack(spacing: 4) {
                            Text(periodTitle).font(.title3).fontWeight(.bold).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)).fixedSize()
                            Image(systemName: "chevron.down.circle.fill").font(.system(size: 14)).foregroundStyle(Color.gray.opacity(0.4))
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 16).padding(.vertical, 10).background(Color.white).clipShape(RoundedRectangle(cornerRadius: 12)).shadow(color: .black.opacity(0.04), radius: 3, x: 0, y: 1).overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.03), lineWidth: 1))
            }
            .layoutPriority(1)
            
            // MARK: - 替换为 ShareLink (彻底解决白屏)
            if let image = exportImage {
                ShareLink(item: Image(uiImage: image), preview: SharePreview("经营报表", image: Image(uiImage: image))) {
                    VStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up").font(.system(size: 16, weight: .bold))
                        Text("导出").font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(.white).frame(width: 52, height: 52).background(Color(red: 0.11, green: 0.11, blue: 0.12)).clipShape(RoundedRectangle(cornerRadius: 12)).shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                }
            } else {
                // 加载状态
                VStack(spacing: 4) {
                    ProgressView().controlSize(.mini).tint(.white)
                    Text("生成中").font(.system(size: 8, weight: .medium))
                }
                .foregroundStyle(.white).frame(width: 52, height: 52).background(Color.gray).clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.horizontal).padding(.top, 8).padding(.bottom, 8)
    }
    
    var periodTitle: String {
        switch selectedPeriod {
        case .all: return "全部数据"
        case .year: return "\(selectedYear)年"
        case .quarter: return "\(selectedYear) Q\(selectedQuarter)"
        case .month: return "\(selectedYear)年 \(selectedMonth)月"
        }
    }
    var periodSubtitle: String { return selectedPeriod.rawValue + "报表" }
}

// MARK: - 辅助子组件 (保持不变)
struct TrendChartSection<Axis: AxisContent>: View {
    let title: String; let icon: String; let data: [AnalysisView.TimeSeriesPoint]; let keyPath: KeyPath<AnalysisView.TimeSeriesPoint, Double>; let color: Color; let intervals: (current: (start: Date, end: Date), previous: (start: Date, end: Date)); let smartXAxis: Axis
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon).font(.subheadline).bold().foregroundStyle(color)
            if data.isEmpty || data.allSatisfy({ $0[keyPath: keyPath] == 0 }) {
                ContentUnavailableView("暂无数据", systemImage: "chart.xyaxis.line", description: Text("该周期内无记录")).frame(height: 150)
            } else {
                Chart(data) { item in
                    AreaMark(x: .value("时间", item.date), y: .value(title, item[keyPath: keyPath]))
                        .foregroundStyle(LinearGradient(colors: [color.opacity(0.15), .clear], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("时间", item.date), y: .value(title, item[keyPath: keyPath]))
                        .foregroundStyle(color)
                        .interpolationMethod(.monotone)
                }
                .frame(height: 160)
                .chartYAxis { AxisMarks(position: .leading) }
                .chartXAxis { smartXAxis }
                .chartXScale(domain: intervals.current.start ... intervals.current.end)
            }
        }
    }
}

struct StructureSection: View {
    let title: String; let icon: String; let data: [(type: String, value: Double)]; let colorOffset: Int; let unit: String; var themeColor: Color = .primary
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: icon).font(.headline).foregroundStyle(themeColor)
            if data.isEmpty {
                ContentUnavailableView("无数据", systemImage: "chart.pie", description: Text("记录后自动分析")).frame(height: 120)
            } else {
                HStack(alignment: .top, spacing: 20) {
                    Chart(data, id: \.type) { item in
                        SectorMark(angle: .value(title, item.value), innerRadius: .ratio(0.6)).foregroundStyle(by: .value("类型", item.type))
                    }.frame(width: 100, height: 100).chartLegend(.hidden)
                    VStack(spacing: 0) {
                        ForEach(Array(data.prefix(5).enumerated()), id: \.element.type) { index, item in
                            LegendRow(color: chartColor(index + colorOffset), name: item.type, value: "\(Int(item.value))\(unit)")
                            if index < min(data.count, 5) - 1 { Divider() }
                        }
                    }
                }
            }
        }.padding(20).background(Color.white).cornerRadius(16)
    }
    func chartColor(_ index: Int) -> Color {
        let colors: [Color] = [.blue, .red, .orange, .purple, .pink, .yellow, .teal, .green]
        return colors[index % colors.count]
    }
}

struct StatCard: View {
    let title: String; let value: String; let icon: String; let color: Color
    var growth: Double? = nil; var showGrowth: Bool = false; var inverseGrowthColor: Bool = false; var isFullWidth: Bool = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon).font(.caption).foregroundStyle(isFullWidth ? .white.opacity(0.9) : color)
                    .padding(6).background(isFullWidth ? .white.opacity(0.2) : color.opacity(0.1)).clipShape(Circle())
                Text(title).font(.subheadline).fontWeight(.medium).foregroundStyle(isFullWidth ? .white.opacity(0.9) : .secondary)
                Spacer()
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(value).font(.system(isFullWidth ? .largeTitle : .title2, design: .rounded)).fontWeight(.bold).foregroundStyle(isFullWidth ? .white : color).lineLimit(1).minimumScaleFactor(0.5)
                if showGrowth, let g = growth {
                    HStack(spacing: 4) {
                        Image(systemName: g >= 0 ? "arrow.up" : "arrow.down")
                        Text(String(format: "%.1f%%", abs(g * 100)))
                    }
                    .font(.system(size: 11, weight: .bold)).padding(.horizontal, 8).padding(.vertical, 4)
                    .background(growthBgColor(g)).foregroundStyle(growthTextColor(g)).clipShape(Capsule())
                }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(isFullWidth ? color : Color.white).cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(isFullWidth ? Color.clear : Color.gray.opacity(0.1), lineWidth: 1))
    }
    func growthBgColor(_ g: Double) -> Color {
        if isFullWidth { return .white.opacity(0.2) }
        let isPositive = inverseGrowthColor ? g < 0 : g >= 0
        return isPositive ? Color.red.opacity(0.1) : Color.green.opacity(0.1)
    }
    func growthTextColor(_ g: Double) -> Color {
        if isFullWidth { return .white }
        let isPositive = inverseGrowthColor ? g < 0 : g >= 0
        return isPositive ? .red : .green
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
