import SwiftUI
import SwiftData
import QuickLook
import PhotosUI

// MARK: - 主入口
struct AttachmentListView: View {
    @Bindable var legalCase: LegalCase
    
    var body: some View {
        // 从根目录开始浏览
        FolderBrowserView(legalCase: legalCase, currentFolder: nil)
    }
}

// MARK: - 文件夹浏览器 (核心组件)
struct FolderBrowserView: View {
    @Bindable var legalCase: LegalCase
    var currentFolder: AttachmentFolder? // nil 表示根目录
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // UI 交互状态
    @State private var showNewFolderAlert = false
    @State private var newFolderName = ""
    @State private var searchText = ""
    @State private var previewURL: URL?
    @State private var previewItem: CaseAttachment?
    
    // 导入状态
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isImporting = false
    
    // 网格布局：自适应宽度
    let columns = [
        GridItem(.adaptive(minimum: 100, maximum: 120), spacing: 24, alignment: .top)
    ]
    
    // MARK: - 数据源
    
    // 计算完整路径字符串 (面包屑)
    var fullPathString: String {
        var names: [String] = []
        var node = currentFolder
        while let n = node {
            names.append(n.name)
            node = n.parentFolder
        }
        names.append(legalCase.name) // 根节点
        return names.reversed().joined(separator: " / ")
    }
    
    // 当前层级的子文件夹
    var subfolders: [AttachmentFolder] {
        let list = currentFolder?.subfolders ?? legalCase.rootFolders
        return list.sorted { $0.createDate > $1.createDate }
    }
    
    // 当前层级的文件
    var files: [CaseAttachment] {
        let list: [CaseAttachment]
        if let folder = currentFolder {
            list = folder.files
        } else {
            // 根目录：只显示属于此案件且没有归属文件夹的文件
            list = legalCase.attachments.filter { $0.folder == nil }
        }
        
        let allItems = list.sorted { $0.createDate > $1.createDate }
        if searchText.isEmpty { return allItems }
        return allItems.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }
    
    var navTitle: String { currentFolder?.name ?? "资料库" }
    
    // MARK: - 视图构建
    var body: some View {
        ZStack(alignment: .bottom) {
            Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
            
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    
                    // 1. 路径导航栏 (面包屑)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(fullPathString)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle) // 中间省略
                        
                        Text("\(files.count + subfolders.count) 个项目")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal)
                    .padding(.top, 10)
                    
                    // 2. 内容网格
                    if subfolders.isEmpty && files.isEmpty {
                        ContentUnavailableView(
                            "空文件夹",
                            systemImage: "folder.badge.questionmark",
                            description: Text("点击下方按钮添加内容")
                        )
                        .frame(height: 300)
                    } else {
                        LazyVGrid(columns: columns, spacing: 24) {
                            // 文件夹
                            ForEach(subfolders) { folder in
                                NavigationLink(destination: FolderBrowserView(legalCase: legalCase, currentFolder: folder)) {
                                    FileIconView(name: folder.name, icon: "folder.fill", color: .blue, isFolder: true)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) { deleteFolder(folder) } label: { Label("删除文件夹", systemImage: "trash") }
                                }
                            }
                            
                            // 文件
                            ForEach(files) { file in
                                FileIconView(
                                    name: file.name,
                                    icon: file.type == .summons ? "doc.text.fill" : "doc.fill",
                                    color: file.type == .summons ? .orange : .gray,
                                    thumbnailData: file.thumbnailData,
                                    isFolder: false
                                )
                                .onTapGesture {
                                    openFile(file)
                                }
                                .contextMenu {
                                    Button(role: .destructive) { deleteFile(file) } label: { Label("删除文件", systemImage: "trash") }
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 100) // 避让底部栏
                    }
                }
            }
            
