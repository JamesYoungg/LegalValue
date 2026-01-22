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
    @Environment(\.dismiss) private var dismiss
    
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
                    // 头部 (引用下方修改后的 ReceiptHeader)
                    ReceiptHeader(legalCase: legalCase)
                    
                    // [新增] 庭审记录模块 (插入点)
                    if !["顾问", "非诉"].contains(legalCase.caseType) {
                        Divider()
                        HearingListSection(legalCase: legalCase)
                            .background(Color.white)
                            .padding(.bottom, 8)
                    }
                    
                    JaggedLine(color: paperWhite)
                    
                    VStack(spacing: 12) {
                        // 倒序排列，最新的在上面
                        let sortedItems = legalCase.items.sorted { $0.date > $1.date }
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
                    .padding(.top, 20)
                    .padding(.bottom, 100)
                }
            }
        }
        .overlay(alignment: .bottom) {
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
            // [新增] 附件管理入口 (核心改动)
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(destination: AttachmentListView(legalCase: legalCase)) {
                    Image(systemName: "paperclip")
                        .foregroundStyle(carbonBlack)
                }
            }
            
            // 原有的更多菜单
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showEditCaseSheet = true } label: { Label("编辑工作详情", systemImage: "pencil") }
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
        .alert("确认删除该事项？", isPresented: $showDeleteItemAlert) {
            Button("删除", role: .destructive) { if let item = itemToDelete { deleteItem(item) } }
            Button("取消", role: .cancel) {}
        }
        .sheet(isPresented: $showEditCaseSheet) {
            AddWorkSheet(caseToEdit: legalCase)
        }
    }
    
    // CRUD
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

// MARK: - 3. 小票头部
struct ReceiptHeader: View {
    let legalCase: LegalCase
    
    var profitTitle: String { legalCase.isArchived ? "最终利润" : "当前净值" }
    var profitValue: Double {
        if legalCase.isArchived { return legalCase.totalIncome - legalCase.totalCost }
        else { return legalCase.projectedProfit }
    }
    
    // 辅助计算
    func processDataLocal(items: [FlowItem]) -> [ChartData] {
        let total = items.reduce(0) { $0 + $1.value }
        guard total > 0 else { return [] }
        let grouped = Dictionary(grouping: items, by: { $0.name })
        let sorted = grouped.map { (key, val) in (key, val.reduce(0) { $0 + $1.value }) }.sorted { $0.1 > $1.1 }
        var result: [ChartData] = []
        let colors: [Color] = [.blue, .orange, .purple, .gray]
        for (index, item) in sorted.prefix(4).enumerated() {
            result.append(ChartData(name: item.0, value: item.1, percentage: item.1/total, color: colors[index % colors.count]))
        }
        let other = sorted.dropFirst(4).reduce(0) { $0 + $1.1 }
        if other > 0 { result.append(ChartData(name: "其他", value: other, percentage: other/total, color: .gray.opacity(0.5))) }
        return result
    }
    var timeDist: [ChartData] { processDataLocal(items: legalCase.items.filter { $0.type == .time }) }
    var costDist: [ChartData] { processDataLocal(items: legalCase.items.filter { $0.type == .cost }) }
    
