import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            // 1. 工作台 (高效录入)
            ProjectListView()
                .tabItem {
                    Label("工作台", systemImage: "briefcase.fill")
                }
            
            // 2. [新增] 数据分析 (上帝视角)
            AnalysisView()
                .tabItem {
                    Label("分析", systemImage: "chart.bar.xaxis")
                }
            
            // 3. 我 (个人中心)
            ProfileView()
                .tabItem {
                    Label("我", systemImage: "person.crop.circle.fill")
                }
        }
        // 使用品牌色 Carbon Black
        .tint(Color(red: 0.11, green: 0.11, blue: 0.12))
    }
}
