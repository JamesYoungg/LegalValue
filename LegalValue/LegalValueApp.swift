import SwiftUI
import SwiftData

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
            ReimbursementBatch.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()
    
    // ✅ 新增：处理外部文件导入的状态
    @State private var pendingImportURLs: [URL] = []
    @State private var showImportSheet = false

    var body: some Scene {
        WindowGroup {
            AuthenticationView()
                // ✅ 顶层挂载导入弹窗
                .sheet(isPresented: $showImportSheet, onDismiss: {
                    pendingImportURLs = [] // 弹窗关闭后清空
                }) {
                    InvoiceImportSheet(externalURLs: pendingImportURLs)
                }
                // ✅ 监听外部文件打开事件
                .onOpenURL { url in
                    print("Received file: \(url)")
                    // 必须确保 URL 是安全的，并将其加入队列
                    pendingImportURLs = [url]
                    showImportSheet = true
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
