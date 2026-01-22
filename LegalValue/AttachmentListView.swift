import SwiftUI
import SwiftData
import QuickLook
import PhotosUI

struct AttachmentListView: View {
    @Bindable var legalCase: LegalCase
    @Environment(\.modelContext) private var modelContext
    
    @State private var showFileImporter = false
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var importType: AttachmentType = .general
    @State private var isParsing = false
    @State private var searchText = ""
    @State private var previewURL: URL?
    
    @State private var showReviewSheet = false
    @State private var parsedData = ParsedSummonsData()
    @State private var lastAddedAttachment: CaseAttachment?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                QuickActionButton(icon: "doc.plaintext.fill", title: "PDF 传票", color: .blue) {
                    importType = .summons; showFileImporter = true
                }
                QuickActionButton(icon: "photo.fill", title: "照片传票", color: .orange) {
                    importType = .summons; showPhotoPicker = true
                }
                QuickActionButton(icon: "paperclip", title: "一般附件", color: .secondary) {
                    importType = .general; showFileImporter = true
                }
            }
            .padding().background(Color(uiColor: .secondarySystemBackground))

            List {
                if filteredAttachments.isEmpty {
                    ContentUnavailableView(searchText.isEmpty ? "暂无附件" : "未找到匹配项", systemImage: "folder")
                } else {
                    ForEach(filteredAttachments) { file in
                        AttachmentRow(file: file, isLatest: isLatest(file))
                            .contentShape(Rectangle())
                            .onTapGesture { openFile(file) }
                    }.onDelete(perform: deleteAttachments)
                }
            }
        }
        .navigationTitle("附件管理")
        .searchable(text: $searchText, prompt: "搜索...")
        .quickLookPreview($previewURL)
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in
            if let item = newItem { handlePhotoSelection(item) }
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: importType == .summons ? [.pdf] : [.item], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first { handleFileImport(url: url) }
        }
        .sheet(isPresented: $showReviewSheet) {
            SummonsReviewSheet(data: $parsedData) { confirmData in
                applyParsedData(confirmData)
            } onCancel: {
                if let attachment = lastAddedAttachment {
                    modelContext.delete(attachment)
                    try? modelContext.save()
                    lastAddedAttachment = nil
                }
            }
        }
        .overlay { if isParsing { ProgressView("识别中...").padding().background(.ultraThinMaterial).cornerRadius(12) } }
    }

    var filteredAttachments: [CaseAttachment] {
        let sorted = legalCase.attachments.sorted(by: { $0.createDate > $1.createDate })
        return searchText.isEmpty ? sorted : sorted.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }
    
    private func isLatest(_ file: CaseAttachment) -> Bool {
        let summons = legalCase.attachments.filter { $0.type == .summons }.sorted(by: { $0.createDate > $1.createDate })
        return file.id == summons.first?.id
    }

    private func handlePhotoSelection(_ item: PhotosPickerItem) {
        isParsing = true
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                // 性能关键：预制作缩略图
                let thumb = SummonsParser.shared.makeThumbnail(from: data)
                let attachment = CaseAttachment(name: "传票照片_\(Int(Date().timeIntervalSince1970))", type: .summons, data: data, thumbnail: thumb)
                
                legalCase.attachments.append(attachment)
                lastAddedAttachment = attachment
                
                let result = await SummonsParser.shared.parseImage(data: data)
                await MainActor.run {
                    self.parsedData = result; self.isParsing = false; self.showReviewSheet = true; self.selectedPhotoItem = nil
                }
            }
        }
    }

    private func handleFileImport(url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        let data = (try? Data(contentsOf: url)) ?? Data()
        url.stopAccessingSecurityScopedResource()
        
        let thumb = SummonsParser.shared.makeThumbnail(from: data)
        let attachment = CaseAttachment(name: url.lastPathComponent, type: importType, data: data, thumbnail: thumb)
        legalCase.attachments.append(attachment)
        
        if importType == .summons {
            lastAddedAttachment = attachment
            isParsing = true
            let result = SummonsParser.shared.parsePDF(data: data)
            self.parsedData = result; self.isParsing = false; self.showReviewSheet = true
        } else { try? modelContext.save() }
    }

    private func applyParsedData(_ data: ParsedSummonsData) {
        withAnimation {
            if let cn = data.caseNumber { legalCase.caseNumber = cn }
            if let cd = data.courtTime { legalCase.courtDate = cd }
            if let loc = data.location { legalCase.courtLocation = loc }
            try? modelContext.save(); lastAddedAttachment = nil
        }
    }

    private func openFile(_ attachment: CaseAttachment) {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(attachment.name)
        try? attachment.data.write(to: tempURL)
        self.previewURL = tempURL
    }

    private func deleteAttachments(at offsets: IndexSet) {
        for index in offsets { modelContext.delete(filteredAttachments[index]) }
        try? modelContext.save()
        refreshLitigationInfo()
    }

    private func refreshLitigationInfo() {
        let remaining = legalCase.attachments.filter { $0.type == .summons }.sorted(by: { $0.createDate > $1.createDate })
        if let latest = remaining.first {
            let parsed = SummonsParser.shared.parsePDF(data: latest.data)
            legalCase.caseNumber = parsed.caseNumber ?? ""
            legalCase.courtDate = parsed.courtTime
            legalCase.courtLocation = parsed.location ?? ""
        } else {
            legalCase.caseNumber = ""; legalCase.courtDate = nil; legalCase.courtLocation = ""
        }
        try? modelContext.save(); legalCase.name = legalCase.name
    }
}

