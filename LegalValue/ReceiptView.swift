import SwiftUI
import SwiftData
import Charts

// MARK: - 1. 局部数据模型
struct ChartData: Identifiable {
    var id = UUID()
    var name: String
    var value: Double
    var percentage: Double
    var color: Color
}

// MARK: - 2. 主视图 (ReceiptView)
struct ReceiptView: View {
    @Bindable var legalCase: LegalCase
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var showEntrySheet = false
    @State private var editingItem: FlowItem?
    @State private var showEditCaseSheet = false
    @State private var showDeleteItemAlert = false
    @State private var itemToDelete: FlowItem?
    @State private var showDeleteCaseAlert = false
    
    // 控制日程详情浮窗的状态
    @State private var selectedScheduleEvent: Hearing?
    
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.95)
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let stampRed = Color(red: 0.84, green: 0.0, blue: 0.08)

    var body: some View {
        ZStack(alignment: .top) {
            paperWhite.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 0) {
                    // 1. 头部核心分析区
                    ReceiptHeader(legalCase: legalCase)
                    
                    // 2. 日程列表区 (铺满通栏布局)
                    if !["顾问", "非诉"].contains(legalCase.caseType) {
                        ReceiptDivider()
                        ScheduleListSection(legalCase: legalCase, selectedEvent: $selectedScheduleEvent)
                            .background(Color.white)
                            .padding(.bottom, 8)
                    }
                    
                    // 3. 装饰分割线
                    JaggedLine(color: paperWhite)
                    
                    // 4. 流水明细区
                    VStack(spacing: 16) {
                        HStack {
                            Label("流水明细清单", systemImage: "list.bullet.rectangle.portrait.fill")
                                .font(.headline)
                                .foregroundStyle(carbonBlack)
                            
                            Spacer()
                            
                            if !legalCase.isArchived {
                                Button(action: { showEntrySheet = true }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "plus.circle.fill")
                                        Text("记一笔")
                                    }
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(carbonBlack)
                                    .clipShape(Capsule())
                                    .shadow(color: carbonBlack.opacity(0.2), radius: 2, x: 0, y: 1)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 24)
                        
                        let sortedItems = legalCase.items.sorted { $0.date > $1.date }
                        if sortedItems.isEmpty {
                            ContentUnavailableView(
                                "暂无记录",
                                systemImage: "text.page.slash",
                                description: Text("开始记录案件收支与工时")
                            )
                            .padding(.vertical, 20)
                        } else {
                            VStack(spacing: 12) {
                                ForEach(sortedItems) { item in
                                    FlowItemRow(item: item, black: carbonBlack, red: stampRed)
                                        .contentShape(Rectangle())
                                        .onTapGesture { editingItem = item }
                                        .contextMenu {
                                            Button(role: .destructive) {
                                                itemToDelete = item
                                                showDeleteItemAlert = true
                                            } label: { Label("删除", systemImage: "trash") }
                                        }
                                }
                            }
                            .padding(.bottom, 60)
                        }
                    }
                }
            }
        }
        .overlay {
            if let event = selectedScheduleEvent {
                ZStack {
                    Color.black.opacity(0.4).ignoresSafeArea()
                        .onTapGesture { withAnimation { selectedScheduleEvent = nil } }
                    
                    EventDetailPopup(event: event, onClose: {
                        withAnimation { selectedScheduleEvent = nil }
                    })
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
                .zIndex(100)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(destination: AttachmentListView(legalCase: legalCase)) {
                    Image(systemName: "paperclip")
                        .foregroundStyle(carbonBlack)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showEditCaseSheet = true } label: { Label("编辑基本信息", systemImage: "pencil") }
                    
                    if let image = renderExportUIImage() {
                        ShareLink(
                            item: Image(uiImage: image),
                            preview: SharePreview("案件小票", image: Image(uiImage: image))
                        ) {
                            Label("导出小票长图", systemImage: "square.and.arrow.up")
                        }
                    }
                    
                    Divider()
                    if !legalCase.isArchived {
                        Button {
                            withAnimation { legalCase.isArchived = true; try? modelContext.save() }
                        } label: { Label("归档结算", systemImage: "archivebox") }
                    } else {
                        Button {
                            withAnimation { legalCase.isArchived = false; try? modelContext.save() }
                            dismiss()
                        } label: { Label("恢复进行", systemImage: "arrow.uturn.backward") }
                    }
                    
                    Divider()
                    Button(role: .destructive) {
                        showDeleteCaseAlert = true
                    } label: {
                        Label("删除案件", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").foregroundStyle(carbonBlack)
                }
            }
        }
        .sheet(isPresented: $showEntrySheet) {
            EditItemSheet(itemToEdit: nil) { n, d, t, v, no, cat in
                addItem(n, d, t, v, no, cat)
            }
            .presentationDetents([.medium])
        }
        .sheet(item: $editingItem) { item in
            EditItemSheet(itemToEdit: item) { n, d, t, v, no, cat in
                updateItem(item, n, d, t, v, no, cat)
            }
            .presentationDetents([.medium])
        }
        .alert("确认删除？", isPresented: $showDeleteItemAlert) {
            Button("删除", role: .destructive) { if let item = itemToDelete { deleteItem(item) } }
            Button("取消", role: .cancel) {}
        }
        .alert("确认彻底删除？", isPresented: $showDeleteCaseAlert) {
            Button("彻底删除", role: .destructive) { deleteCase() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("永久移除此案件所有数据及附件，且不可恢复。")
        }
        .sheet(isPresented: $showEditCaseSheet) {
            AddWorkSheet(caseToEdit: legalCase)
        }
    }
    
    @MainActor
    private func renderExportUIImage() -> UIImage? {
        let exportView = ReceiptExportView(legalCase: legalCase)
            .frame(width: 375)
        let renderer = ImageRenderer(content: exportView)
        renderer.scale = UIScreen.main.scale
        return renderer.uiImage
    }
    
    func deleteCase() {
        modelContext.delete(legalCase)
        try? modelContext.save()
        dismiss()
    }
    
    func addItem(_ n: String, _ d: Date, _ t: ItemType, _ v: Double, _ no: String, _ cat: IncomeCategory?) {
        legalCase.items.append(FlowItem(date: d, name: n, type: t, value: v, note: no, incomeCategory: cat))
        try? modelContext.save()
    }
    func updateItem(_ item: FlowItem, _ n: String, _ d: Date, _ t: ItemType, _ v: Double, _ no: String, _ cat: IncomeCategory?) {
        item.name = n; item.date = d; item.type = t; item.value = v; item.note = no; item.incomeCategory = cat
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

// MARK: - 3. 静态导出视图 (ReceiptExportView)
private struct ReceiptExportView: View {
    let legalCase: LegalCase
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.95)
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let stampRed = Color(red: 0.84, green: 0.0, blue: 0.08)
    
    var body: some View {
        VStack(spacing: 0) {
            ReceiptHeader(legalCase: legalCase)
            
            if !["顾问", "非诉"].contains(legalCase.caseType) {
                ReceiptDivider()
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("日程提醒", systemImage: "calendar.badge.clock").font(.headline)
                        Spacer()
                    }.padding(.horizontal)
                    
                    VStack(spacing: 12) {
                        ForEach(legalCase.hearings.sorted { abs($0.date.timeIntervalSinceNow) < abs($1.date.timeIntervalSinceNow) }) { event in
                            ScheduleCard(event: event)
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical, 8)
                .background(Color.white)
            }
            
            JaggedLine(color: paperWhite)
            
            VStack(spacing: 16) {
                HStack {
                    Label("流水明细", systemImage: "list.bullet.rectangle.portrait.fill").font(.headline)
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                
                VStack(spacing: 12) {
                    ForEach(legalCase.items.sorted { $0.date > $1.date }) { item in
                        FlowItemRow(item: item, black: carbonBlack, red: stampRed)
                    }
                }
                .padding(.bottom, 40)
            }
            .background(Color.white)
            
            VStack(spacing: 4) {
                Text("由 律值 LegalValue 生成").font(.caption2).bold()
                Text("量化你的法律价值").font(.system(size: 8)).tracking(2)
            }
            .foregroundStyle(.secondary)
            .padding(.vertical, 30)
            .frame(maxWidth: .infinity)
            .background(paperWhite)
        }
        .background(paperWhite)
    }
}

// MARK: - 4. 小票头部组件 (ReceiptHeader)
struct ReceiptHeader: View {
    let legalCase: LegalCase
    
    var profitTitle: String { legalCase.isArchived ? "最终结算利润" : "当前预估净值" }
    var profitValue: Double {
        if legalCase.isArchived { return legalCase.totalIncome - legalCase.totalCost }
        else { return legalCase.projectedProfit }
    }
    
    var body: some View {
        VStack(spacing: 20) {
            // 标题区
            VStack(spacing: 6) {
                Text(legalCase.name).font(.title2).bold().multilineTextAlignment(.center)
                Text(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day()))
                    .font(.caption).monospaced().foregroundStyle(.secondary)
            }
            
            ReceiptDivider()
            
            // 核心指标区 (1 + 2x2 网格)
            VStack(alignment: .leading, spacing: 16) {
                Label("关键价值数据分析", systemImage: "gauge.with.needle.fill")
                    .font(.headline).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                
                VStack(spacing: 12) {
                    InfoBlock(
                        title: profitTitle,
                        value: "¥\(Int(profitValue).formatted())",
                        icon: "yensign.circle.fill",
                        color: profitValue >= 0 ? .red : Color(hex: "1B4D3E"), // 修改点：红盈绿亏
                        isHighlighted: true
                    )
                    
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        InfoBlock(title: "投入时间", value: "\(String(format: "%.1f", legalCase.totalHours))h", icon: "clock", color: .blue)
                        InfoBlock(title: "历经时长", value: "\(legalCase.durationDays)天", icon: "calendar", color: .orange)
                        InfoBlock(title: "已支成本", value: "¥\(Int(legalCase.totalCost).formatted())", icon: "creditcard", color: Color(hex: "1B4D3E")) // 修改点：成本为绿
                        InfoBlock(title: "办案效率", value: "¥\(Int(legalCase.realHourlyRate).formatted())", icon: "bolt.fill", color: .purple)
                    }
                }
            }
            
            ReceiptDivider()
            
            // A. 合同收款进度 (优化：采用分子分母形式)
            VStack(alignment: .leading, spacing: 16) {
                Label("合同收款进度", systemImage: "signature").font(.headline).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                
                SectionContainer {
                    VStack(spacing: 12) {
                        HStack {
                            Text("已收律师费比率").font(.caption).bold().foregroundStyle(.secondary)
                            Spacer()
                            HStack(spacing: 2) {
                                Text("¥\(Int(legalCase.validFeeIncome))").bold()
                                Text("/").foregroundStyle(.tertiary)
                                Text("¥\(Int(legalCase.revenueCap))").foregroundStyle(.secondary)
                            }.font(.system(.caption, design: .monospaced))
                        }
                        
                        ProgressView(value: min(legalCase.validFeeIncome / max(legalCase.revenueCap, 1), 1.0))
                            .tint(.red) // 修改点：收钱进度红
                            .scaleEffect(x: 1, y: 1.2)
                        
                        HStack {
                            if legalCase.extraIncome > 0 {
                                Label("额外奖金/报销: ¥\(Int(legalCase.extraIncome))", systemImage: "plus.circle.fill")
                                    .font(.system(size: 9)).foregroundStyle(.orange)
                            }
                            Spacer()
                            Text("总入账汇总: ¥\(Int(legalCase.totalIncome))")
                                .font(.system(size: 10, weight: .bold)).foregroundStyle(.red) // 修改点：实到总计红
                        }
                    }
                }
            }
            
            // B. 投入时间分析
            let timeDist = processTimeData(items: legalCase.items.filter { $0.type == .time })
            if !timeDist.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    Label("投入时间分布", systemImage: "timer.square").font(.headline).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                    SectionContainer {
                        HStack(spacing: 16) {
                            SmartPieChart(data: timeDist, colorScheme: .blue).frame(width: 85, height: 85)
                            VStack(alignment: .leading, spacing: 6) {
                                ChartLegendList(data: timeDist, unit: "h")
                            }
                        }
                    }
                }
            }
            
            // C. 成本分布卡片 (带红线进度条)
            let costDist = processDataLocal(items: legalCase.items.filter { $0.type == .cost })
            VStack(alignment: .leading, spacing: 16) {
                Label("办案成本分析", systemImage: "creditcard.and.123").font(.headline).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                
                SectionContainer {
                    HStack(spacing: 16) {
                        if costDist.isEmpty {
                            CompactEmptyView(title: "暂无支出记录", icon: "creditcard")
                        } else {
                            SmartPieChart(data: costDist, colorScheme: Color(hex: "1B4D3E")).frame(width: 85, height: 85) // 修改点：饼图色系统一为绿
                            VStack(spacing: 6) {
                                HStack(alignment: .bottom) {
                                    Text("预算风险监控").font(.caption).bold().foregroundStyle(.secondary)
                                    Spacer()
                                    let isOver = legalCase.totalCost > legalCase.costLimit
                                    Text(isOver ? "警告:超支" : "状态安全").font(.system(size: 9)).foregroundStyle(isOver ? Color(hex: "1B4D3E") : .red)
                                }
                                ChartLegendList(data: costDist, unit: "¥")
                            }
                        }
                    }
                }
            }
        }
        .padding(24)
        .background(Color.white)
        .overlay(alignment: .topTrailing) {
            if legalCase.isArchived {
                StampView(rating: legalCase.rating).rotationEffect(.degrees(-15)).scaleEffect(0.8).padding(10).allowsHitTesting(false)
            }
        }
    }
    
    // 辅助计算：工时分布
    func processTimeData(items: [FlowItem]) -> [ChartData] {
        let total = items.reduce(0) { $0 + $1.value }
        guard total > 0 else { return [] }
        let grouped = Dictionary(grouping: items, by: { $0.name })
        let sorted = grouped.map { (key, val) in (key, val.reduce(0) { $0 + $1.value }) }.sorted { $0.1 > $1.1 }
        var result: [ChartData] = []
        let colors: [Color] = [.blue, .teal, .indigo, .gray]
        for (index, item) in sorted.prefix(4).enumerated() {
            result.append(ChartData(name: item.0, value: item.1, percentage: item.1/total, color: colors[index % colors.count]))
        }
        return result
    }

    // 辅助计算：成本分布
    func processDataLocal(items: [FlowItem]) -> [ChartData] {
        let total = items.reduce(0) { $0 + $1.value }
        guard total > 0 else { return [] }
        let grouped = Dictionary(grouping: items, by: { $0.name })
        let sorted = grouped.map { (key, val) in (key, val.reduce(0) { $0 + $1.value }) }.sorted { $0.1 > $1.1 }
        var result: [ChartData] = []
        // 修改点：成本采用绿色系
        let colors: [Color] = [Color(hex: "1B4D3E"), Color(hex: "276b57"), Color(hex: "428e76"), .gray]
        for (index, item) in sorted.prefix(4).enumerated() {
            result.append(ChartData(name: item.0, value: item.1, percentage: item.1/total, color: colors[index % colors.count]))
        }
        return result
    }
}

