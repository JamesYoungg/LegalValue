import SwiftUI
import SwiftData
import PhotosUI
import PDFKit

// 临时模型
struct ScannedItem: Identifiable {
    let id = UUID()
    var rawData: Data
    var isPDF: Bool
    var thumbnail: UIImage?
    var data: ParsedInvoiceData
    var isDuplicate: Bool = false
    var isSelected: Bool = true
}

struct InvoiceImportSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // ✅ 新增：接收外部传入的文件 URL
    var externalURLs: [URL] = []
    
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var showFileImporter = false
    @State private var isProcessing = false
    @State private var progressInfo = ""
    
    @State private var scannedItems: [ScannedItem] = []
    @State private var editingItemID: UUID?
    
    var body: some View {
        NavigationStack {
            VStack {
                if scannedItems.isEmpty {
                    emptyStateView
                } else {
                    resultListView
                }
            }
            .navigationTitle("导入发票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                if !scannedItems.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showFileImporter = true } label: { Image(systemName: "plus") }
                    }
                }
            }
            .onChange(of: selectedPhotos) { _, newItems in processPhotos(newItems) }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: true) { res in
                if case .success(let urls) = res { processExternalFiles(urls) }
            }
            .sheet(item: Binding(
                get: { scannedItems.first { $0.id == editingItemID } },
                set: { newItem in
                    if let newItem = newItem, let idx = scannedItems.firstIndex(where: { $0.id == newItem.id }) {
                        scannedItems[idx] = newItem
                    }
                    editingItemID = nil
                }
            )) { item in
                DraftEditSheet(item: item) { updatedItem in
                    if let idx = scannedItems.firstIndex(where: { $0.id == updatedItem.id }) {
                        scannedItems[idx] = updatedItem
                    }
                    editingItemID = nil
                }
            }
            // ✅ 页面出现时，如果有外部文件，立即处理
            .onAppear {
                if !externalURLs.isEmpty {
                    // 稍微延迟一下，确保视图加载完毕
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        processExternalFiles(externalURLs)
                    }
                }
            }
        }
    }
    
    // MARK: - 视图组件
    var emptyStateView: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "doc.viewfinder")
                .font(.system(size: 60)).foregroundStyle(.blue.opacity(0.8)).padding(.bottom, 10)
            Text("开始整理您的票据").font(.title2).bold()
            Text("支持批量导入图片或 PDF\n系统将自动识别金额并查重").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.bottom, 30)
            
            VStack(spacing: 16) {
                PhotosPicker(selection: $selectedPhotos, matching: .images, photoLibrary: .shared()) {
                    ImportButtonCard(title: "选择照片", subtitle: "支持多图批量识别", icon: "photo.stack", color: .blue)
                }
                Button { showFileImporter = true } label: {
                    ImportButtonCard(title: "导入文件", subtitle: "支持微信/支付宝 PDF", icon: "folder.badge.plus", color: .orange)
                }
            }
            .padding(.horizontal, 30)
            Spacer()
            Spacer()
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .overlay {
            if isProcessing {
                ZStack {
                    Color.black.opacity(0.3).ignoresSafeArea()
                    VStack(spacing: 16) {
                        ProgressView().controlSize(.large).tint(.white)
                        Text(progressInfo).foregroundStyle(.white).bold()
                    }
                    .padding(30).background(.ultraThinMaterial).cornerRadius(16)
                }
            }
        }
    }
    
    var resultListView: some View {
        VStack(spacing: 0) {
            HStack {
                Text("已识别 \(scannedItems.count) 张发票").font(.subheadline).bold().foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal).padding(.vertical, 12).background(Color(uiColor: .systemGroupedBackground))
            
            List {
                ForEach($scannedItems) { $item in
                    DraftRowView(item: $item)
                        .contentShape(Rectangle())
                        .onTapGesture { editingItemID = item.id }
                        .swipeActions {
                            Button(role: .destructive) {
                                if let idx = scannedItems.firstIndex(where: { $0.id == item.id }) { scannedItems.remove(at: idx) }
                            } label: { Label("移除", systemImage: "trash") }
                        }
                }
            }
            .listStyle(.plain)
            
            VStack(spacing: 12) {
                let count = scannedItems.filter { $0.isSelected }.count
                let amount = scannedItems.filter { $0.isSelected }.reduce(0) { $0 + ($1.data.amount ?? 0) }
                
                HStack {
                    VStack(alignment: .leading) {
                        Text("即将入库").font(.caption).foregroundStyle(.secondary)
                        Text("\(count) 张").font(.headline)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("总金额").font(.caption).foregroundStyle(.secondary)
                        Text("¥\(String(format: "%.2f", amount))").font(.title3).bold().foregroundStyle(.blue)
                    }
                }
                .padding(.horizontal)
                
                Button { saveAll() } label: {
                    Text("确认全部入库")
                        .font(.headline).frame(maxWidth: .infinity).padding()
                        .background(count > 0 ? Color.blue : Color.gray).foregroundStyle(.white).cornerRadius(12)
                }
                .disabled(count == 0)
                .padding(.horizontal)
            }
            .padding(.vertical).background(.ultraThinMaterial)
        }
    }
    
    // MARK: - 处理逻辑
    func processPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        isProcessing = true
        Task {
            for (index, item) in items.enumerated() {
                await MainActor.run { progressInfo = "正在识别第 \(index + 1) / \(items.count) 张..." }
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let res = await InvoiceParser.shared.parse(data: data, isPDF: false)
                    await checkAndAppend(res, rawData: data, isPDF: false)
                }
            }
            await MainActor.run { isProcessing = false; selectedPhotos = [] }
        }
    }
    
    // ✅ 统一处理外部文件 (支持 PDF 和 图片 URL)
    func processExternalFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        isProcessing = true
        Task {
            for (index, url) in urls.enumerated() {
                await MainActor.run { progressInfo = "正在解析第 \(index + 1) / \(urls.count) 个文件..." }
                
                // 1. 安全访问
                let canAccess = url.startAccessingSecurityScopedResource()
                defer { if canAccess { url.stopAccessingSecurityScopedResource() } }
                
                guard let data = try? Data(contentsOf: url) else { continue }
                
                // 2. 判断类型 (简单的后缀判断，也可优化为UTI)
                let isPDF = url.pathExtension.lowercased() == "pdf"
                
                // 3. 解析
                let res = await InvoiceParser.shared.parse(data: data, isPDF: isPDF)
                await checkAndAppend(res, rawData: data, isPDF: isPDF)
            }
            await MainActor.run { isProcessing = false }
        }
    }
    
    @MainActor
    func checkAndAppend(_ data: ParsedInvoiceData, rawData: Data, isPDF: Bool) {
        var isDup = false
        if let num = data.number, !num.isEmpty {
            let descriptor = FetchDescriptor<InvoiceItem>(predicate: #Predicate { $0.invoiceNumber == num })
            if let count = try? modelContext.fetchCount(descriptor), count > 0 { isDup = true }
        }
        
        let thumb = generateThumbnail(from: rawData, isPDF: isPDF)
        let newItem = ScannedItem(rawData: rawData, isPDF: isPDF, thumbnail: thumb, data: data, isDuplicate: isDup, isSelected: !isDup)
        withAnimation { scannedItems.append(newItem) }
    }
    
    func generateThumbnail(from data: Data, isPDF: Bool) -> UIImage? {
        if isPDF {
            guard let document = PDFDocument(data: data), let page = document.page(at: 0) else { return nil }
            let pageRect = page.bounds(for: .mediaBox)
            let renderer = UIGraphicsImageRenderer(size: pageRect.size)
            return renderer.image { ctx in
                UIColor.white.set()
                ctx.fill(pageRect)
                ctx.cgContext.translateBy(x: 0.0, y: pageRect.size.height)
                ctx.cgContext.scaleBy(x: 1.0, y: -1.0)
                page.draw(with: .mediaBox, to: ctx.cgContext)
            }
        } else {
            return UIImage(data: data)
        }
    }
    
    func saveAll() {
        for item in scannedItems where item.isSelected {
            let invoice = InvoiceItem(
                number: item.data.number ?? "无单号",
                date: item.data.date ?? Date(),
                amount: item.data.amount ?? 0,
                seller: item.data.seller ?? "未知商户",
                category: item.data.category ?? "其他",
                image: item.rawData,
                isPDF: item.isPDF
            )
            modelContext.insert(invoice)
        }
        try? modelContext.save()
        dismiss()
    }
}

