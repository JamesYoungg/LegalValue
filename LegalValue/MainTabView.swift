import SwiftUI

// 1. 定义标签项的数据结构
struct TabItem: Identifiable {
    let id: Int
    let label: String
    let icon: String
}

struct MainTabView: View {
    // 默认选中 "我的" (Tag 2)
    @State private var selectedTab = 2
    @Namespace private var animation // 用于平滑切换的命名空间
    
    // 所有的 6 个功能模块
    let tabs = [
        TabItem(id: 0, label: "工作台", icon: "briefcase.fill"),
        TabItem(id: 1, label: "票夹", icon: "wallet.pass.fill"),
        TabItem(id: 5, label: "名片", icon: "person.text.rectangle.fill"),
        TabItem(id: 2, label: "我的", icon: "person.crop.circle.fill"),
        TabItem(id: 4, label: "日程", icon: "calendar"),
        TabItem(id: 3, label: "分析", icon: "chart.xyaxis.line")
    ]
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // 1. 页面内容区
            Group {
                switch selectedTab {
                case 0: ProjectListView()
                case 1: InvoiceManagerView()
                case 5: BusinessCardMainView()
                case 2: ProfileView()
                case 4: ScheduleTab()
                case 3: AnalysisView()
                default: ProjectListView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // ✅ 关键修改：让内容区域忽略底部安全区，延伸到 TabBar 下方，形成通透感
            .ignoresSafeArea(edges: .bottom)
            
            // 2. 自定义贴底滑动栏
            customTabBar
                // ✅ 移除之前的外边距 padding，使其完全贴合底部
        }
        .ignoresSafeArea(.keyboard) // 防止键盘弹出时顶起底栏
    }
    
    // --- 核心组件：贴底半透明滑动栏 ---
    private var customTabBar: some View {
        VStack(spacing: 0) {
            // 顶部细分割线，增加精致感
            Divider()
            
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(tabs) { tab in
                            tabButton(tab: tab)
                                .id(tab.id)
                        }
                    }
                    // 左右留一点边距，避免第一个图标紧贴屏幕边缘
                    .padding(.horizontal, 4)
                }
                // 控制栏的高度和图标的上下边距
                .padding(.top, 10)
                // ✅ 关键：适配全面屏底部的 Home条安全区。如果有安全区，底部padding小一点；没有则大一点。
                .padding(.bottom, (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.windows.first?.safeAreaInsets.bottom ?? 0 > 0 ? 0 : 10)
                
                .onChange(of: selectedTab) { _, newValue in
                    withAnimation(.spring()) {
                        proxy.scrollTo(newValue, anchor: .center)
                    }
                }
            }
        }
        // ✅ 关键修改：使用全宽的毛玻璃材质背景
        .background(.ultraThinMaterial)
        // 增加一点整栏的阴影，提升层次感
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: -2)
    }
    
    // --- 子组件：单个标签按钮 ---
    @ViewBuilder
    private func tabButton(tab: TabItem) -> some View {
        let isSelected = selectedTab == tab.id
        
        Button {
            let impact = UIImpactFeedbackGenerator(style: .light)
            impact.impactOccurred()
            
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selectedTab = tab.id
            }
        } label: {
            VStack(spacing: 4) {
                // 图标
                Image(systemName: tab.icon)
                    .font(.system(size: 22)) // 稍微调大一点图标
                    .symbolVariant(isSelected ? .fill : .none) // 选中变实心
                
                // 文字
                Text(tab.label)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
            }
            .foregroundColor(isSelected ? .blue : .gray.opacity(0.9))
            // 稍微加宽每个按钮的触控区，使其更易点击
            .frame(width: 75)
            .padding(.vertical, 4)
            .background(
                // 选中时的淡蓝色背景块动效
                ZStack {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.blue.opacity(0.08))
                            .matchedGeometryEffect(id: "tabHighlight", in: animation)
                            .frame(height: 50)
                    }
                }
            )
        }
    }
}

#Preview {
    MainTabView()
}
