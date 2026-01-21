import SwiftUI
import SwiftData
import Charts

// 1. 数据模型 (供图表使用)
struct ChartData: Identifiable {
    var id = UUID()
    var name: String
    var value: Double
    var percentage: Double
    var color: Color
}

// 2. 主视图
struct ReceiptView: View {
    @Bindable var legalCase: LegalCase
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss // 用于自动返回
    
    @State private var showEntrySheet = false
    @State private var editingItem: FlowItem?
    @State private var showEditCaseSheet = false
    @State private var showDeleteItemAlert = false
    @State private var itemToDelete: FlowItem?
    
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.95)
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let stampRed = Color(red: 0.84, green: 0.0, blue: 0.08)

    var body: some View {
        ZStack(alignment: .top) {
            paperWhite.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 0) {
                    // 头部区域 (含数据分析 & 归档印章逻辑)
                    ReceiptHeader(legalCase: legalCase)
                    
                    // 装饰性锯齿线
                    JaggedLine(color: paperWhite)
                    
                    // 流水列表
                    VStack(spacing: 12) {
                        let sortedItems = legalCase.items.sorted { $0.date < $1.date }
                        ForEach(sortedItems) { item in
                            FlowItemRow(item: item, black: carbonBlack, red: stampRed)
                                .contentShape(Rectangle())
                                .onTapGesture { editingItem = item }
                                .contextMenu {
                                    Button(role: .destructive) {
                                        itemToDelete = item
                                        showDeleteItemAlert = true
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 100)
                }
            }
            
            // 归档印章 (静态覆盖层，不随列表滚动，但随 Header 滚动在 Header 内部处理更佳，
            // 这里为了保证印章始终在最上层且不遮挡操作，我们把它放在 Header 内部处理了，
            // 所以这里不需要额外的 ZStack 层级，除非你想让它悬浮在屏幕固定位置。
            // 之前的方案是放在 Header overlay 里，那是最好的。)
        }
        .overlay(alignment: .bottom) {
            // 底部按钮：仅进行中显示
            if !legalCase.isArchived {
                Button(action: { showEntrySheet = true }) {
                    HStack {
                        Image(systemName: "plus")
                        Text("记一笔")
                            .font(.system(.headline, design: .monospaced))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(carbonBlack)
                    .clipShape(Capsule())
                    .shadow(radius: 4, y: 2)
                }
                .padding(.bottom, 20)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showEditCaseSheet = true } label: { Label("编辑工作详情", systemImage: "pencil") }
                    Divider()
                    
                    if !legalCase.isArchived {
                        // 归档操作
                        Button {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                withAnimation {
                                    legalCase.isArchived = true
                                    try? modelContext.save()
                                }
                            }
                        } label: {
                            Label("归档结算", systemImage: "archivebox")
                        }
                    } else {
                        // 恢复操作
                        Button {
                            withAnimation {
                                legalCase.isArchived = false
                                try? modelContext.save()
                            }
                            // [核心交互] 恢复后自动返回上一页
                            dismiss()
                        } label: {
                            Label("恢复进行", systemImage: "arrow.uturn.backward")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(carbonBlack)
                }
            }
        }
        .sheet(isPresented: $showEntrySheet) {
            EditItemSheet(itemToEdit: nil) { n, d, t, v, no in addItem(n, d, t, v, no) }
                .presentationDetents([.medium])
        }
        .sheet(item: $editingItem) { item in
            EditItemSheet(itemToEdit: item) { n, d, t, v, no in updateItem(item, n, d, t, v, no) }
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showEditCaseSheet) {
            AddWorkSheet(caseToEdit: legalCase)
        }
        .alert("确认删除该事项？", isPresented: $showDeleteItemAlert) {
            Button("删除", role: .destructive) { if let item = itemToDelete { deleteItem(item) } }
            Button("取消", role: .cancel) {}
        }
    }
    
    // CRUD 操作
    func addItem(_ n: String, _ d: Date, _ t: ItemType, _ v: Double, _ no: String) {
        legalCase.items.append(FlowItem(date: d, name: n, type: t, value: v, note: no))
        try? modelContext.save()
    }
    func updateItem(_ item: FlowItem, _ n: String, _ d: Date, _ t: ItemType, _ v: Double, _ no: String) {
        item.name = n; item.date = d; item.type = t; item.value = v; item.note = no
        try? modelContext.save()
    }
    func deleteItem(_ item: FlowItem) {
        if let idx = legalCase.items.firstIndex(of: item) {
            legalCase.items.remove(at: idx)
            modelContext.delete(item)
            try? modelContext.save()
        }
    }
}

// MARK: - 3. 小票头部组件 (ReceiptHeader)
struct ReceiptHeader: View {
    let legalCase: LegalCase
    
    // 动态标题逻辑
    var profitTitle: String { legalCase.isArchived ? "最终利润" : "当前净值" }
    
