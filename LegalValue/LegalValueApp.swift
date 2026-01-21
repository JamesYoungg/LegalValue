import SwiftUI
import SwiftData

@main
struct LegalValueApp: App {
    // 定义共享的数据库容器
    var sharedModelContainer: ModelContainer = {
        // 1. 定义数据表结构 (Schema)
        // 注意：如果你后续新增了 Model，一定要加到这个数组里
        let schema = Schema([
            LegalCase.self,
            FlowItem.self,
            FlowTag.self, // [保持] 你代码里保留的标签表
        ])
        
        // 2. 配置存储属性 (持久化存储，非内存模式)
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            // 如果这里报错，通常是因为数据结构变动导致旧数据不兼容
            // 测试阶段可以删除 App 重装，或者查阅 SwiftData Migration 文档
            fatalError("数据库初始化失败: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            // [修改] 核心入口改为 AuthenticationView
            // 逻辑：启动 -> 检查是否登录 -> (未登录)显示登录页 / (已登录)跳转 MainTabView
            AuthenticationView()
        }
        // [注入] 将数据库容器注入到环境，供所有子视图使用
        .modelContainer(sharedModelContainer)
    }
}
