import SwiftUI
import SwiftData

@main
struct LegalValueApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LegalCase.self,
            FlowItem.self,
            FlowTag.self, // [新增] 注册标签表
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("数据库初始化失败: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
        .modelContainer(sharedModelContainer)
    }
}
