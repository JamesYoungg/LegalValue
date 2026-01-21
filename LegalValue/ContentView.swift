import SwiftUI
import SwiftData

struct ContentView: View {
    // @Environment: 获取环境变量
    // 这里获取了数据库上下文 (context)，用来做增删改操作
    @Environment(\.modelContext) private var modelContext
    
    // @Query: 查询指令
    // 自动从数据库捞取所有 LegalCase，并按 createDate (创建时间) 倒序排列
    // 只要数据库有变化，这个数组会自动刷新，界面也会自动重绘 (响应式)
    @Query(sort: \LegalCase.createDate, order: .reverse) private var cases: [LegalCase]
    
    // @State: 状态变量
    // 控制新建弹窗是否显示
    @State private var showAddSheet = false

    var body: some View {
        NavigationStack {
            List {
                // ForEach: 循环遍历 cases 数组
                ForEach(cases) { legalCase in
                    // NavigationLink: 页面跳转链接
                    // 点击后跳转到 ReceiptView (热敏小票详情页)
                    NavigationLink {
                        ReceiptView(legalCase: legalCase)
                    } label: {
                        // 列表行的外观
                        VStack(alignment: .leading, spacing: 6) {
                            Text(legalCase.name)
                                .font(.headline) // 粗体标题
                            HStack {
                                // 案件类型标签
                                Text(legalCase.caseType)
                                    .font(.caption)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.gray.opacity(0.2))
                                    .cornerRadius(4)
                                
                                // 代理费显示
                                Text("代理费: ¥\(Int(legalCase.revenueCap))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary) // 灰色文字
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                // 启用左滑删除功能
                .onDelete(perform: deleteItems)
            }
            .navigationTitle("律值 LegalValue") // 顶部大标题
            .toolbar {
                // 导航栏右上角的按钮
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton() // 系统自带的编辑/完成按钮
                }
                ToolbarItem {
                    Button(action: { showAddSheet = true }) {
                        Label("新建", systemImage: "plus")
                    }
                }
            }
            // 弹窗逻辑: 当 showAddSheet 为 true 时，弹出 AddCaseSheet 页面
            .sheet(isPresented: $showAddSheet) {
                AddCaseSheet()
            }
        }
    }

    // 删除案件的函数
    private func deleteItems(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                // 从数据库中删除
                modelContext.delete(cases[index])
            }
        }
    }
}

// 预览视图 (方便在 Xcode 右侧直接看效果)
#Preview {
    ContentView()
        .modelContainer(for: LegalCase.self, inMemory: true)
}
