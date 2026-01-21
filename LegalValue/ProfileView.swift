import SwiftUI

struct ProfileView: View {
    // [新增] 模拟 VIP 状态，存储在用户偏好里
    @AppStorage("isVIPUser") private var isVIPUser = false
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 16) {
                        Image(systemName: isVIPUser ? "crown.fill" : "person.crop.circle.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(isVIPUser ? Color.yellow : Color.gray)
                        VStack(alignment: .leading) {
                            HStack {
                                Text("用户")
                                    .font(.title2)
                                    .bold()
                                if isVIPUser {
                                    Text("PRO")
                                        .font(.caption)
                                        .bold()
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.black)
                                        .foregroundStyle(.yellow)
                                        .cornerRadius(4)
                                }
                            }
                            Text("职业: 律师 / 顾问")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 10)
                }
                
                // [新增] 开发者调试区
                Section("开发者选项") {
                    Toggle(isOn: $isVIPUser) {
                        Label("模拟 VIP 身份", systemImage: "wand.and.stars")
                    }
                }
                
                Section("设置") {
                    Label("数据导出 (开发中)", systemImage: "square.and.arrow.up")
                    Label("关于律值", systemImage: "info.circle")
                }
            }
            .navigationTitle("我")
        }
    }
}
