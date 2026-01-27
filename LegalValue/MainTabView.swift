import SwiftUI

struct MainTabView: View {
    // 修改点1：默认选中 tag 为 2 的页面（即 ProfileView "我的"）
    @State private var selectedTab = 2
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Tab 1: 工作台 (左1)
            ProjectListView()
                .tabItem {
                    Label("工作台", systemImage: "briefcase.fill")
                }
                .tag(0)
            
            // Tab 2: 票夹 (左2)
            InvoiceManagerView()
                .tabItem {
                    Label("票夹", systemImage: "wallet.pass.fill")
                }
                .tag(1)
            
            // Tab 3: 我的 (中间 - 修改点2：移动到这里)
            ProfileView()
                .tabItem {
                    Label("我的", systemImage: "person.crop.circle")
                }
                .tag(2)
            
            // Tab 4: 日程 (右2)
            ScheduleTab()
                .tabItem {
                    Label("日程", systemImage: "calendar")
                }
                .tag(4)
            
            // Tab 5: 分析 (右1)
            AnalysisView()
                .tabItem {
                    Label("分析", systemImage: "chart.xyaxis.line")
                }
                .tag(3)
        }
        // 设置 Tab栏 的强调色
        .tint(.blue)
    }
}

#Preview {
    MainTabView()
        .modelContainer(for: [LegalCase.self, FlowItem.self, FlowTag.self, InvoiceItem.self, ReimbursementBatch.self], inMemory: true)
}
