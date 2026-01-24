import SwiftUI

enum FileAction {
    case invoice     // 票据
    case summons     // 传票
    case attachment  // 附件
}

struct FileDispatchSheet: View {
    let url: URL
    var onSelect: (FileAction) -> Void
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
            
            VStack(spacing: 0) {
                // 1. 头部文件预览区 (美化版)
                VStack(spacing: 20) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [.blue.opacity(0.1), .purple.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 100, height: 100)
                        
                        Image(systemName: iconName)
                            .font(.system(size: 48))
                            .foregroundStyle(LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .shadow(color: .blue.opacity(0.3), radius: 10, x: 0, y: 5)
                    }
                    .padding(.top, 40)
                    
                    VStack(spacing: 8) {
                        Text("收到新文件")
                            .font(.subheadline).bold()
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                        
                        Text(url.lastPathComponent)
                            .font(.title3).bold()
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                            .lineLimit(3)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 40)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .shadow(color: .black.opacity(0.05), radius: 15, x: 0, y: 10)
                
                // 2. 功能选择区
                ScrollView {
                    VStack(spacing: 16) {
                        Text("请选择处理方式")
                            .font(.caption).bold().foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 24)
                            .padding(.leading, 4)
                        
                        // 选项 A: 票据
                        DispatchButton(
                            title: "存入票据助手",
                            subtitle: "识别发票金额、查重并归档",
                            icon: "dollarsign.square.fill",
                            color: .blue
                        ) { onSelect(.invoice) }
                        
                        // 选项 B: 传票
                        DispatchButton(
                            title: "识别法院传票",
                            subtitle: "关联案件并自动添加日程",
                            icon: "gavel.fill",
                            color: .purple
                        ) { onSelect(.summons) }
                        
                        // 选项 C: 附件
                        DispatchButton(
                            title: "存入案件附件",
                            subtitle: "归档至指定案件文件夹",
                            icon: "folder.fill",
                            color: .orange
                        ) { onSelect(.attachment) }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 40)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(.gray.opacity(0.5))
                    .padding()
            }
        }
    }
    
    var iconName: String {
        let ext = url.pathExtension.lowercased()
        if ["jpg", "jpeg", "png", "heic"].contains(ext) { return "photo" }
        if ext == "pdf" { return "doc.text.fill" }
        if ["zip", "rar"].contains(ext) { return "archivebox.fill" }
        return "doc.fill"
    }
}

struct DispatchButton: View {
    let title: String, subtitle: String, icon: String, color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(color.opacity(0.1))
                    Image(systemName: icon).font(.title2).foregroundStyle(color)
                }
                .frame(width: 56, height: 56)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline).foregroundStyle(.primary)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            .padding(12)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .cornerRadius(16)
        }
        .buttonStyle(.plain) // 移除默认点击高亮，使用自定义或保持简洁
    }
}
