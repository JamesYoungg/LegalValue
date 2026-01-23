import SwiftUI
import SwiftData
import PDFKit
import PhotosUI

struct AddWorkSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // [收费逻辑变量]
    @Query private var allCases: [LegalCase]
    @AppStorage("isVIPUser") private var isVIPUser = false
    @State private var showLimitAlert = false
    
    // ✨ [新增] 读取配置的比例
    @AppStorage("commissionRate") private var commissionRate: Double = 0.0
    
    var caseToEdit: LegalCase?
    
    @State private var name: String = ""
    @State private var revenueCap: String = ""
    @State private var costLimit: String = ""
    
    private let standardTypes = ["民事", "刑事", "顾问", "非诉", "行政", "仲裁"]
    @State private var selectedType: String = "民事"
    @State private var customType: String = ""
    
    @State private var note: String = ""
    @State private var caseNumber: String = ""
    @State private var courtDate: Date = Date()
    @State private var hasCourtDate: Bool = false
    @State private var courtLocation: String = ""
    
    // OCR 状态
    @State private var showFileImporter = false
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isParsing = false
    @State private var parseMessage: String? = nil

    var body: some View {
        NavigationStack {
            Form {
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
                
                Section("基本信息") {
                    TextField("案件名称", text: $name)
                    TextField("案号 (可选)", text: $caseNumber)
                    
                    Picker("案件类型", selection: $selectedType) {
                        ForEach(standardTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                        Text("自定义...").tag("Custom")
                    }
                    
                    if selectedType == "Custom" {
                        TextField("请输入类型 (如: 劳动争议)", text: $customType)
                            .foregroundStyle(.blue)
                    }
                }
                
                Section("开庭节点") {
                    Toggle("已定开庭时间", isOn: $hasCourtDate.animation())
                    if hasCourtDate {
                        DatePicker("开庭时间", selection: $courtDate).environment(\.locale, Locale(identifier: "zh_CN"))
                        TextField("开庭地点", text: $courtLocation)
                    }
                }
                
                Section("财务预算") {
                    TextField("合同总额", text: $revenueCap).keyboardType(.decimalPad)
                    TextField("成本红线", text: $costLimit).keyboardType(.decimalPad)
                }
                
                Section("备注") { TextEditor(text: $note).frame(height: 80) }
            }
            .navigationTitle(caseToEdit == nil ? "新建工作" : "编辑工作")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() }.disabled(name.isEmpty) }
            }
            .alert("达到体验上限", isPresented: $showLimitAlert) {
                Button("确定", role: .cancel) { }
            } message: {
                Text("免费版仅支持录入 5 个案件。升级至 Pro 专业版解锁无限录入权限。")
            }
            .onAppear { loadData() }
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
            .onChange(of: selectedPhotoItem) { _, it in if let it = it { handlePhoto(it) } }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { res in
                if case .success(let urls) = res, let url = urls.first { handlePDF(url) }
            }
        }
    }

    // OCR 逻辑
    private func handlePhoto(_ item: PhotosPickerItem) {
        isParsing = true
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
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
    
    private func save() {
        // [拦截检查：新建案件且超过5个]
        if caseToEdit == nil && !isVIPUser && allCases.count >= 5 {
            showLimitAlert = true
            return
        }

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
            // MARK: - 新建逻辑
            let n = LegalCase(name: name, caseType: finalType, revenueCap: rev, costLimit: lim)
            n.caseNumber = caseNumber; n.courtDate = hasCourtDate ? courtDate : nil
            n.courtLocation = courtLocation; n.caseNote = note
            modelContext.insert(n)
            
            // ✨ [核心功能] 自动预提律所抽成
            if commissionRate > 0 && rev > 0 {
                let deduction = rev * commissionRate
                let ratePercent = Int(commissionRate * 100)
                
                let costItem = FlowItem(
                    date: Date(), // 记在当前
                    name: "律所管理费(预提)",
                    type: .cost,
                    value: deduction,
                    note: "自动生成：按合同额 ¥\(Int(rev)) 的 \(ratePercent)% 预提"
                )
                
                // 建立关联
                costItem.legalCase = n
                modelContext.insert(costItem)
                // 确保 SwiftData 关联正确
                n.items.append(costItem)
            }
        }
        try? modelContext.save(); dismiss()
    }

    private func loadData() {
        guard let c = caseToEdit else { return }
        name = c.name
        revenueCap = String(Int(c.revenueCap))
        costLimit = String(Int(c.costLimit))
        note = c.caseNote
        caseNumber = c.caseNumber
        courtLocation = c.courtLocation
        if let d = c.courtDate { hasCourtDate = true; courtDate = d }
        if standardTypes.contains(c.caseType) {
            selectedType = c.caseType
        } else {
            selectedType = "Custom"
            customType = c.caseType
        }
    }
}
