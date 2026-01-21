import SwiftUI
import SwiftData

// @main: 程序的入口点
@main
struct LegalValueApp: App {
    // ModelContainer: 数据库容器
    // 这里负责初始化数据库，告诉 App 我们要存储 LegalCase 和 FlowItem 这两种数据
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            LegalCase.self,
            FlowItem.self,
        ])
        // isStoredInMemoryOnly: false 表示数据持久化存储在硬盘里，不是只存在内存里
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("数据库初始化失败: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            // 加载主界面
            ContentView()
        }
        // 注入数据库环境，让所有界面都能访问到数据
        .modelContainer(sharedModelContainer)
    }
}
