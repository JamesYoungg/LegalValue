import SwiftUI
import SwiftData
import PDFKit
import PhotosUI

struct AddWorkSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var caseToEdit: LegalCase?
    
    // 表单字段
    @State private var name: String = ""
    @State private var revenueCap: String = ""
    @State private var costLimit: String = ""
    
    // [修改点1] 定义标准类型数组，确保逻辑统一
    private let standardTypes = ["民事", "刑事", "顾问", "非诉", "行政", "仲裁"]
    @State private var selectedType: String = "民事"
    @State private var customType: String = "" // 存储自定义输入的文字
    
    @State private var note: String = ""
    @State private var caseNumber: String = ""
    @State private var courtDate: Date = Date()
    @State private var hasCourtDate: Bool = false
    @State private var courtLocation: String = ""
    
    // OCR 相关状态
    @State private var showFileImporter = false
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isParsing = false
    @State private var parseMessage: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                // MARK: - 1. 智能填表
                Section("智能填表 (PDF 或 传票照片)") {
                    HStack(spacing: 12) {
                        Button { showFileImporter = true } label: {
                            Label("PDF 传票", systemImage: "doc.plaintext").frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered)
                        Button { showPhotoPicker = true } label: {
                            Label("照片传票", systemImage: "photo").frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered)
                    }
                    if isParsing { ProgressView("AI 解析中...") }
                    if let msg = parseMessage { Text(msg).font(.caption).foregroundStyle(.blue).bold() }
                }
                
                // MARK: - 2. 基本信息 (含自定义类型逻辑)
                Section("基本信息") {
                    TextField("案件名称", text: $name)
                    TextField("案号 (可选)", text: $caseNumber)
                    
                    // 类型选择器
                    Picker("案件类型", selection: $selectedType) {
                        ForEach(standardTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                        Text("自定义...").tag("Custom")
                    }
                    
                    // [关键修改] 只有选了自定义，才显示这个输入框
                    if selectedType == "Custom" {
                        TextField("请输入类型 (如: 劳动争议)", text: $customType)
                            .foregroundStyle(.blue)
                    }
                }
                
                // MARK: - 3. 开庭节点
                Section("开庭节点") {
                    Toggle("已定开庭时间", isOn: $hasCourtDate.animation())
                    if hasCourtDate {
                        DatePicker("开庭时间", selection: $courtDate).environment(\.locale, Locale(identifier: "zh_CN"))
                        TextField("开庭地点", text: $courtLocation)
                    }
                }
                
                // MARK: - 4. 财务预算
                Section("财务预算") {
                    TextField("合同总额", text: $revenueCap).keyboardType(.decimalPad)
                    TextField("成本红线", text: $costLimit).keyboardType(.decimalPad)
                }
                
                // MARK: - 5. 备注
                Section("备注") { TextEditor(text: $note).frame(height: 80) }
            }
            .navigationTitle(caseToEdit == nil ? "新建工作" : "编辑工作")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() }.disabled(name.isEmpty) }
            }
            .onAppear { loadData() }
            // OCR 逻辑绑定
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
            .onChange(of: selectedPhotoItem) { _, it in if let it = it { handlePhoto(it) } }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { res in
                if case .success(let urls) = res, let url = urls.first { handlePDF(url) }
            }
        }
    }

    // MARK: - OCR 处理逻辑 (保持原样)
    private func handlePhoto(_ item: PhotosPickerItem) {
        isParsing = true
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                // 确保 SummonsParser.shared.parseImage 存在于你的项目中
                let res = await SummonsParser.shared.parseImage(data: data)
                await MainActor.run { applyResult(res) }
            }
        }
    }

    private func handlePDF(_ url: URL) {
        isParsing = true
        guard url.startAccessingSecurityScopedResource() else { return }
        let data = (try? Data(contentsOf: url)) ?? Data()
        url.stopAccessingSecurityScopedResource()
        let res = SummonsParser.shared.parsePDF(data: data)
        applyResult(res)
    }

    private func applyResult(_ res: ParsedSummonsData) {
        withAnimation {
            if let cn = res.caseNumber { self.caseNumber = cn }
            if let cd = res.courtTime { self.hasCourtDate = true; self.courtDate = cd }
            if let loc = res.location { self.courtLocation = loc }
            parseMessage = "识别完成，请核对信息"
            isParsing = false; selectedPhotoItem = nil
        }
    }
    
    // MARK: - 保存逻辑
    private func save() {
        // [关键修改] 如果选了Custom，就取输入框的值，如果输入框为空，默认为"其他"
        let finalType: String
        if selectedType == "Custom" {
            finalType = customType.isEmpty ? "其他" : customType
        } else {
            finalType = selectedType
        }
        
        let rev = Double(revenueCap) ?? 0
        let lim = Double(costLimit) ?? 0
        
        if let c = caseToEdit {
            c.name = name; c.caseType = finalType; c.revenueCap = rev; c.costLimit = lim
            c.caseNote = note; c.caseNumber = caseNumber
            c.courtDate = hasCourtDate ? courtDate : nil; c.courtLocation = courtLocation
        } else {
            let n = LegalCase(name: name, caseType: finalType, revenueCap: rev, costLimit: lim)
            n.caseNumber = caseNumber; n.courtDate = hasCourtDate ? courtDate : nil
            n.courtLocation = courtLocation; n.caseNote = note
            modelContext.insert(n)
        }
        try? modelContext.save(); dismiss()
    }

    // MARK: - 数据加载 (回显)
    private func loadData() {
        guard let c = caseToEdit else { return }
        name = c.name
        revenueCap = String(Int(c.revenueCap))
        costLimit = String(Int(c.costLimit))
        note = c.caseNote
        caseNumber = c.caseNumber
        courtLocation = c.courtLocation
        
        if let d = c.courtDate { hasCourtDate = true; courtDate = d }
        
        // [关键修改] 判断原有类型是否在标准列表里
        if standardTypes.contains(c.caseType) {
            selectedType = c.caseType
        } else {
            selectedType = "Custom"
            customType = c.caseType // 回填自定义的类型文字
        }
    }
}
