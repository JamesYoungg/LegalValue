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
    @State private var searchText = ""
    @State private var previewURL: URL?

    var body: some View {
        List {
            Section {
                Button {
                    if ["民事", "刑事", "行政", "仲裁"].contains(legalCase.caseType) { showTypeSelection = true }
                    else { importType = .general; showFileImporter = true }
                } label: { Label("添加附件 / 传票", systemImage: "doc.badge.plus").frame(maxWidth: .infinity) }
            }
            
            if filteredAttachments.isEmpty {
                ContentUnavailableView(searchText.isEmpty ? "暂无附件" : "未找到匹配附件", systemImage: searchText.isEmpty ? "folder" : "magnifyingglass")
            } else {
                ForEach(filteredAttachments) { file in
                    HStack {
                        Image(systemName: file.type.icon).foregroundStyle(file.type == .summons ? .orange : .blue).font(.title2)
                        VStack(alignment: .leading) {
                            Text(file.name).font(.headline).lineLimit(1)
                            Text(file.createDate.formatted()).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if file.type == .summons { statusBadge(for: file) }
                    }
                    .contentShape(Rectangle()).onTapGesture { openFile(file) }
                }
                .onDelete(perform: deleteAttachments)
            }
        }
        .navigationTitle("附件管理")
        // [关键修改] 常驻显示 + 翻译
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索文件名...")
        .quickLookPreview($previewURL)
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first { handleImport(url: url) }
        }
        .confirmationDialog("选择类型", isPresented: $showTypeSelection) {
            Button("📄 传票 (自动识别)") { importType = .summons; showFileImporter = true }
            Button("📎 一般附件") { importType = .general; showFileImporter = true }
        }
        .environment(\.locale, Locale(identifier: "zh-Hans"))
    }

    var filteredAttachments: [CaseAttachment] {
        let sorted = legalCase.attachments.sorted(by: { $0.createDate > $1.createDate })
        if searchText.isEmpty { return sorted }
        return sorted.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    private func statusBadge(for file: CaseAttachment) -> some View {
        Group {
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
        let sorted = filteredAttachments
        for index in offsets { modelContext.delete(sorted[index]) }
        try? modelContext.save()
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
                            if let cn = parsed.caseNumber { legalCase.caseNumber = cn }
                            if let cd = parsed.courtTime { legalCase.courtDate = cd }
                            if let loc = parsed.location { legalCase.courtLocation = loc }
                            isParsing = false
                            try? modelContext.save(); legalCase.name = legalCase.name
                        }
                    }
                }
            } else { try? modelContext.save() }
        }
    }

    private func refreshLitigationInfo() {
        let remainingSummons = legalCase.attachments.filter { $0.type == .summons }.sorted(by: { $0.createDate > $1.createDate })
        if let latest = remainingSummons.first {
            let parsed = SummonsParser.shared.parse(pdfData: latest.data)
            legalCase.caseNumber = parsed.caseNumber ?? ""; legalCase.courtDate = parsed.courtTime; legalCase.courtLocation = parsed.location ?? ""
        } else {
            legalCase.caseNumber = ""; legalCase.courtDate = nil; legalCase.courtLocation = ""
        }
        try? modelContext.save(); legalCase.name = legalCase.name
    }
}
