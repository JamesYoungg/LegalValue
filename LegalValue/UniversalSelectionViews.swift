import SwiftUI
import SwiftData
import PDFKit
import Vision

// MARK: - 1. 通用案件选择器 (保持不变)
struct CasePickerSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let fileURL: URL
    let mode: PickerMode
    var onCaseSelected: (LegalCase) -> Void
    
    enum PickerMode { case summons, attachment }
    
    @Query(sort: \LegalCase.createDate, order: .reverse)
    private var cases: [LegalCase]
    
    @State private var showCreateCase = false
    @State private var newCaseName = ""
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { showCreateCase = true } label: {
                        Label("新建案件", systemImage: "plus.circle.fill").font(.headline)
                    }
                }
                Section("选择现有案件") {
                    if cases.isEmpty {
                        ContentUnavailableView("暂无案件", systemImage: "briefcase")
                    } else {
                        ForEach(cases) { legalCase in
                            Button { onCaseSelected(legalCase) } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(legalCase.name).font(.headline)
                                        Text(legalCase.caseType).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: mode == .summons ? "scroll" : "folder")
                                        .foregroundStyle(mode == .summons ? .purple.opacity(0.5) : .orange.opacity(0.5))
                                }
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }
            .navigationTitle(mode == .summons ? "关联案件" : "选择归档案件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
            .alert("新建案件", isPresented: $showCreateCase) {
                TextField("案件名称", text: $newCaseName)
                Button("取消", role: .cancel) { }
                Button("创建") {
                    let newCase = LegalCase(name: newCaseName, caseType: "一般案件", revenueCap: 0, costLimit: 0)
                    modelContext.insert(newCase)
                    onCaseSelected(newCase)
                }
            }
        }
    }
}

// MARK: - 2. 文件夹选择与保存器 (修复保存失败)
struct FolderPickerSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let legalCase: LegalCase
    let fileURL: URL
    
    @State private var isSaving = false
    @State private var saveSuccess = false
    
    var body: some View {
        NavigationStack {
            List {
                Section("目标案件") { Text(legalCase.name).font(.headline) }
                Section("选择文件夹") {
                    Button { saveFile(to: nil) } label: { Label("根目录 /", systemImage: "folder.fill") }
                    ForEach(legalCase.rootFolders) { folder in
                        Button { saveFile(to: folder) } label: {
                            HStack {
                                Image(systemName: "folder.fill").foregroundStyle(.orange)
                                Text(folder.name)
                            }
                        }
                    }
                }
                Section {
                    Button("新建文件夹") {
                        let newFolder = AttachmentFolder(name: "新建文件夹 \(Date().formatted(date: .numeric, time: .omitted))", legalCase: legalCase)
                        modelContext.insert(newFolder)
                    }
                }
            }
            .navigationTitle("保存位置")
            .navigationBarTitleDisplayMode(.inline)
            .disabled(isSaving)
            .overlay { if isSaving { ProgressView("正在保存...") } }
            .alert("保存成功", isPresented: $saveSuccess) { Button("完成") { dismiss() } }
        }
    }
    
    func saveFile(to folder: AttachmentFolder?) {
        isSaving = true
        // ✅ 修复：因为是本地副本，直接读取即可，无需 SecurityScope
        do {
            let data = try Data(contentsOf: fileURL)
            let attachment = CaseAttachment(name: fileURL.lastPathComponent, type: .general, data: data)
            attachment.legalCase = legalCase
            attachment.folder = folder
            
            modelContext.insert(attachment)
            try modelContext.save()
            saveSuccess = true
        } catch {
            print("Save error: \(error)")
            isSaving = false
        }
    }
}

