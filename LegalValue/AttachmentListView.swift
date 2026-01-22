import SwiftUI
import SwiftData
import QuickLook
import PhotosUI

// MARK: - 主入口视图 (NavigationContainer)
struct AttachmentListView: View {
    @Bindable var legalCase: LegalCase
    
    var body: some View {
        // 直接进入根目录
        FileBrowserView(legalCase: legalCase, currentFolder: nil, title: "一般附件")
    }
}

// MARK: - 文件浏览器组件 (支持无限层级)
struct FileBrowserView: View {
    @Bindable var legalCase: LegalCase
    var currentFolder: AttachmentFolder? // nil 代表根目录
    var title: String
    
    @Environment(\.modelContext) private var modelContext
    
    // UI 状态
    @State private var searchText = ""
    @State private var previewURL: URL?
    @State private var showNewFolderAlert = false
    @State private var newFolderName = ""
    
    // 上传状态
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isImporting = false
    
    // 数据源
    var folders: [AttachmentFolder] {
        let raw = currentFolder?.subfolders ?? legalCase.rootFolders
        return raw.sorted { $0.createDate > $1.createDate }
    }
    
    var files: [CaseAttachment] {
        // 根目录：显示所有没有文件夹且类型为 general 的文件
        // 子目录：显示该文件夹下的所有文件
        let rawFiles: [CaseAttachment]
        if let folder = currentFolder {
            rawFiles = folder.files
        } else {
            rawFiles = legalCase.attachments.filter { $0.folder == nil && $0.type == .general }
        }
        
        let sorted = rawFiles.sorted { $0.createDate > $1.createDate }
        if searchText.isEmpty { return sorted }
        return sorted.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            List {
                // 1. 文件夹区域
                if !folders.isEmpty {
                    Section("文件夹") {
                        ForEach(folders) { folder in
                            NavigationLink(destination: FileBrowserView(legalCase: legalCase, currentFolder: folder, title: folder.name)) {
                                Label(folder.name, systemImage: "folder.fill")
                                    .foregroundStyle(.blue)
                            }
                        }
                        .onDelete(perform: deleteFolders)
                    }
                }
                
                // 2. 文件区域
                Section("文件") {
                    if files.isEmpty && folders.isEmpty {
                        ContentUnavailableView("空文件夹", systemImage: "folder.badge.questionmark")
                    } else {
                        ForEach(files) { file in
                            AttachmentRow(file: file)
                                .contentShape(Rectangle())
                                .onTapGesture { openFile(file) }
                        }
                        .onDelete(perform: deleteFiles)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $searchText, prompt: "搜索当前目录...")
            
            // 3. 底部操作栏 (常驻)
            HStack(spacing: 16) {
                Button {
                    showPhotoPicker = true
                } label: {
                    HStack {
                        Image(systemName: "photo.on.rectangle")
                        Text("上传图片")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.blue)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                Button {
                    showFileImporter = true
                } label: {
                    HStack {
                        Image(systemName: "doc.badge.plus")
                        Text("上传文件")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.orange)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding()
            .background(.ultraThinMaterial)
        }
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    newFolderName = ""
                    showNewFolderAlert = true
                } label: {
                    Image(systemName: "folder.badge.plus")
                }
            }
        }
        .alert("新建文件夹", isPresented: $showNewFolderAlert) {
            TextField("名称", text: $newFolderName)
            Button("取消", role: .cancel) {}
            Button("创建") { createFolder() }
        }
        .quickLookPreview($previewURL)
        // 图片选择器
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in
            if let item = newItem { handlePhotoSelection(item) }
        }
        // 文件选择器
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first { handleFileImport(url: url) }
        }
        .overlay {
            if isImporting {
                ProgressView("导入中...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(10)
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
                await MainActor.run {
                    let name = "IMG_\(Int(Date().timeIntervalSince1970)).jpg"
                    let att = CaseAttachment(name: name, type: .general, data: data)
                    saveAttachment(att)
                    selectedPhotoItem = nil
                    isImporting = false
                }
            }
        }
    }
    
    func handleFileImport(url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        let data = (try? Data(contentsOf: url)) ?? Data()
        let att = CaseAttachment(name: url.lastPathComponent, type: .general, data: data)
        saveAttachment(att)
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
    
    func deleteFolders(at offsets: IndexSet) {
        for index in offsets { modelContext.delete(folders[index]) }
        try? modelContext.save()
    }
    
    func deleteFiles(at offsets: IndexSet) {
        for index in offsets { modelContext.delete(files[index]) }
        try? modelContext.save()
    }
    
    func openFile(_ attachment: CaseAttachment) {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(attachment.name)
        try? attachment.data.write(to: tempURL)
        self.previewURL = tempURL
    }
}

struct AttachmentRow: View {
    let file: CaseAttachment
    var body: some View {
        HStack {
            Image(systemName: "doc.fill")
                .foregroundStyle(.gray)
                .font(.title3)
                .frame(width: 36, height: 36)
            
            VStack(alignment: .leading) {
                Text(file.name).font(.subheadline).lineLimit(1)
                Text(file.createDate.formatted(date: .numeric, time: .shortened)).font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }
    }
}
