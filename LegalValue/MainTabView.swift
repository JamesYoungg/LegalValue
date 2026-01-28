import SwiftUI

struct MainTabView: View {
    // 默认选中 "我的" (Tag 2)
    @State private var selectedTab = 2
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Tab 1: 工作台
            NavigationStack {
                ProjectListView()
            }
            .tabItem {
                Label("工作台", systemImage: "briefcase.fill")
            }
            .tag(0)
            
            // Tab 2: 票夹
            NavigationStack {
                InvoiceManagerView()
            }
            .tabItem {
                Label("票夹", systemImage: "wallet.pass.fill")
            }
            .tag(1)
            
            // Tab 3: 名片
            NavigationStack {
                BusinessCardMainView()
            }
            .tabItem {
                Label("名片", systemImage: "person.text.rectangle.fill")
            }
            .tag(5)
            
            // Tab 4: 我的
            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("我的", systemImage: "person.crop.circle.fill")
            }
            .tag(2)
            
            // Tab 5: 日程
            NavigationStack {
                ScheduleTab()
            }
            .tabItem {
                Label("日程", systemImage: "calendar")
            }
            .tag(4)
            
            // Tab 6: 分析 (注：原生 TabView 超过 5 个标签时，iOS 会自动将其收纳进 "更多")
            NavigationStack {
                AnalysisView()
            }
            .tabItem {
                Label("分析", systemImage: "chart.xyaxis.line")
            }
            .tag(3)
        }
        // ✅ 设置 Tab 选中时的全局颜色
        .tint(.blue)
    }
}

#Preview {
    MainTabView()
}