// MARK: - 3. 传票确认页 (修复版：增加保存成功提示)
struct SummonsConfirmSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let legalCase: LegalCase
    let fileURL: URL
    
    @State private var hearingDate = Date()
    @State private var location = ""
    @State private var isRecognizing = false
    
    // ✅ 新增：控制成功提示弹窗
    @State private var showSuccessAlert = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section("已关联案件") { Text(legalCase.name).bold() }
                Section("文件预览") {
                    HStack {
                        Image(systemName: "doc.text.fill").foregroundStyle(.purple)
                        Text(fileURL.lastPathComponent).lineLimit(1)
                    }
                }
                Section("识别结果 (请核对)") {
                    if isRecognizing {
                        HStack { ProgressView(); Text(" 正在智能识别...") }
                    } else {
                        DatePicker("开庭时间", selection: $hearingDate)
                        HStack {
                            Text("地点")
                            TextField("识别到的地点", text: $location).multilineTextAlignment(.trailing)
                        }
                    }
                }
                Button("确认并添加到日程") { saveSummons() }
                    .frame(maxWidth: .infinity).bold().foregroundStyle(.white)
                    .listRowBackground(Color.purple)
            }
            .navigationTitle("传票归档")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                recognizeContent()
            }
            // ✅ 新增：保存成功的弹窗
            .alert("已添加日程", isPresented: $showSuccessAlert) {
                Button("完成") { dismiss() }
            } message: {
                Text("传票已归档，并自动生成了开庭提醒。")
            }
        }
    }
    
    func recognizeContent() {
        isRecognizing = true
        Task {
            var fullText = ""
            
            if fileURL.pathExtension.lowercased() == "pdf" {
                if let pdf = PDFDocument(url: fileURL) {
                    let pageCount = pdf.pageCount
                    for i in 0..<pageCount {
                        fullText += pdf.page(at: i)?.string ?? ""
                    }
                }
            } else {
                fullText = await recognizeImageText(url: fileURL)
            }
            
            print("提取到的文字: \(fullText)")
            
            let datePattern = #"(\d{4}[年\-\.]\d{1,2}[月\-\.]\d{1,2}[日]?)"#
            if let range = fullText.range(of: datePattern, options: .regularExpression) {
                let dateStr = String(fullText[range])
                if let date = parseDate(dateStr) {
                    await MainActor.run { self.hearingDate = date }
                }
            }
            
            let lines = fullText.components(separatedBy: .newlines)
            for line in lines {
                if line.contains("法院") || line.contains("法庭") || line.contains("仲裁") {
                    let loc = line.trimmingCharacters(in: .whitespacesAndNewlines)
                    if loc.count < 30 {
                        await MainActor.run { self.location = loc }
                        break
                    }
                }
            }
            
            await MainActor.run { isRecognizing = false }
        }
    }
    
    func recognizeImageText(url: URL) async -> String {
        guard let image = UIImage(contentsOfFile: url.path),
              let cgImage = image.cgImage else { return "" }
        
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: "")
                    return
                }
                let text = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                continuation.resume(returning: text)
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            
            try? VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        }
    }
    
    func parseDate(_ dateStr: String) -> Date? {
        let formatter = DateFormatter()
        let formats = ["yyyy年MM月dd日", "yyyy-MM-dd", "yyyy.MM.dd"]
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: dateStr.replacingOccurrences(of: "日", with: "")) {
                return date
            }
        }
        return nil
    }
    
    func saveSummons() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        
        let attachment = CaseAttachment(name: "传票-" + fileURL.lastPathComponent, type: .summons, data: data)
        attachment.legalCase = legalCase
        modelContext.insert(attachment)
        
        let hearing = Hearing(
            date: hearingDate,
            location: location.isEmpty ? "法院（未识别）" : location,
            stage: .firstInstance,
            type: .hearing,
            summary: "收到传票：\(fileURL.lastPathComponent)"
        )
        hearing.legalCase = legalCase
        hearing.attachment = attachment
        modelContext.insert(hearing)
        
        try? modelContext.save()
        
        // ✅ 修改：不直接退出，而是显示弹窗
        showSuccessAlert = true
    }
}
