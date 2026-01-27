import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Tab 1: 工作台
            ProjectListView()
                .tabItem {
                    Label("工作台", systemImage: "briefcase.fill")
                }
                .tag(0)
            
            // Tab 2: ✨ 新增：票据助手
            InvoiceManagerView()
                .tabItem {
                    Label("票夹", systemImage: "wallet.pass.fill")
                }
                .tag(1)
            
            // 2. 日程
            ScheduleTab() // 确保名字对应
                .tabItem {
                    Label("日程", systemImage: "calendar")
                }
                .tag(2)
            
            // Tab 3: 数据分析
            AnalysisView()
                .tabItem {
                    Label("分析", systemImage: "chart.xyaxis.line")
                }
                .tag(3)
            
            // Tab 4: 我的
            ProfileView()
                .tabItem {
                    Label("我的", systemImage: "person.crop.circle")
                }
                .tag(4)
            
            
        }
        // 设置 Tab栏 的强调色 (可选，根据你的 App 主题色调整)
        .tint(.blue)
    }
}

#Preview {
    MainTabView()
        .modelContainer(for: [LegalCase.self, FlowItem.self, FlowTag.self, InvoiceItem.self, ReimbursementBatch.self], inMemory: true)
}
