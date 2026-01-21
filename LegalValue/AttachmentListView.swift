import SwiftUI
import SwiftData

struct AttachmentListView: View {
    @Bindable var legalCase: LegalCase
    @Environment(\.modelContext) private var modelContext
    @State private var showFileImporter = false
    @State private var importType: AttachmentType = .general
    @State private var showTypeSelection = false
    @State private var isParsing = false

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
                ForEach(legalCase.attachments.sorted(by: { $0.createDate > $1.createDate })) { file in
                    HStack {
                        Image(systemName: file.type.icon).foregroundStyle(file.type == .summons ? .orange : .blue).font(.title2)
                        VStack(alignment: .leading) {
                            Text(file.name).font(.headline).lineLimit(1)
                            Text(file.createDate.formatted()).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if file.type == .summons {
                            if legalCase.caseNumber.isEmpty && legalCase.courtDate == nil {
                                Text("解析未命中，请补全").font(.caption2).padding(4).background(Color.red.opacity(0.1)).foregroundStyle(.red).cornerRadius(4)
                            } else {
                                Text("已自动识别").font(.caption2).padding(4).background(Color.green.opacity(0.1)).foregroundStyle(.green).cornerRadius(4)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("附件管理")
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first { handleImport(url: url) }
        }
        .confirmationDialog("选择类型", isPresented: $showTypeSelection) {
            Button("📄 传票 (自动识别)") { importType = .summons; showFileImporter = true }
            Button("📎 一般附件") { importType = .general; showFileImporter = true }
        }
        .overlay { if isParsing { ProgressView("识别中...").padding().background(.white).cornerRadius(10) } }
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
                            try? modelContext.save()
                            legalCase.name = legalCase.name
                        }
                    }
                }
            } else {
                try? modelContext.save()
            }
        }
    }
}
