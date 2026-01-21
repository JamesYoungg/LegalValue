import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            // 模块一：工作台 (核心功能)
            ProjectListView()
                .tabItem {
                    Label("工作台", systemImage: "briefcase.fill")
                }
            
            // 模块二：我 (用户中心)
            ProfileView()
                .tabItem {
                    Label("我", systemImage: "person.crop.circle.fill")
                }
        }
        // 设置 Tab 选中时的颜色
        .tint(Color(red: 0.11, green: 0.11, blue: 0.12)) // CarbonBlack
    }
}