    // 动态数值逻辑
    var profitValue: Double {
        if legalCase.isArchived {
            return legalCase.totalIncome - legalCase.totalCost // 实收 - 成本
        } else {
            return legalCase.projectedProfit // 合同 - 成本
        }
    }
    
    var body: some View {
        VStack(spacing: 20) {
            // 标题
            VStack(spacing: 6) {
                Text(legalCase.name)
                    .font(.title2).bold()
                    .multilineTextAlignment(.center)
                Text(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day()))
                    .font(.caption).monospaced()
                    .foregroundStyle(.secondary)
            }
            
            Divider()
            
            // 指标卡片
            HStack(spacing: 12) {
                InfoBlock(title: "历经", value: "\(legalCase.durationDays)天", color: .gray)
                InfoBlock(title: profitTitle, value: "¥\(Int(profitValue))", color: .green)
                InfoBlock(title: "真实时薪", value: "¥\(Int(legalCase.realHourlyRate))", color: .purple)
            }
            
            Divider()
            
            // 资金进度条
            VStack(spacing: 8) {
                HStack {
                    Text("合同额").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text("实收").font(.caption).foregroundStyle(.secondary)
                }
                
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.gray.opacity(0.1)).frame(height: 10)
                        let progress = min(legalCase.totalIncome / max(legalCase.revenueCap, 1), 1.0)
                        Capsule().fill(LinearGradient(colors: [.green.opacity(0.6), .green], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * progress, height: 10)
                        
                        // 两端圆点
                        HStack {
                            Circle().fill(Color.gray).frame(width: 10, height: 10)
                            Spacer()
                            Circle().fill(progress >= 1.0 ? Color.green : Color.gray.opacity(0.3)).frame(width: 10, height: 10)
                        }
                    }
                }
                .frame(height: 10)
                
                HStack {
                    Text("¥\(Int(legalCase.revenueCap))").font(.headline).bold().monospaced()
                    Spacer()
                    Text("¥\(Int(legalCase.totalIncome))").font(.headline).bold().monospaced().foregroundStyle(.green)
                }
            }
            .padding(.vertical, 8)
            
            Divider()
            
            // 图表区：耗时分布
            HStack(spacing: 16) {
                SmartPieChart(data: timeDistribution, colorScheme: .blue)
                    .frame(width: 80, height: 80)
                
                VStack(spacing: 6) {
                    HStack { Text("耗时分布").font(.caption).bold().foregroundStyle(.secondary); Spacer() }
                    ChartLegendList(data: timeDistribution, unit: "h")
                }
            }
            .padding(.vertical, 4)
            
            Divider()
            
            // 图表区：成本分布
            HStack(spacing: 16) {
                if costDistribution.isEmpty {
                    ContentUnavailableView("无成本", systemImage: "creditcard")
                        .scaleEffect(0.6)
                        .frame(height: 80)
                } else {
                    SmartPieChart(data: costDistribution, colorScheme: .orange)
                        .frame(width: 80, height: 80)
                    
                    VStack(spacing: 6) {
                        HStack {
                            Text("成本分布").font(.caption).bold().foregroundStyle(.secondary)
                            Spacer()
                            Text("红线 ¥\(Int(legalCase.costLimit))")
                                .font(.caption2)
                                .foregroundStyle(legalCase.totalCost > legalCase.costLimit ? .red : .secondary)
                        }
                        ChartLegendList(data: costDistribution, unit: "¥")
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .padding(24)
        .background(Color.white)
        // 印章覆盖层 (Header 内部，随页面滚动)
        .overlay(alignment: .topTrailing) {
            if legalCase.isArchived {
                StampView(rating: legalCase.rating)
                    .rotationEffect(.degrees(-15))
                    .scaleEffect(0.8)
                    .padding(.top, 10)
                    .padding(.trailing, 10)
                    .allowsHitTesting(false)
            }
        }
    }
    
    // 数据聚合逻辑
    func processData(items: [FlowItem]) -> [ChartData] {
        let total = items.reduce(0) { $0 + $1.value }
        guard total > 0 else { return [] }
        
        let grouped = Dictionary(grouping: items, by: { $0.name })
        let sorted = grouped.map { (key, val) in (key, val.reduce(0) { $0 + $1.value }) }
            .sorted { $0.1 > $1.1 }
        
        var result: [ChartData] = []
        let colors: [Color] = [.blue, .orange, .purple, .gray]
        
        for (index, item) in sorted.prefix(4).enumerated() {
            result.append(ChartData(name: item.0, value: item.1, percentage: item.1/total, color: colors[index % colors.count]))
        }
        
        let other = sorted.dropFirst(4).reduce(0) { $0 + $1.1 }
        if other > 0 {
            result.append(ChartData(name: "其他", value: other, percentage: other/total, color: .gray.opacity(0.5)))
        }
        return result
    }
    
    var timeDistribution: [ChartData] { processData(items: legalCase.items.filter { $0.type == .time }) }
    var costDistribution: [ChartData] { processData(items: legalCase.items.filter { $0.type == .cost }) }
}

// MARK: - 4. 辅助子组件

struct InfoBlock: View {
    let title: String
    let value: String
    let color: Color
    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(.system(size: 10)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 14, weight: .bold, design: .monospaced)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.08))
        .cornerRadius(8)
    }
}