// MARK: - 5. 核心辅助 UI 组件

struct SectionContainer<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        content
            .padding(16)
            .background(Color.gray.opacity(0.04))
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.1), lineWidth: 0.5))
    }
}

struct ReceiptDivider: View {
    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 0)); path.addLine(to: CGPoint(x: 500, y: 0))
        }
        .stroke(style: StrokeStyle(lineWidth: 1, dash: [4]))
        .foregroundStyle(Color.gray.opacity(0.2))
        .frame(height: 1).padding(.vertical, 8)
    }
}

struct InfoBlock: View {
    let title: String; let value: String; let icon: String; let color: Color; var isHighlighted: Bool = false
    var body: some View {
        VStack(spacing: isHighlighted ? 6 : 4) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: isHighlighted ? 12 : 10))
                Text(title).font(.system(size: isHighlighted ? 12 : 10))
            }.foregroundStyle(isHighlighted ? .white.opacity(0.9) : .secondary)
            Text(value)
                .font(.system(size: isHighlighted ? 22 : 15, weight: .bold, design: .monospaced))
                .foregroundStyle(isHighlighted ? .white : color)
        }
        .frame(maxWidth: .infinity).padding(.vertical, isHighlighted ? 16 : 12)
        .background(isHighlighted ? color : Color.gray.opacity(0.04)).cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(isHighlighted ? Color.clear : Color.gray.opacity(0.1), lineWidth: 0.5))
    }
}

