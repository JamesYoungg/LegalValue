import SwiftUI
import SwiftData

struct SmartPickView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Query(sort: \InvoiceItem.issueDate)
    private var allInvoices: [InvoiceItem]
    
    @AppStorage("invoiceValidityDays") private var validityDays: Int = 180
    @FocusState private var isInputFocused: Bool
    
    // 分享相关状态
    @State private var showShareSheet = false
    @State private var itemsToShare: [Any] = []
    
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
                // 1. 顶部仪表盘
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
                
                // 2. 列表区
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
                                    .font(.title3)
                                    .foregroundStyle(selectedInvoiceIDs.contains(invoice.id) ? .blue : .gray)
                                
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
                    Button("生成报销包") { generateBatch() }
                        .disabled(currentTotal <= 0)
                }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("完成") { isInputFocused = false } }
            }
            .sheet(isPresented: $showShareSheet, onDismiss: { dismiss() }) {
                // 使用通用分享组件
                UniversalShareSheet(items: itemsToShare)
            }
            .onAppear { autoPick() }
        }
    }
    
    // MARK: - 智能算法
    func autoPick() {
        let expiring = allUnused.filter { $0.checkExpiry(validDays: validityDays) }
        let baseSum = expiring.reduce(0) { $0 + $1.amount }
        let baseIDs = Set(expiring.map { $0.id })
        
        if baseSum >= targetAmount { withAnimation { selectedInvoiceIDs = baseIDs }; return }
        
        let gap = targetAmount - baseSum
        let pool = allUnused.filter { !baseIDs.contains($0.id) }
        
        if pool.isEmpty { withAnimation { selectedInvoiceIDs = baseIDs }; return }

        let solutionA = runStrategyA(pool: pool, gap: gap)
        let solutionB = runStrategyB(pool: pool, gap: gap)
        let solutionC = runStrategyC(pool: pool, gap: gap)
        
        let candidates = [solutionA, solutionB, solutionC]
        let bestSolution = candidates
            .filter { $0.sum >= gap }
            .sorted { $0.sum < $1.sum }
            .first ?? solutionA
        
        var finalIDs = baseIDs
        finalIDs.formUnion(bestSolution.ids)
        withAnimation { selectedInvoiceIDs = finalIDs }
    }
    
    struct Solution { var ids: Set<UUID>; var sum: Double }
    
    func runStrategyA(pool: [InvoiceItem], gap: Double) -> Solution {
        let sortedDesc = pool.sorted { $0.amount > $1.amount }
        var currentGap = gap; var picked: Set<UUID> = []; var sum: Double = 0; var remainingPool: [InvoiceItem] = []
        for item in sortedDesc {
            if item.amount <= currentGap { picked.insert(item.id); sum += item.amount; currentGap -= item.amount }
            else { remainingPool.append(item) }
        }
        if currentGap > 0, let bestFit = remainingPool.last { picked.insert(bestFit.id); sum += bestFit.amount }
        return Solution(ids: picked, sum: sum)
    }
    
    func runStrategyB(pool: [InvoiceItem], gap: Double) -> Solution {
        if let best = pool.filter({ $0.amount >= gap }).min(by: { $0.amount < $1.amount }) { return Solution(ids: [best.id], sum: best.amount) }
        return Solution(ids: [], sum: 0)
    }
    
    func runStrategyC(pool: [InvoiceItem], gap: Double) -> Solution {
        let sortedAsc = pool.sorted { $0.amount < $1.amount }
        var picked: Set<UUID> = []; var sum: Double = 0
        for item in sortedAsc { picked.insert(item.id); sum += item.amount; if sum >= gap { break } }
        return Solution(ids: picked, sum: sum)
    }
    
    // MARK: - 生成与导出逻辑
    func generateBatch() {
        let batch = ReimbursementBatch(target: targetAmount, actual: currentTotal, note: "凑单 \(Date().formatted(date: .numeric, time: .omitted))")
        modelContext.insert(batch)
        let pickedInvoices = allUnused.filter { selectedInvoiceIDs.contains($0.id) }
        
        for inv in pickedInvoices {
            inv.status = .used
            inv.reimbursementBatch = batch
        }
        try? modelContext.save()
        
        prepareExportFiles(batch: batch, invoices: pickedInvoices)
    }
    
    func prepareExportFiles(batch: ReimbursementBatch, invoices: [InvoiceItem]) {
        let fileManager = FileManager.default
        let folderName = "报销包_\(Date().formatted(date: .numeric, time: .omitted))_¥\(Int(batch.actualAmount))"
            .replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        
        let tempFolderURL = fileManager.temporaryDirectory.appendingPathComponent(folderName)
        
        do {
            // 1. 创建文件夹
            if fileManager.fileExists(atPath: tempFolderURL.path) { try fileManager.removeItem(at: tempFolderURL) }
            try fileManager.createDirectory(at: tempFolderURL, withIntermediateDirectories: true)
            
            // 2. 写入文件和CSV
            var csvContent = "\u{FEFF}序号,开票日期,类别,销售方,金额,文件名\n" // 加 BOM 头防止 Excel 乱码
            
            for (index, inv) in invoices.enumerated() {
                let ext = inv.isPDF ? "pdf" : "jpg"
                let fileName = "\(index + 1)_\(inv.category)_¥\(Int(inv.amount)).\(ext)"
                let fileURL = tempFolderURL.appendingPathComponent(fileName)
                
                if let data = inv.imageData { try data.write(to: fileURL) }
                
                let dateStr = inv.issueDate.formatted(date: .numeric, time: .omitted)
                let cleanSeller = inv.sellerName.replacingOccurrences(of: ",", with: " ")
                let row = "\(index + 1),\(dateStr),\(inv.category),\(cleanSeller),\(inv.amount),\(fileName)\n"
                csvContent.append(row)
            }
            
            let csvURL = tempFolderURL.appendingPathComponent("报销清单.csv")
            try csvContent.write(to: csvURL, atomically: true, encoding: .utf8)
            
            // 3. ✅ 核心修改：将文件夹压缩为 ZIP
            if let zipURL = zipFolder(sourceURL: tempFolderURL) {
                // 分享 ZIP 文件
                self.itemsToShare = [zipURL]
                self.showShareSheet = true
                
                // 压缩成功后，可以删除原始文件夹节省空间
                try? fileManager.removeItem(at: tempFolderURL)
            } else {
                // 如果压缩失败（极少情况），降级为分享文件夹
                self.itemsToShare = [tempFolderURL]
                self.showShareSheet = true
            }
            
        } catch {
            print("导出失败: \(error)")
            dismiss()
        }
    }
    
    // MARK: - 🗜️ 压缩辅助函数 (使用系统原生 NSFileCoordinator)
    func zipFolder(sourceURL: URL) -> URL? {
        var archiveURL: URL?
        let coordinator = NSFileCoordinator()
        var error: NSError?
        
        // 利用系统 "forUploading" 选项，iOS 会自动在后台把目录打包成 ZIP
        coordinator.coordinate(readingItemAt: sourceURL, options: [.forUploading], error: &error) { zipUrl in
            // zipUrl 是系统临时的，我们需要把它拷贝出来
            let tempDir = FileManager.default.temporaryDirectory
            let finalName = sourceURL.lastPathComponent + ".zip"
            let destinationURL = tempDir.appendingPathComponent(finalName)
            
            do {
                if FileManager.default.fileExists(atPath: destinationURL.path) {
                    try FileManager.default.removeItem(at: destinationURL)
                }
                try FileManager.default.copyItem(at: zipUrl, to: destinationURL)
                archiveURL = destinationURL
            } catch {
                print("ZIP Copy failed: \(error)")
            }
        }
        
        if let error = error {
            print("Coordinator error: \(error)")
            return nil
        }
        
        return archiveURL
    }
}
