import SwiftUI
import PDFKit

struct AddWorkSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    var caseToEdit: LegalCase?
    
    // 基础信息
    @State private var name: String = ""
    @State private var revenueCap: String = ""
    @State private var costLimit: String = ""
    @State private var selectedType: String = "民事"
    @State private var customType: String = ""
    @State private var isCustomType = false
    @State private var note: String = ""
    
    // 诉讼信息
    @State private var caseNumber: String = ""
    @State private var courtDate: Date = Date()
    @State private var hasCourtDate: Bool = false
    @State private var courtLocation: String = ""
    
    // 文件导入状态
    @State private var showFileImporter = false
    @State private var isParsing = false
    @State private var parseMessage: String? = nil
    
    let defaultTypes = ["民事", "刑事", "顾问", "非诉", "行政", "仲裁"]
    
    var body: some View {
        NavigationStack {
            Form {
                Section("智能助手 (仅限识别传票)") {
                    Button {
                        showFileImporter = true
                    } label: {
                        HStack {
                            Image(systemName: "doc.viewfinder")
                                .font(.title2)
                                .foregroundStyle(.white)
                            VStack(alignment: .leading) {
                                Text("上传传票自动识别")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text("识别案号、时间、地点")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                            Spacer()
                            if isParsing {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.5))
                            }
                        }
                        .padding(8)
                        .background(Color.blue)
                        .cornerRadius(8)
                    }
                    
                    if let msg = parseMessage {
                        Text(msg).font(.caption).foregroundStyle(.secondary)
                    }
                }
                
                Section("基本信息") {
                    TextField("案件/项目名称", text: $name)
                    TextField("案号 (可选)", text: $caseNumber)
                    
                    Picker("案件类型", selection: $selectedType) {
                        ForEach(defaultTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                        Text("自定义...").tag("Custom")
                    }
                    .onChange(of: selectedType) { _, newValue in
                        withAnimation { isCustomType = (newValue == "Custom") }
                    }
                    
                    if isCustomType {
                        TextField("输入自定义类型", text: $customType).foregroundStyle(.blue)
                    }
                }
                
                Section("开庭/重要节点") {
                    Toggle("已定开庭时间", isOn: $hasCourtDate.animation())
                    if hasCourtDate {
                        DatePicker("开庭时间", selection: $courtDate, displayedComponents: [.date, .hourAndMinute])
                            .environment(\.locale, Locale(identifier: "zh_CN"))
                        TextField("开庭地点", text: $courtLocation)
                    }
                }
                
                Section("财务预算") {
                    TextField("合同总额", text: $revenueCap).keyboardType(.decimalPad)
                    TextField("成本红线", text: $costLimit).keyboardType(.decimalPad)
                }
                
                Section("备注") {
                    TextEditor(text: $note).frame(height: 80)
                }
            }
            .navigationTitle(caseToEdit == nil ? "新建工作" : "编辑工作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }.disabled(name.isEmpty)
                }
            }
            .onAppear { loadData() }
            // [彻底修复处] 显式处理数组结果
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        processSummonsFile(at: url)
                    }
                case .failure(let error):
                    parseMessage = "读取失败: \(error.localizedDescription)"
                }
            }
        }
    }
    
    private func loadData() {
        if let c = caseToEdit {
            name = c.name
            revenueCap = String(Int(c.revenueCap))
            costLimit = String(Int(c.costLimit))
            note = c.caseNote
            caseNumber = c.caseNumber
            courtLocation = c.courtLocation
            if let date = c.courtDate {
                hasCourtDate = true
                courtDate = date
            }
            if defaultTypes.contains(c.caseType) {
                selectedType = c.caseType
            } else {
                selectedType = "Custom"
                customType = c.caseType
                isCustomType = true
            }
        }
    }
    
    private func processSummonsFile(at url: URL) {
        isParsing = true
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        if let data = try? Data(contentsOf: url) {
            let parsed = SummonsParser.shared.parse(pdfData: data)
            withAnimation {
                if let cn = parsed.caseNumber { self.caseNumber = cn }
                if let cd = parsed.courtTime { self.hasCourtDate = true; self.courtDate = cd }
                if let loc = parsed.location { self.courtLocation = loc }
                parseMessage = "智能识别完成"
                isParsing = false
            }
        }
    }
    
    private func save() {
        let finalType = isCustomType ? customType : selectedType
        let revenue = Double(revenueCap) ?? 0
        let limit = Double(costLimit) ?? 0
        
        if let c = caseToEdit {
            c.name = name
            c.caseType = finalType
            c.revenueCap = revenue
            c.costLimit = limit
            c.caseNote = note
            c.caseNumber = caseNumber
            c.courtDate = hasCourtDate ? courtDate : nil
            c.courtLocation = courtLocation
        } else {
            let newCase = LegalCase(name: name, caseType: finalType, revenueCap: revenue, costLimit: limit)
            newCase.caseNumber = caseNumber
            newCase.courtDate = hasCourtDate ? courtDate : nil
            newCase.courtLocation = courtLocation
            newCase.caseNote = note
            modelContext.insert(newCase)
        }
        try? modelContext.save()
        dismiss()
    }
}