struct SmartPieChart: View {
    let data: [ChartData]; let colorScheme: Color
    var body: some View {
        Chart(data) { item in
            SectorMark(angle: .value("V", item.value), innerRadius: .ratio(0.65), angularInset: 1.5)
                .cornerRadius(3).foregroundStyle(by: .value("N", item.name))
        }
        .chartLegend(.hidden)
        .chartForegroundStyleScale(range: (0..<data.count).map { i in colorScheme.opacity(1.0 - Double(i) * 0.15) })
    }
}

struct ChartLegendList: View {
    let data: [ChartData]; let unit: String
    var body: some View {
        VStack(spacing: 4) {
            ForEach(data.prefix(4)) { item in
                HStack(spacing: 8) {
                    Text(item.name).font(.caption2).lineLimit(1).frame(width: 105, alignment: .leading).foregroundStyle(.secondary)
                    GeometryReader { g in
                        Capsule().fill(Color.gray.opacity(0.2))
                        Capsule().fill(item.color).frame(width: max(g.size.width * item.percentage, 2))
                    }.frame(height: 4)
                    Text("\(Int(item.value))\(unit)").font(.caption2).monospaced().layoutPriority(1)
                }
            }
        }
    }
}

struct CompactEmptyView: View {
    let title: String; let icon: String
    var body: some View {
        HStack {
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: icon).font(.title2).foregroundStyle(.gray.opacity(0.3))
                Text(title).font(.caption).foregroundStyle(.secondary.opacity(0.5))
            }
            Spacer()
        }.frame(height: 80).background(Color.gray.opacity(0.03)).cornerRadius(8)
    }
}

