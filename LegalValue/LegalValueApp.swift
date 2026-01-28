import SwiftUI
import SwiftData

// 路由状态定义
enum AppActiveSheet: Identifiable {
    case dispatch(URL)                      // 1. 分发中心
    case invoiceImport([URL])               // 2. 发票导入
    case casePicker(URL, CasePickerSheet.PickerMode)// 3. 选择案件 (中间态)
    case folderPicker(URL, LegalCase)       // 4. 选择文件夹 (附件终态)
    case summonsConfirm(URL, LegalCase)     // 5. 传票确认 (传票终态)
    
    
    var id: String {
        switch self {
        case .dispatch(let url): return "dispatch-\(url)"
        case .invoiceImport: return "invoice"
        case .casePicker(let url, _): return "picker-\(url)"
        case .folderPicker(let url, let c): return "folder-\(url)-\(c.id)"
        case .summonsConfirm(let url, let c): return "summons-\(url)-\(c.id)"
        }
    }
}

@main
struct LegalValueApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LegalCase.self,
            FlowItem.self,
            FlowTag.self,
            CaseAttachment.self,
            Hearing.self,
            AttachmentFolder.self,
            InvoiceItem.self,
            ReimbursementBatch.self,
            EventTypeTag.self, // ✅ 新增：注册自定义日程类型标签模型
            BusinessCard.self // ✅ 只需要注册 BusinessCard 模型即可
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()
    
    @State private var activeSheet: AppActiveSheet?

    var body: some Scene {
        WindowGroup {
            AuthenticationView()
                .sheet(item: $activeSheet) { type in
                    switch type {
                        
                    // 1. 分发中心
                    case .dispatch(let url):
                        FileDispatchSheet(url: url) { action in
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                switch action {
                                case .invoice:
                                    activeSheet = .invoiceImport([url])
                                case .summons:
                                    activeSheet = .casePicker(url, .summons)
                                case .attachment:
                                    activeSheet = .casePicker(url, .attachment)
                                }
                            }
                        }
                        
                    // 2. 发票导入
                    case .invoiceImport(let urls):
                        InvoiceImportSheet(externalURLs: urls)
                        
                    // 3. 案件选择器
                    case .casePicker(let url, let mode):
                        CasePickerSheet(fileURL: url, mode: mode) { selectedCase in
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                if mode == .summons {
                                    activeSheet = .summonsConfirm(url, selectedCase)
                                } else {
                                    activeSheet = .folderPicker(url, selectedCase)
                                }
                            }
                        }
                        
                    // 4. 传票确认页 (终点)
                    case .summonsConfirm(let url, let legalCase):
                        SummonsConfirmSheet(legalCase: legalCase, fileURL: url)
                        
                    // 5. 附件归档页 (终点)
                    case .folderPicker(let url, let legalCase):
                        FolderPickerSheet(legalCase: legalCase, fileURL: url)
                    }
                }
                .onOpenURL { originalUrl in
                    print("Received external file: \(originalUrl)")
                    
                    // ✅ 核心修复：立刻拷贝到本地临时目录
                    // 解决“Security Scoped Resource”在跨页面传递时失效的问题
                    if let localUrl = copyToLocalTemp(originalUrl) {
                        activeSheet = .dispatch(localUrl)
                    } else {
                        // 如果拷贝失败，尝试直接用原始 URL (保底)
                        activeSheet = .dispatch(originalUrl)
                    }
                }
        }
        .modelContainer(sharedModelContainer)
    }
    
    // ✅ 安全拷贝方法
    func copyToLocalTemp(_ originalUrl: URL) -> URL? {
        // 1. 获取权限
        let accessing = originalUrl.startAccessingSecurityScopedResource()
        defer { if accessing { originalUrl.stopAccessingSecurityScopedResource() } }
        
        do {
            let fileManager = FileManager.default
            let tempDir = fileManager.temporaryDirectory
            // 给文件名加个时间戳，防止重名
            let newName = "\(Int(Date().timeIntervalSince1970))_" + originalUrl.lastPathComponent
            let destUrl = tempDir.appendingPathComponent(newName)
            
            // 2. 如果存在旧的，先删除
            if fileManager.fileExists(atPath: destUrl.path) {
                try fileManager.removeItem(at: destUrl)
            }
            
            // 3. 拷贝
            try fileManager.copyItem(at: originalUrl, to: destUrl)
            print("文件已安全拷贝至: \(destUrl)")
            return destUrl
        } catch {
            print("文件拷贝失败: \(error)")
            return nil
        }
    }
}