struct ChartLegendList: View {
    let data: [ChartData]
    let unit: String
    var body: some View {
        VStack(spacing: 4) {
            ForEach(data.prefix(4)) { item in
                HStack {
                    Text(item.name)
                        .font(.caption2)
                        .lineLimit(1)
                        .frame(width: 50, alignment: .leading)
                        .foregroundStyle(.secondary)
                    
                    GeometryReader { g in
                        Capsule().fill(Color.gray.opacity(0.2))
                        Capsule().fill(item.color).frame(width: max(g.size.width * item.percentage, 2))
                    }.frame(height: 4)
                    
                    Text("\(Int(item.value))\(unit)")
                        .font(.caption2)
                        .monospaced()
                        .layoutPriority(1) // 确保金额优先显示
                }
            }
        }
    }
}

struct SmartPieChart: View {
    let data: [ChartData]
    let colorScheme: Color
    var body: some View {
        Chart(data) { item in
            SectorMark(
                angle: .value("V", item.value),
                innerRadius: .ratio(0.65),
                angularInset: 1.5
            )
            .cornerRadius(3)
            .foregroundStyle(by: .value("N", item.name))
        }
        .chartLegend(.hidden)
        .chartForegroundStyleScale(range: (0..<data.count).map { i in colorScheme.opacity(1.0 - Double(i) * 0.15) })
    }
}

struct StampView: View {
    let rating: CaseRating
    var color: Color {
        switch rating {
        case .excellent, .good: return Color(red: 0.84, green: 0.0, blue: 0.08)
        case .normal: return .orange
        case .bad: return .gray
        }
    }
    var text: String {
        switch rating {
        case .excellent: return "高值 S"
        case .good: return "优质 A"
        case .normal: return "平值 B"
        case .bad: return "亏损 C"
        }
    }
    
    var body: some View {
        ZStack {
            Circle().stroke(color, lineWidth: 4).frame(width: 100, height: 100)
            Circle().stroke(color, lineWidth: 1).frame(width: 90, height: 90)
            VStack(spacing: 2) {
                Text(text).font(.title).fontWeight(.black).foregroundStyle(color)
                Text("已归档").font(.system(size: 12, weight: .bold)).tracking(2).foregroundStyle(color)
            }
        }
        .opacity(0.8)
        .blendMode(.multiply)
    }
}

struct JaggedLine: View {
    let color: Color
    var body: some View {
        Rectangle().fill(color).frame(height: 10)
            .overlay(
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 5))
                    path.addLine(to: CGPoint(x: 400, y: 5))
                }
                .stroke(style: StrokeStyle(lineWidth: 1, dash: [4]))
                .foregroundStyle(Color.gray.opacity(0.5))
            )
    }
}

struct FlowItemRow: View {
    let item: FlowItem
    let black: Color
    let red: Color
    
    var body: some View {
        HStack {
            VStack(alignment: .trailing, spacing: 2) {
                Text(item.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day()))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                
                Text(item.date.formatted(date: .omitted, time: .shortened))
                    .font(.caption2).bold()
            }
            .frame(width: 85, alignment: .trailing)
            
            Group {
                switch item.type {
                case .time: CapsuleView(text: item.name, note: item.note, value: "\(String(format: "%.1f", item.value))h", color: black, textColor: .white)
                case .cost: BorderView(text: item.name, note: item.note, value: "-¥\(Int(item.value))", color: red)
                case .income: CapsuleView(text: item.name, note: item.note, value: "+¥\(Int(item.value))", color: .green, textColor: .white)
                }
            }
        }
        .padding(.horizontal)
    }
}

struct CapsuleView: View {
    let text: String; let note: String; let value: String; let color: Color; let textColor: Color
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(text).lineLimit(1)
                if !note.isEmpty { Text(note).font(.system(size: 9)).opacity(0.8).lineLimit(1) }
            }
            Spacer()
            Text(value)
        }
        .font(.subheadline.monospaced())
        .foregroundStyle(textColor)
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(color).clipShape(Capsule())
    }
}

struct BorderView: View {
    let text: String; let note: String; let value: String; let color: Color
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(text).lineLimit(1)
                if !note.isEmpty { Text(note).font(.system(size: 9)).opacity(0.8).lineLimit(1) }
            }
            Spacer()
            Text(value)
        }
        .font(.subheadline.monospaced())
        .foregroundStyle(color)
        .padding(.horizontal, 16).padding(.vertical, 10)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(color, lineWidth: 1.5))
    }
}