// 辅助组件
struct ImportButtonCard: View {
    let title: String; let subtitle: String; let icon: String; let color: Color
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon).font(.title).foregroundStyle(.white).frame(width: 50, height: 50).background(color).cornerRadius(12)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(.primary)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .padding().background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
}

struct DraftRowView: View {
    @Binding var item: ScannedItem
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Color.gray.opacity(0.1)
                if let img = item.thumbnail {
                    Image(uiImage: img).resizable().aspectRatio(contentMode: .fill).frame(width: 56, height: 56).clipped()
                } else { Image(systemName: "doc.text").font(.largeTitle).foregroundStyle(.gray) }
                if item.isPDF {
                    VStack { Spacer(); Text("PDF").font(.system(size: 8, weight: .bold)).padding(2).background(.red).foregroundStyle(.white).cornerRadius(2) }.padding(2)
                }
            }
            .frame(width: 56, height: 56).cornerRadius(8).overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.2), lineWidth: 1))
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.data.seller ?? "未知销售方").font(.headline).lineLimit(1)
                    Spacer()
                    if item.isDuplicate { Text("已存在").font(.caption2).padding(4).background(Color.orange.opacity(0.1)).foregroundStyle(.orange).cornerRadius(4) }
                }
                HStack(alignment: .bottom) {
                    Text("¥").font(.caption).foregroundStyle(.blue).padding(.bottom, 2)
                    Text("\(String(format: "%.2f", item.data.amount ?? 0))").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(.blue)
                    Spacer()
                    Text(item.data.category ?? "类目").font(.caption).padding(.horizontal, 6).padding(.vertical, 2).background(Color.gray.opacity(0.1)).cornerRadius(4)
                }
            }
            Toggle("", isOn: $item.isSelected).labelsHidden()
        }.padding(.vertical, 4)
    }
}

struct DraftEditSheet: View {
    @State var item: ScannedItem; var onSave: (ScannedItem) -> Void; @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("票面") {
                    if let img = item.thumbnail { Image(uiImage: img).resizable().aspectRatio(contentMode: .fit).frame(maxHeight: 200).cornerRadius(8) }
                }
                Section("信息") {
                    HStack { Text("金额"); Spacer(); TextField("0", value: $item.data.amount, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    DatePicker("日期", selection: Binding(get: { item.data.date ?? Date() }, set: { item.data.date = $0 }), displayedComponents: .date)
                    TextField("商户", text: Binding(get: { item.data.seller ?? "" }, set: { item.data.seller = $0 }))
                    TextField("类目", text: Binding(get: { item.data.category ?? "" }, set: { item.data.category = $0 }))
                    TextField("票号", text: Binding(get: { item.data.number ?? "" }, set: { item.data.number = $0 }))
                }
                Button("保存") { onSave(item); dismiss() }
            }
            .navigationTitle("编辑").toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
        }
    }
}