struct StampView: View {
    let rating: CaseRating
    var color: Color { rating == .excellent || rating == .good ? Color(red: 0.84, green: 0.0, blue: 0.08) : (rating == .normal ? .orange : .gray) }
    var text: String {
        switch rating { case .excellent: return "高值 S"; case .good: return "优质 A"; case .normal: return "平值 B"; case .bad: return "亏损 C" }
    }
    var body: some View {
        ZStack {
            Circle().stroke(color, lineWidth: 4).frame(width: 100, height: 100)
            Circle().stroke(color, lineWidth: 1).frame(width: 90, height: 90)
            VStack(spacing: 2) {
                Text(text).font(.title).fontWeight(.black).foregroundStyle(color)
                Text("已归档").font(.system(size: 12, weight: .bold)).tracking(2).foregroundStyle(color)
            }
        }.opacity(0.8).blendMode(.multiply)
    }
}

struct JaggedLine: View {
    let color: Color
    var body: some View {
        Rectangle().fill(color).frame(height: 10)
            .overlay(Path { path in
                path.move(to: CGPoint(x: 0, y: 5)); path.addLine(to: CGPoint(x: 400, y: 5))
            }.stroke(style: StrokeStyle(lineWidth: 1, dash: [4])).foregroundStyle(Color.gray.opacity(0.5)))
    }
}