    var body: some View {
        VStack(spacing: 20) {
            // 标题区
            VStack(spacing: 6) {
                Text(legalCase.name).font(.title2).bold().multilineTextAlignment(.center)
                Text(legalCase.createDate.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day()))
                    .font(.caption).monospaced().foregroundStyle(.secondary)
            }
            
            Divider()
            
            // 指标区
            HStack(spacing: 12) {
                InfoBlock(title: "历经", value: "\(legalCase.durationDays)天", color: .gray)
                InfoBlock(title: profitTitle, value: "¥\(Int(profitValue))", color: .green)
                InfoBlock(title: "真实时薪", value: "¥\(Int(legalCase.realHourlyRate))", color: .purple)
            }
            
            Divider()
            
            // 资金进度条
            VStack(spacing: 8) {
                HStack {
                    Text("合同进度").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    HStack(spacing: 2) {
                        Text("¥\(Int(legalCase.validFeeIncome))")
                        if legalCase.extraIncome > 0 {
                            Text("+ ¥\(Int(legalCase.extraIncome))").foregroundStyle(.orange).font(.caption2)
                        }
                    }.font(.caption).foregroundStyle(.secondary)
                }
                
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.gray.opacity(0.1)).frame(height: 10)
                        let progress = min(legalCase.validFeeIncome / max(legalCase.revenueCap, 1), 1.0)
                        Capsule().fill(LinearGradient(colors: [.green.opacity(0.6), .green], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * progress, height: 10)
                        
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
            
            // 耗时分布
            HStack(spacing: 16) {
                SmartPieChart(data: timeDist, colorScheme: .blue).frame(width: 80, height: 80)
                VStack(spacing: 6) {
                    HStack { Text("耗时分布").font(.caption).bold().foregroundStyle(.secondary); Spacer() }
                    ChartLegendList(data: timeDist, unit: "h")
                }
            }.padding(.vertical, 4)
            
            Divider()
            
            // 成本分布
            HStack(spacing: 16) {
                if costDist.isEmpty {
                    ContentUnavailableView("无成本", systemImage: "creditcard").scaleEffect(0.6).frame(height: 80)
                } else {
                    SmartPieChart(data: costDist, colorScheme: .orange).frame(width: 80, height: 80)
                    VStack(spacing: 6) {
                        HStack {
                            Text("成本分布").font(.caption).bold().foregroundStyle(.secondary)
                            Spacer()
                            Text("红线 ¥\(Int(legalCase.costLimit))").font(.caption2).foregroundStyle(legalCase.totalCost > legalCase.costLimit ? .red : .secondary)
                        }
                        ChartLegendList(data: costDist, unit: "¥")
                    }
                }
            }.padding(.vertical, 4)
        }
        .padding(24)
        .background(Color.white)
        .overlay(alignment: .topTrailing) {
            if legalCase.isArchived {
                StampView(rating: legalCase.rating).rotationEffect(.degrees(-15)).scaleEffect(0.8).padding(.top, 10).padding(.trailing, 10).allowsHitTesting(false)
            }
        }
    }
}

// MARK: - 4. 辅助子组件

struct InfoBlock: View {
    let title: String; let value: String; let color: Color
    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(.system(size: 10)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 14, weight: .bold, design: .monospaced)).foregroundStyle(color)
        }.frame(maxWidth: .infinity).padding(.vertical, 8).background(color.opacity(0.08)).cornerRadius(8)
    }
}

struct ChartLegendList: View {
    let data: [ChartData]; let unit: String
    var body: some View {
        VStack(spacing: 4) {
            ForEach(data.prefix(4)) { item in
                HStack(spacing: 8) {
                    // 优化：文字区域加宽到105，显示更多内容
                    Text(item.name)
                        .font(.caption2)
                        .lineLimit(1)
                        .frame(width: 105, alignment: .leading)
                        .foregroundStyle(.secondary)
                    
                    GeometryReader { g in
                        Capsule().fill(Color.gray.opacity(0.2))
                        Capsule().fill(item.color).frame(width: max(g.size.width * item.percentage, 2))
                    }.frame(height: 4)
                    
                    Text("\(Int(item.value))\(unit)")
                        .font(.caption2)
                        .monospaced()
                        .layoutPriority(1)
                }
            }
        }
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

struct FlowItemRow: View {
    let item: FlowItem; let black: Color; let red: Color
    var body: some View {
        HStack {
            VStack(alignment: .trailing, spacing: 2) {
                Text(item.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day()))
                    .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                Text(item.date.formatted(date: .omitted, time: .shortened)).font(.caption2).bold()
            }.frame(width: 85, alignment: .trailing)
            
            Group {
                switch item.type {
                case .time: CapsuleView(text: item.name, note: item.note, value: "\(String(format: "%.1f", item.value))h", color: black, textColor: .white)
                case .cost: BorderView(text: item.name, note: item.note, value: "-¥\(Int(item.value))", color: red)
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
                    .font(.subheadline.monospaced()).foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 10).background(Color.green).clipShape(Capsule())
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
