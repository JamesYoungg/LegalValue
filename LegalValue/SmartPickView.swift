import SwiftUI
import SwiftData

struct SmartPickView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Query(sort: \InvoiceItem.issueDate)
    private var allInvoices: [InvoiceItem]
    
    @AppStorage("invoiceValidityDays") private var validityDays: Int = 180
    @FocusState private var isInputFocused: Bool
    
    var allUnused: [InvoiceItem] { allInvoices.filter { $0.status == .unused } }
    
    @State var targetAmount: Double
    @State private var selectedInvoiceIDs: Set<UUID> = []
    
    var currentTotal: Double {
        allUnused.filter { selectedInvoiceIDs.contains($0.id) }.reduce(0) { $0 + $1.amount }
    }
    
    var progress: Double { min(currentTotal / max(targetAmount, 1), 1.0) }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: 20) {
                    VStack(spacing: 8) {
                        Text("目标金额").font(.caption).foregroundStyle(.white.opacity(0.8))
                        TextField("金额", value: $targetAmount, format: .number)
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .keyboardType(.decimalPad)
                            .focused($isInputFocused)
                    }
                    VStack(spacing: 6) {
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.2))
                                Capsule().fill(currentTotal >= targetAmount ? Color.green : Color.orange)
                                    .frame(width: g.size.width * progress)
                            }
                        }
                        .frame(height: 12)
                        HStack {
                            Text("已选: ¥\(Int(currentTotal))")
                            Spacer()
                            if currentTotal >= targetAmount {
                                Text("已超 ¥\(Int(currentTotal - targetAmount))").foregroundStyle(.green.opacity(0.9))
                            } else {
                                Text("还差 ¥\(Int(targetAmount - currentTotal))").foregroundStyle(.white.opacity(0.8))
                            }
                        }
                        .font(.caption).bold().foregroundStyle(.white)
                    }
                }
                .padding(30).background(Color.blue)
                .onTapGesture { isInputFocused = false }
                
                List {
                    Section {
                        Button {
                            autoPick()
                            isInputFocused = false
                        } label: {
                            HStack { Image(systemName: "wand.and.stars"); Text("智能推荐组合") }
                                .frame(maxWidth: .infinity).bold()
                        }
                        .listRowBackground(Color(uiColor: .systemGroupedBackground))
                    }
                    Section("手动微调") {
                        ForEach(allUnused) { invoice in
                            HStack {
                                Image(systemName: selectedInvoiceIDs.contains(invoice.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.title3).foregroundStyle(selectedInvoiceIDs.contains(invoice.id) ? .blue : .gray)
                                VStack(alignment: .leading) {
                                    HStack {
                                        Text(invoice.category).font(.subheadline).bold()
                                        if invoice.checkExpiry(validDays: validityDays) {
                                            Text("快过期").font(.caption2).foregroundStyle(.red).bold()
                                        }
                                    }
                                    Text(invoice.sellerName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Text("¥\(Int(invoice.amount))").monospaced()
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if selectedInvoiceIDs.contains(invoice.id) { selectedInvoiceIDs.remove(invoice.id) }
                                else { selectedInvoiceIDs.insert(invoice.id) }
                            }
                        }
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("生成报销包") { generateBatch() }.disabled(currentTotal <= 0)
                }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("完成") { isInputFocused = false } }
            }
            .onAppear { autoPick() }
        }
    }
    
    // ✅ 智能算法 v3.0：多策略竞争
    func autoPick() {
        // 1. 基础集：过期票必须选
        let expiring = allUnused.filter { $0.checkExpiry(validDays: validityDays) }
        let baseSum = expiring.reduce(0) { $0 + $1.amount }
        let baseIDs = Set(expiring.map { $0.id })
        
        // 如果光过期票就够了
        if baseSum >= targetAmount {
            withAnimation { selectedInvoiceIDs = baseIDs }
            return
        }
        
        let gap = targetAmount - baseSum
        let pool = allUnused.filter { !baseIDs.contains($0.id) }
        
        // 如果池子里没票了，就只选过期票
        if pool.isEmpty {
            withAnimation { selectedInvoiceIDs = baseIDs }
            return
        }

        // --- 策略 A：贪心填坑 (适合用小票凑数) ---
        // 逻辑：先用最大的票把坑填得差不多，最后用最小的能覆盖剩余坑的票收尾
        let solutionA = runStrategyA(pool: pool, gap: gap)
        
        // --- 策略 B：单张覆盖 (适合有一张大票正好能覆盖) ---
        // 逻辑：找一张 >= gap 的最小票
        let solutionB = runStrategyB(pool: pool, gap: gap)
        
        // --- 策略 C：积少成多 (适合没有大票，只能堆小票) ---
        // 逻辑：从小到大拿，直到够了
        let solutionC = runStrategyC(pool: pool, gap: gap)
        
        // 比较谁优：总金额 >= gap 且 溢出最小
        let candidates = [solutionA, solutionB, solutionC]
        let bestSolution = candidates
            .filter { $0.sum >= gap } // 必须达标
            .sorted { $0.sum < $1.sum } // 溢出越少越好
            .first ?? solutionA // 兜底
        
        // 合并结果
        var finalIDs = baseIDs
        finalIDs.formUnion(bestSolution.ids)
        withAnimation { selectedInvoiceIDs = finalIDs }
    }
    
    struct Solution { var ids: Set<UUID>; var sum: Double }
    
    // 策略 A：降序填坑 + 最小溢出补丁
    func runStrategyA(pool: [InvoiceItem], gap: Double) -> Solution {
        let sortedDesc = pool.sorted { $0.amount > $1.amount }
        var currentGap = gap
        var picked: Set<UUID> = []
        var sum: Double = 0
        var remainingPool: [InvoiceItem] = []
        
        for item in sortedDesc {
            if item.amount <= currentGap {
                picked.insert(item.id)
                sum += item.amount
                currentGap -= item.amount
            } else {
                remainingPool.append(item)
            }
        }
        
        // 还有缺口，找一个最小能覆盖的
        if currentGap > 0 {
            // remainingPool 里的都 > currentGap (因为降序遍历下来的)
            // 找 remainingPool 里最小的一个 (即最后一个)
            if let bestFit = remainingPool.last {
                picked.insert(bestFit.id)
                sum += bestFit.amount
            }
        }
        return Solution(ids: picked, sum: sum)
    }
    
    // 策略 B：单张最小覆盖
    func runStrategyB(pool: [InvoiceItem], gap: Double) -> Solution {
        let validSingles = pool.filter { $0.amount >= gap }
        if let best = validSingles.min(by: { $0.amount < $1.amount }) {
            return Solution(ids: [best.id], sum: best.amount)
        }
        return Solution(ids: [], sum: 0) // 无解
    }
    
    // 策略 C：升序累加
    func runStrategyC(pool: [InvoiceItem], gap: Double) -> Solution {
        let sortedAsc = pool.sorted { $0.amount < $1.amount }
        var picked: Set<UUID> = []
        var sum: Double = 0
        for item in sortedAsc {
            picked.insert(item.id)
            sum += item.amount
            if sum >= gap { break }
        }
        return Solution(ids: picked, sum: sum)
    }
    
    func generateBatch() {
        let batch = ReimbursementBatch(target: targetAmount, actual: currentTotal, note: "智能凑单 \(Date().formatted(date: .numeric, time: .omitted))")
        modelContext.insert(batch)
        let pickedInvoices = allUnused.filter { selectedInvoiceIDs.contains($0.id) }
        for inv in pickedInvoices {
            inv.status = .used
            inv.reimbursementBatch = batch
        }
        try? modelContext.save()
        dismiss()
    }
}