// MARK: - 流水项 (收入红，支出绿)
struct FlowItemRow: View {
    let item: FlowItem; let black: Color; let red: Color
    var body: some View {
        HStack {
            VStack(alignment: .trailing, spacing: 2) {
                Text(item.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day())).font(.system(size: 10)).foregroundStyle(.secondary)
                Text(item.date.formatted(date: .omitted, time: .shortened)).font(.caption2).bold()
            }.frame(width: 85, alignment: .trailing)
            
            Group {
                switch item.type {
                case .time: CapsuleView(text: item.name, note: item.note, value: "\(String(format: "%.1f", item.value))h", color: black, textColor: .white)
                // 修改点：支出绿
                case .cost: BorderView(text: item.name, note: item.note, value: "-¥\(Int(item.value))", color: Color(hex: "1B4D3E"))
                // 修改点：收入红
                case .income:
                    HStack {
                        if let cat = item.incomeCategory { Image(systemName: cat.icon).font(.caption2) }
                        VStack(alignment: .leading) {
                            Text(item.name).lineLimit(1)
                            if !item.note.isEmpty { Text(item.note).font(.system(size: 9)).opacity(0.8).lineLimit(1) }
                        }
                        Spacer()
                        Text("+¥\(Int(item.value))")
                    }
                    .font(.subheadline.monospaced()).foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 10).background(red).clipShape(Capsule())
                }
            }
        }.padding(.horizontal)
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
            Spacer(); Text(value)
        }.font(.subheadline.monospaced()).foregroundStyle(textColor).padding(.horizontal, 16).padding(.vertical, 10).background(color).clipShape(Capsule())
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
            Spacer(); Text(value)
        }.font(.subheadline.monospaced()).foregroundStyle(color).padding(.horizontal, 16).padding(.vertical, 10).overlay(RoundedRectangle(cornerRadius: 8).stroke(color, lineWidth: 1.5))
    }
}
