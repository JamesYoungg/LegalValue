import SwiftUI
import SwiftData
import PDFKit
import Vision

// MARK: - 1. 通用案件选择器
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
                        Label("新建案件", systemImage: "plus.circle.fill")
                            .font(.headline)
                    }
                }
                Section("选择现有案件") {
                    if cases.isEmpty {
                        ContentUnavailableView("暂无案件", systemImage: "briefcase")
                    } else {
                        ForEach(cases) { legalCase in
                            Button {
                                onCaseSelected(legalCase)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(legalCase.name).font(.headline)
                                        Text(legalCase.caseType).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    // 传票用 scroll 图标，附件用 folder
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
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

// MARK: - 2. 文件夹选择与保存器 (附件归档专用)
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
                Section("目标案件") {
                    Text(legalCase.name).font(.headline)
                }
                
                Section("选择文件夹") {
                    Button {
                        saveFile(to: nil)
                    } label: {
                        Label("根目录 /", systemImage: "folder.fill")
                    }
                    
                    ForEach(legalCase.rootFolders) { folder in
                        Button {
                            saveFile(to: folder)
                        } label: {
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
            .overlay {
                if isSaving { ProgressView("正在保存...") }
            }
            .alert("保存成功", isPresented: $saveSuccess) {
                Button("完成") { dismiss() }
            }
        }
    }
    
    func saveFile(to folder: AttachmentFolder?) {
        isSaving = true
        
        do {
            let data = try Data(contentsOf: fileURL)
            
            let attachment = CaseAttachment(
                name: fileURL.lastPathComponent,
                type: .general,
                data: data
            )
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

// MARK: - 3. 传票确认页 (修复版：高精度识别 + 成功弹窗)
struct SummonsConfirmSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let legalCase: LegalCase
    let fileURL: URL
    
    @State private var hearingDate = Date()
    @State private var location = ""
    @State private var isRecognizing = false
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
            .alert("已添加日程", isPresented: $showSuccessAlert) {
                Button("完成") { dismiss() }
            } message: {
                Text("传票已归档，并自动生成了开庭提醒。")
            }
        }
    }
    
    // 调用高精度解析器
    func recognizeContent() {
        isRecognizing = true
        
        guard let data = try? Data(contentsOf: fileURL) else {
            isRecognizing = false
            return
        }
        
        Task {
            var result: ParsedSummonsData?
            
            if fileURL.pathExtension.lowercased() == "pdf" {
                result = SummonsParser.shared.parsePDF(data: data)
            } else {
                result = await SummonsParser.shared.parseImage(data: data)
            }
            
            await MainActor.run {
                if let res = result {
                    if let d = res.courtTime { self.hearingDate = d }
                    if let l = res.location { self.location = l }
                }
                self.isRecognizing = false
            }
        }
    }
    
    func saveSummons() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        
        // 1. 保存附件
        let attachment = CaseAttachment(name: "传票-" + fileURL.lastPathComponent, type: .summons, data: data)
        attachment.legalCase = legalCase
        modelContext.insert(attachment)
        
        // 2. 创建日程：默认为开庭，无结果
        let hearing = Hearing(
            name: "\(legalCase.name)开庭", // 自动生成名称
            date: hearingDate,
            location: location.isEmpty ? "法院（未识别）" : location,
            stage: .firstInstance,
            type: .hearing,
            summary: "收到传票：\(fileURL.lastPathComponent)",
            result: nil
        )
        hearing.legalCase = legalCase
        hearing.attachment = attachment
        modelContext.insert(hearing)
        
        try? modelContext.save()
        showSuccessAlert = true
    }
}
