import SwiftUI
import SwiftData

struct BusinessCardMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var cards: [BusinessCard]
    
    // 媒体选择状态
    @State private var activePicker: PhotoType?
    enum PhotoType { case avatar, qr, background, firmLogo, lawyerPhoto, firmPhoto }
    @State private var showImagePicker = false
    
    // ✅ 焦点状态
    @FocusState private var isFieldFocused: Bool
    
    // ✅ 动画命名空间
    @Namespace private var animationNamespace

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let card = cards.first {
                    // 🔥 关键修复：添加 @Bindable 包装，使 $card 可用
                    @Bindable var card = card
                    
                    // --- 1. 顶部模版切换 (胶囊圆角风格) ---
                    VStack(spacing: 0) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(AvailableTemplates) { t in
                                    Button {
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                                            card.templateId = t.id
                                        }
                                        saveData()
                                    } label: {
                                        Text(t.name)
                                            .font(.system(size: 14, weight: card.templateId == t.id ? .bold : .medium))
                                            .foregroundColor(card.templateId == t.id ? .white : .secondary)
                                            .padding(.vertical, 8)
                                            .padding(.horizontal, 16)
                                            .background {
                                                if card.templateId == t.id {
                                                    Capsule()
                                                        .fill(t.themeColor)
                                                        .matchedGeometryEffect(id: "ActiveTabIndicator", in: animationNamespace)
                                                        .shadow(color: t.themeColor.opacity(0.4), radius: 5, y: 3)
                                                } else {
                                                    Capsule().fill(Color(uiColor: .systemGray6))
                                                }
                                            }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 12)
                        }
                    }
                    .background(Color.white)
                    .shadow(color: Color.black.opacity(0.03), radius: 3, y: 3)
                    .zIndex(1)

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 20) {
                            let config = AvailableTemplates.first { $0.id == card.templateId } ?? AvailableTemplates[0]
                            
                            // --- 2. 名片预览区 (支持右键导出与重置) ---
                            CardEngineView(card: card, config: config, isExporting: false)
                                .padding(.top, 20)
                                .contextMenu {
                                    Button { saveAsImage(card: card, config: config) } label: {
                                        Label("导出高清名片", systemImage: "square.and.arrow.down")
                                    }
                                    
                                    Divider()
                                    
                                    Button(role: .destructive) {
                                        withAnimation {
                                            card.resetAllMedia()
                                            saveData()
                                        }
                                        UINotificationFeedbackGenerator().notificationOccurred(.warning)
                                    } label: {
                                        Label("恢复默认样式", systemImage: "arrow.counterclockwise")
                                    }
                                }
                            
                            // --- 3. 动态上传入口 ---
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    if config.id == "elite_pro" {
                                        ActionTabBtn(title: "换头像", icon: "person.circle") { activePicker = .avatar; showImagePicker = true }
                                        ActionTabBtn(title: "换背景", icon: "photo") { activePicker = .background; showImagePicker = true }
                                        ActionTabBtn(title: "二维码", icon: "qrcode") { activePicker = .qr; showImagePicker = true }
                                    }
                                    
                                    
                                    if config.id == "long_vertical_pro" || config.id == "light_long_vertical" {
                                        ActionTabBtn(title: "头像", icon: "person.circle") { activePicker = .avatar; showImagePicker = true }
                                        ActionTabBtn(title: "形象照", icon: "figure.stand") { activePicker = .lawyerPhoto; showImagePicker = true }
                                        ActionTabBtn(title: "律所照", icon: "building.2") { activePicker = .firmPhoto; showImagePicker = true }
                                        ActionTabBtn(title: "律所Logo", icon: "seal") { activePicker = .firmLogo; showImagePicker = true }
                                        ActionTabBtn(title: "二维码", icon: "qrcode") { activePicker = .qr; showImagePicker = true }
                                    }
                                    
                                    if config.id == "pure_minimal" {
                                        ActionTabBtn(title: "律所Logo", icon: "seal") { activePicker = .firmLogo; showImagePicker = true }
                                        ActionTabBtn(title: "二维码", icon: "qrcode") { activePicker = .qr; showImagePicker = true }
                                    }
                                }
                                .padding(.horizontal)
                                .padding(.vertical, 5)
                            }

                            // ✅ 关键修复：背景图切换模块 (分别绑定不同变量)
                            if config.id == "long_vertical_pro" {
                                // 绑定到 selectedLongDarkBg
                                BackgroundPickerView(title: "帝王背景切换", selection: $card.selectedLongDarkBg, options: EliteBackgrounds)
                            } else if config.id == "light_long_vertical" {
                                // 绑定到 selectedLongLightBg
                                BackgroundPickerView(title: "清雅背景切换", selection: $card.selectedLongLightBg, options: LightBackgrounds)
                            }

                            // --- 4. 资料编辑区 ---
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
                                .background(Color.white)
                                .cornerRadius(16)
                            }
                            .padding(.horizontal)
                        }
                        .padding(.bottom, 120)
                    }
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            
            // --- 5. 工具栏 ---
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if isFieldFocused {
                        Button("确认保存") {
                            saveData()
                            isFieldFocused = false
                        }
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.blue)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        saveData()
                        isFieldFocused = false
                    }
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.blue)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: isFieldFocused)
            .onAppear {
                if cards.isEmpty { modelContext.insert(BusinessCard()) }
            }
            .sheet(isPresented: $showImagePicker) {
                NativeImagePicker(allowsEditing: true) { handleSelection($0) }
            }
        }
    }
    
    // MARK: - 逻辑处理区
    
    private func saveData() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        try? modelContext.save()
    }

    private func handleSelection(_ image: UIImage) {
        guard let card = cards.first else { return }
        let data = image.jpegData(compressionQuality: 0.8)
        
        switch activePicker {
        case .avatar: card.avatarData = data
        case .qr: card.qrCodeData = data
        case .background: card.bgEliteData = data
        case .lawyerPhoto: card.lawyerPhotoData = data
        case .firmPhoto: card.firmPhotoData = data
        case .firmLogo: card.firmLogoData = data
        default: break
        }
        saveData()
    }
    
    private func bindingFor(_ field: CardField, in card: BusinessCard) -> Binding<String> {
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
        let renderer = ImageRenderer(content:
            CardEngineView(card: card, config: config, isExporting: true)
        )
        renderer.scale = 3.0
        if let uiImage = renderer.uiImage {
            UIImageWriteToSavedPhotosAlbum(uiImage, nil, nil, nil)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}

// MARK: - 辅助子组件

struct BackgroundPickerView: View {
    let title: String
    @Binding var selection: String?
    let options: [String]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 14, weight: .bold)).foregroundColor(.secondary).padding(.leading, 6)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(options, id: \.self) { bgName in
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selection = bgName
                            }
                        } label: {
                            Image(bgName) // ⚠️ 确保 Assets 中存在该图片
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 80, height: 120) // 竖向比例
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.blue, lineWidth: (selection == bgName) ? 3 : 0)
                                )
                                .shadow(radius: 2)
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
    }
}

struct EditorRow: View {
    let label: String
    @Binding var text: String
    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .leading)
                .padding(.top, 2)
            TextField("请输入\(label)", text: $text, axis: .vertical)
                .font(.system(size: 15))
                .lineLimit(1...6)
        }
        .padding(14)
    }
}

struct ActionTabBtn: View {
    let title: String; let icon: String; var action: () -> Void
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
        let p: NativeImagePicker
        init(_ p: NativeImagePicker) { self.p = p }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let img = info[.editedImage] as? UIImage ?? info[.originalImage] as? UIImage {
                p.completionHandler(img)
            }
            picker.dismiss(animated: true)
        }
    }
}