struct QuickActionButton: View {
    let icon: String; let title: String; let color: Color; let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.title3)
                Text(title).font(.caption).bold()
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
}

struct AttachmentRow: View {
    let file: CaseAttachment; let isLatest: Bool
    var body: some View {
        HStack {
            // 列表渲染优化：优先加载缩略图
            if let thumb = file.thumbnailData, let uiImg = UIImage(data: thumb) {
                Image(uiImage: uiImg)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Image(systemName: file.type.icon)
                    .foregroundStyle(file.type == .summons ? .orange : .blue)
                    .font(.title3)
                    .frame(width: 36, height: 36)
            }
            
            VStack(alignment: .leading) {
                Text(file.name).font(.subheadline).lineLimit(1)
                Text(file.createDate.formatted(date: .numeric, time: .shortened)).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Spacer()
            if file.type == .summons {
                Text(isLatest ? "生效中" : "历史件")
                    .font(.system(size: 9, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 2)
                    .background(isLatest ? .green.opacity(0.1) : .gray.opacity(0.1))
                    .foregroundStyle(isLatest ? .green : .secondary).cornerRadius(4)
            }
        }
    }
}

struct SummonsReviewSheet: View {
    @Binding var data: ParsedSummonsData
    @Environment(\.dismiss) var dismiss
    var onConfirm: (ParsedSummonsData) -> Void
    var onCancel: () -> Void
    @State private var useTime = false
    @State private var tempDate = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("案号")
                        TextField("未识别", text: Binding(get: { data.caseNumber ?? "" }, set: { data.caseNumber = $0 }))
                            .multilineTextAlignment(.trailing).foregroundStyle(data.caseNumber == nil ? .red : .primary)
                    }
                    Toggle("开庭时间", isOn: $useTime).foregroundStyle(data.courtTime == nil && !useTime ? .red : .primary)
                    if useTime {
                        DatePicker("确认时间", selection: $tempDate).environment(\.locale, Locale(identifier: "zh_CN"))
                    }
                    HStack {
                        Text("开庭地点")
                        TextField("未识别", text: Binding(get: { data.location ?? "" }, set: { data.location = $0 }))
                            .multilineTextAlignment(.trailing).foregroundStyle(data.location == nil ? .red : .primary)
                    }
                } header: { Text("核对识别信息") }
            }
            .navigationTitle("识别结果确认")
            .onAppear { if let d = data.courtTime { tempDate = d; useTime = true } }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("确认同步") { data.courtTime = useTime ? tempDate : nil; onConfirm(data); dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { onCancel(); dismiss() }
                }
            }
        }
    }
}