            // 3. 底部悬浮操作栏
            HStack(spacing: 0) {
                ToolBarButton(icon: "folder.badge.plus", title: "新建文件夹") {
                    newFolderName = ""
                    showNewFolderAlert = true
                }
                
                Divider().frame(height: 24)
                
                ToolBarButton(icon: "photo.on.rectangle", title: "上传图片") {
                    showPhotoPicker = true
                }
                
                Divider().frame(height: 24)
                
                ToolBarButton(icon: "doc.badge.plus", title: "上传文件") {
                    showFileImporter = true
                }
            }
            .frame(height: 64)
            .background(.ultraThinMaterial)
            .cornerRadius(32)
            .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜索当前目录...")
        .quickLookPreview($previewURL)
        
        // 弹窗逻辑
        .alert("新建文件夹", isPresented: $showNewFolderAlert) {
            TextField("名称", text: $newFolderName)
            Button("取消", role: .cancel) {}
            Button("创建") { createFolder() }
        }
        // 图片选择器
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in if let item = newItem { handlePhotoSelection(item) } }
        // 文件选择器
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first { handleFileImport(url: url) }
        }
        .overlay {
            if isImporting {
                ZStack {
                    Color.black.opacity(0.3).ignoresSafeArea()
                    ProgressView("导入中...")
                        .padding()
                        .background(.white)
                        .cornerRadius(12)
                }
            }
        }
    }
    
    // MARK: - 逻辑处理
    
    func createFolder() {
        guard !newFolderName.isEmpty else { return }
        let newFolder = AttachmentFolder(name: newFolderName)
        
        if let current = currentFolder {
            newFolder.parentFolder = current
            current.subfolders.append(newFolder)
        } else {
            newFolder.legalCase = legalCase
            legalCase.rootFolders.append(newFolder)
        }
        try? modelContext.save()
    }
    
    func handlePhotoSelection(_ item: PhotosPickerItem) {
        isImporting = true
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                // 生成缩略图 (这里为了简化依赖，未调用 SummonsParser，直接用空缩略图或后续优化)
                // 实际项目中建议复用 SummonsParser.shared.makeThumbnail(from: data) 如果有
                let name = "IMG_\(Int(Date().timeIntervalSince1970)).jpg"
                
                await MainActor.run {
                    let att = CaseAttachment(name: name, type: .general, data: data)
                    saveAttachment(att)
                    selectedPhotoItem = nil
                    isImporting = false
                }
            } else { await MainActor.run { isImporting = false } }
        }
    }
    
    func handleFileImport(url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        isImporting = true
        let data = (try? Data(contentsOf: url)) ?? Data()
        let att = CaseAttachment(name: url.lastPathComponent, type: .general, data: data)
        saveAttachment(att)
        isImporting = false
    }
    
    func saveAttachment(_ attachment: CaseAttachment) {
        if let current = currentFolder {
            attachment.folder = current
            current.files.append(attachment)
        } else {
            attachment.legalCase = legalCase
            legalCase.attachments.append(attachment)
        }
        try? modelContext.save()
    }
    
    func deleteFolder(_ folder: AttachmentFolder) {
        modelContext.delete(folder)
        try? modelContext.save()
    }
    
    func deleteFile(_ file: CaseAttachment) {
        modelContext.delete(file)
        try? modelContext.save()
    }
    
    func openFile(_ attachment: CaseAttachment) {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(attachment.name)
        try? attachment.data.write(to: tempURL)
        self.previewURL = tempURL
    }
}

// MARK: - 精致图标组件
struct FileIconView: View {
    let name: String
    let icon: String
    let color: Color
    var thumbnailData: Data? = nil
    let isFolder: Bool
    
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Color.white
                
                if let data = thumbnailData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 60, height: 60)
                        .clipped()
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 32))
                        .foregroundStyle(color)
                }
                
                // 文件夹装饰线
                if isFolder {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color.opacity(0.2))
                        .frame(width: 20, height: 3)
                        .offset(y: -22)
                }
            }
            .frame(width: 72, height: 72)
            .background(Color.white)
            .cornerRadius(14)
            .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
            
            Text(name)
                .font(.caption2)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(height: 30, alignment: .top)
        }
    }
}

// MARK: - 底部工具栏按钮
struct ToolBarButton: View {
    let icon: String
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.system(size: 10))
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(Color.black.opacity(0.8))
        }
    }
}
