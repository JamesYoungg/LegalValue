import SwiftUI
import SwiftData
import PhotosUI

struct BusinessCardMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var cards: [BusinessCard]
    
    // 媒体选择状态
    @State private var activePicker: PhotoType?
    enum PhotoType { case avatar, qr, background, firmLogo, lawyerPhoto, firmPhoto }
    @State private var showImagePicker = false
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    if let card = cards.first {
                        let config = AvailableTemplates.first { $0.id == card.templateId } ?? AvailableTemplates[0]
                        
                        // --- 1. 顶部模版切换 (按钮化重构，解决默认状态下无法切换的 Bug) ---
                        HStack(spacing: 30) {
                            ForEach(AvailableTemplates) { t in
                                Button {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                                        card.templateId = t.id
                                    }
                                    // 强制数据库即刻落地
                                    try? modelContext.save()
                                } label: {
                                    VStack(spacing: 8) {
                                        Text(t.name)
                                            .font(.system(size: 15, weight: card.templateId == t.id ? .bold : .medium))
                                            .foregroundColor(card.templateId == t.id ? t.themeColor : .secondary)
                                        
                                        Capsule()
                                            .fill(card.templateId == t.id ? t.themeColor : Color.clear)
                                            .frame(width: 24, height: 3)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.top, 15)
                        .zIndex(100) // 确保切换条在最上层
                        
                        // --- 2. 名片预览区 (长按保存/重置) ---
                        CardEngineView(card: card, config: config, isExporting: false)
                            .padding(.top, 5)
                            .contextMenu {
                                Button { saveAsImage(card: card, config: config) } label: {
                                    Label("保存高清名片到相册", systemImage: "square.and.arrow.down")
                                }
                                
                                Divider()
                                
                                Button(role: .destructive) {
                                    withAnimation {
                                        card.resetAllMedia()
                                        try? modelContext.save()
                                    }
                                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                                } label: {
                                    Label("恢复默认样式 (清空图片)", systemImage: "arrow.counterclockwise")
                                }
                            }
                        
                        // --- 3. 动态功能上传区 (固定 75x75) ---
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                if config.id == "elite_pro" {
                                    ActionTabBtn(title: "换头像", icon: "person.circle") { activePicker = .avatar; showImagePicker = true }
                                    ActionTabBtn(title: "背景图", icon: "photo") { activePicker = .background; showImagePicker = true }
                                    ActionTabBtn(title: "二维码", icon: "qrcode") { activePicker = .qr; showImagePicker = true }
                                }
                                
                                if config.id == "pure_minimal" {
                                    ActionTabBtn(title: "上传Logo", icon: "seal") { activePicker = .firmLogo; showImagePicker = true }
                                    ActionTabBtn(title: "二维码", icon: "qrcode") { activePicker = .qr; showImagePicker = true }
                                }
                                
                                if config.id == "long_vertical_pro" {
                                    ActionTabBtn(title: "换头像", icon: "person.circle") { activePicker = .avatar; showImagePicker = true }
                                    ActionTabBtn(title: "形象照", icon: "figure.stand") { activePicker = .lawyerPhoto; showImagePicker = true }
                                    ActionTabBtn(title: "律所照", icon: "building.2") { activePicker = .firmPhoto; showImagePicker = true }
                                    ActionTabBtn(title: "上传Logo", icon: "seal") { activePicker = .firmLogo; showImagePicker = true }
                                    ActionTabBtn(title: "二维码", icon: "qrcode") { activePicker = .qr; showImagePicker = true }
                                }
                            }
                            .padding(.horizontal)
                            .padding(.vertical, 5)
                        }

                        // --- 4. 资料编辑区 (顺序与长图完全对齐) ---
                        VStack(alignment: .leading, spacing: 12) {
                            Text("内容编辑").font(.system(size: 14, weight: .bold)).foregroundColor(.secondary).padding(.leading, 6)
                            VStack(spacing: 0) {
                                ForEach(config.fields, id: \.self) { field in
                                    EditorRow(label: field.rawValue, text: bindingFor(field, in: card))
                                        .focused($isFieldFocused)
                                    if field != config.fields.last {
                                        Divider().padding(.leading)
                                    }
                                }
                            }
                            .background(Color.white).cornerRadius(16)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.bottom, 100)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar {
                if isFieldFocused {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("完成") { isFieldFocused = false }.bold()
                    }
                }
            }
            .onAppear {
                if cards.isEmpty {
                    modelContext.insert(BusinessCard())
                }
            }
            .sheet(isPresented: $showImagePicker) {
                NativeImagePicker(allowsEditing: true) { image in
                    handleSelection(image)
                }
            }
        }
    }
    
    // MARK: - 逻辑处理逻辑
    
    func handleSelection(_ image: UIImage) {
        guard let card = cards.first else { return }
        
        // 用户传什么就显示什么，不进行任何滤镜或透明处理
        let data = image.jpegData(compressionQuality: 0.8)
        
        switch activePicker {
        case .firmLogo:
            // 为了兼容可能的透明 PNG，Logo 优先尝试获取 PNG 数据
            card.firmLogoData = image.pngData() ?? data
        case .lawyerPhoto:
            card.lawyerPhotoData = image.jpegData(compressionQuality: 0.7)
        case .firmPhoto:
            card.firmPhotoData = image.jpegData(compressionQuality: 0.7)
        case .avatar:
            card.avatarData = data
        case .qr:
            card.qrCodeData = data
        case .background:
            if card.templateId == "elite_pro" { card.bgEliteData = data }
            else if card.templateId == "pure_minimal" { card.bgMinimalData = data }
        default: break
        }
        try? modelContext.save()
    }
    
    func bindingFor(_ field: CardField, in card: BusinessCard) -> Binding<String> {
        switch field {
        case .name: return Binding(get: { card.name }, set: { card.name = $0 })
        case .title: return Binding(get: { card.title }, set: { card.title = $0 })
        case .lawFirm: return Binding(get: { card.lawFirm }, set: { card.lawFirm = $0 })
        case .phone: return Binding(get: { card.phone }, set: { card.phone = $0 })
        case .email: return Binding(get: { card.email }, set: { card.email = $0 })
        case .address: return Binding(get: { card.address }, set: { card.address = $0 })
        case .businessScope: return Binding(get: { card.businessScope }, set: { card.businessScope = $0 })
        case .bio: return Binding(get: { card.bio }, set: { card.bio = $0 })
        case .education: return Binding(get: { card.education }, set: { card.education = $0 })
        case .majorCases: return Binding(get: { card.majorCases }, set: { card.majorCases = $0 })
        case .publications: return Binding(get: { card.publications }, set: { card.publications = $0 })
        case .firmIntro: return Binding(get: { card.firmIntro }, set: { card.firmIntro = $0 })
        }
    }

    @MainActor func saveAsImage(card: BusinessCard, config: CardTemplate) {
        // ImageRenderer 在导出时，确保使用 Engine 内的分发模式，防止长图保存为空白
        let renderer = ImageRenderer(content:
            CardEngineView(card: card, config: config, isExporting: true)
                .background(Color.white)
        )
        renderer.scale = 3.0
        if let uiImage = renderer.uiImage {
            UIImageWriteToSavedPhotosAlbum(uiImage, nil, nil, nil)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}

// MARK: - 辅助组件

struct EditorRow: View {
    let label: String
    @Binding var text: String
    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .leading)
                .padding(.top, 2)
            
            TextField("请输入内容", text: $text, axis: .vertical)
                .font(.body)
                .lineLimit(1...6)
        }
        .padding(14)
    }
}

struct ActionTabBtn: View {
    let title: String
    let icon: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 18))
                Text(title).font(.system(size: 11, weight: .bold))
            }
            .frame(width: 75, height: 75)
            .background(Color.white)
            .foregroundColor(.blue)
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.04), radius: 5)
        }
    }
}

struct NativeImagePicker: UIViewControllerRepresentable {
    var allowsEditing: Bool
    var completionHandler: (UIImage) -> Void
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.allowsEditing = allowsEditing
        p.delegate = context.coordinator
        return p
    }
    
    func updateUIViewController(_ ui: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: NativeImagePicker
        init(_ parent: NativeImagePicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let img = info[.editedImage] as? UIImage ?? info[.originalImage] as? UIImage {
                parent.completionHandler(img)
            }
            picker.dismiss(animated: true)
        }
    }
}
