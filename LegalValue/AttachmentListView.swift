import SwiftUI
import SwiftData
import QuickLook

struct AttachmentListView: View {
    @Bindable var legalCase: LegalCase
    @Environment(\.modelContext) private var modelContext
    
    @State private var showFileImporter = false
    @State private var importType: AttachmentType = .general
    @State private var showTypeSelection = false
    @State private var isParsing = false
    
    // 预览相关
    @State private var previewURL: URL?

    var body: some View {
        List {
            Section {
                Button {
                    if ["民事", "刑事", "行政", "仲裁"].contains(legalCase.caseType) { showTypeSelection = true }
                    else { importType = .general; showFileImporter = true }
                } label: {
                    Label("添加附件 / 传票", systemImage: "doc.badge.plus").frame(maxWidth: .infinity)
                }
            }
            
            if legalCase.attachments.isEmpty {
                ContentUnavailableView("暂无附件", systemImage: "folder")
            } else {
                // 按时间降序排列，最新在最前
                ForEach(legalCase.attachments.sorted(by: { $0.createDate > $1.createDate })) { file in
                    HStack {
                        Image(systemName: file.type.icon).foregroundStyle(file.type == .summons ? .orange : .blue).font(.title2)
                        VStack(alignment: .leading) {
                            Text(file.name).font(.headline).lineLimit(1)
                            Text(file.createDate.formatted()).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if file.type == .summons {
                            statusBadge(for: file)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { openFile(file) }
                }
                .onDelete(perform: deleteAttachments)
            }
        }
        .navigationTitle("附件管理")
        .quickLookPreview($previewURL)
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first { handleImport(url: url) }
        }
        .confirmationDialog("选择类型", isPresented: $showTypeSelection) {
            Button("📄 传票 (自动识别)") { importType = .summons; showFileImporter = true }
            Button("📎 一般附件") { importType = .general; showFileImporter = true }
        }
    }

    private func statusBadge(for file: CaseAttachment) -> some View {
        Group {
            // 这里判断是否是当前生效的传票
            let latestSummons = legalCase.attachments.filter { $0.type == .summons }.sorted(by: { $0.createDate > $1.createDate }).first
            if file.id == latestSummons?.id {
                Text("当前生效").font(.caption2).padding(4).background(Color.green.opacity(0.1)).foregroundStyle(.green).cornerRadius(4)
            } else {
                Text("历史件").font(.caption2).padding(4).background(Color.gray.opacity(0.1)).foregroundStyle(.secondary).cornerRadius(4)
            }
        }
    }

    private func openFile(_ attachment: CaseAttachment) {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(attachment.name)
        do {
            try attachment.data.write(to: tempURL)
            self.previewURL = tempURL
        } catch { print("预览失败: \(error)") }
    }

    private func deleteAttachments(at offsets: IndexSet) {
        let sorted = legalCase.attachments.sorted(by: { $0.createDate > $1.createDate })
        for index in offsets {
            modelContext.delete(sorted[index])
        }
        try? modelContext.save()
        // 关键：删除后重新同步一次诉讼信息
        refreshLitigationInfo()
    }

    private func handleImport(url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        if let data = try? Data(contentsOf: url) {
            let attachment = CaseAttachment(name: url.lastPathComponent, type: importType, data: data)
            legalCase.attachments.append(attachment)
            
            if importType == .summons {
                isParsing = true
                Task {
                    let parsed = SummonsParser.shared.parse(pdfData: data)
                    await MainActor.run {
                        withAnimation {
                            // 直接更新字段（符合最新上传原则）
                            if let cn = parsed.caseNumber { legalCase.caseNumber = cn }
                            if let cd = parsed.courtTime { legalCase.courtDate = cd }
                            if let loc = parsed.location { legalCase.courtLocation = loc }
                            isParsing = false
                            try? modelContext.save()
                            legalCase.name = legalCase.name
                        }
                    }
                }
            } else { try? modelContext.save() }
        }
    }

    // MARK: - 诉讼信息重同步逻辑 (支持删除自动取消展示)
    private func refreshLitigationInfo() {
        let remainingSummons = legalCase.attachments.filter { $0.type == .summons }.sorted(by: { $0.createDate > $1.createDate })
        
        if let latest = remainingSummons.first {
            // 如果还剩传票，由最新的那份再次触发解析同步（此逻辑可优化为缓存解析结果，暂采用实时解析）
            let parsed = SummonsParser.shared.parse(pdfData: latest.data)
            legalCase.caseNumber = parsed.caseNumber ?? ""
            legalCase.courtDate = parsed.courtTime
            legalCase.courtLocation = parsed.location ?? ""
        } else {
            // 如果删光了传票，清空字段，卡片展示取消
            legalCase.caseNumber = ""
            legalCase.courtDate = nil
            legalCase.courtLocation = ""
        }
        try? modelContext.save()
        legalCase.name = legalCase.name // 强制 UI 刷新
    }
}
