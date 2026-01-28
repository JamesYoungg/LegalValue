import SwiftUI
import SwiftData
import PhotosUI

struct BusinessCardMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var cards: [BusinessCard]
    
    @State private var activePicker: PhotoType?
    enum PhotoType { case avatar, qr, background, firmLogo }
    
    @State private var showImagePicker = false
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 25) {
                    if let card = cards.first {
                        let config = AvailableTemplates.first { $0.id == card.templateId } ?? AvailableTemplates[0]
                        
                        // 1. 预览区 (置顶)
                        CardEngineView(card: card, config: config, isExporting: false)
                            .padding(.top, 10)
                            .contextMenu {
                                Button { saveAsImage(card: card, config: config) } label: {
                                    Label("保存高清图片 (PNG)", systemImage: "photo")
                                }
                                Button(role: .destructive) { resetBg(card) } label: {
                                    Label("重置背景", systemImage: "arrow.uturn.backward")
                                }
                            }
                        
                        // 2. 模版胶囊切换
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(AvailableTemplates) { t in
                                    HStack(spacing: 6) {
                                        Circle().fill(t.themeColor).frame(width: 8, height: 8)
                                        Text(t.name).font(.system(size: 13, weight: .bold))
                                        if t.id == "premium_gold" { Image(systemName: "crown.fill").font(.system(size: 10)).foregroundColor(.orange) }
                                    }
                                    .padding(.horizontal, 14).padding(.vertical, 10)
                                    .background(card.templateId == t.id ? t.themeColor.opacity(0.15) : Color.white)
                                    .foregroundColor(card.templateId == t.id ? t.themeColor : .secondary)
                                    .clipShape(Capsule())
                                    .onTapGesture { withAnimation { card.templateId = t.id } }
                                }
                            }
                            .padding(.horizontal)
                        }
                        
                        // 3. 上传功能区 (带律所Logo动态显示逻辑)
                        HStack(spacing: 10) {
                            ActionBtn(title: "换头像", icon: "person.circle") { activePicker = .avatar; showImagePicker = true }
                            ActionBtn(title: "微信码", icon: "qrcode") { activePicker = .qr; showImagePicker = true }
                            ActionBtn(title: "改背景", icon: "photo.fill") { activePicker = .background; showImagePicker = true }
                            if config.id == "pure_minimal" {
                                ActionBtn(title: "律所Logo", icon: "building.2") { activePicker = .firmLogo; showImagePicker = true }
                            }
                        }
                        .padding(.horizontal)

                        // 4. 编辑区 (✅ 核心改进：根据模版动态过滤字段)
                        VStack(alignment: .leading, spacing: 12) {
                            Text("资料编辑").font(.system(size: 14, weight: .bold)).foregroundColor(.secondary).padding(.leading, 6)
                            VStack(spacing: 0) {
                                ForEach(config.fields, id: \.self) { field in
                                    EditorRow(label: field.rawValue, text: bindingFor(field: field, card: card))
                                        .focused($isFieldFocused)
                                    if field != config.fields.last { Divider().padding(.leading) }
                                }
                            }
                            .background(Color.white).cornerRadius(16)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.bottom, 60)
            }
            .navigationBarTitleDisplayMode(.inline)
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar {
                if isFieldFocused {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("完成") { isFieldFocused = false }.bold()
                    }
                }
            }
            .onAppear { if cards.isEmpty { modelContext.insert(BusinessCard()) } }
            .sheet(isPresented: $showImagePicker) {
                NativeImagePicker(allowsEditing: true) { image in
                    handleSelection(image)
                }
            }
        }
    }
    
    // ✅ 动态绑定：根据枚举返回对应的字符串绑定
    func bindingFor(field: CardField, card: BusinessCard) -> Binding<String> {
        switch field {
        case .name: return Binding(get: { card.name }, set: { card.name = $0 })
        case .title: return Binding(get: { card.title }, set: { card.title = $0 })
        case .lawFirm: return Binding(get: { card.lawFirm }, set: { card.lawFirm = $0 })
        case .phone: return Binding(get: { card.phone }, set: { card.phone = $0 })
        case .businessScope: return Binding(get: { card.businessScope }, set: { card.businessScope = $0 })
        case .address: return Binding(get: { card.address }, set: { card.address = $0 })
        }
    }
    
    func handleSelection(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.8), let card = cards.first else { return }
        switch activePicker {
        case .avatar: card.avatarData = data
        case .qr: card.qrCodeData = data
        case .firmLogo: card.firmLogoData = data
        case .background:
            switch card.templateId {
            case "elite_pro": card.bgEliteData = data
            case "visual_vanguard": card.bgVanguardData = data
            case "pure_minimal": card.bgMinimalData = data
            case "premium_gold": card.bgGoldData = data
            default: break
            }
        default: break
        }
    }
    
    func resetBg(_ card: BusinessCard) {
        switch card.templateId {
        case "elite_pro": card.bgEliteData = nil
        case "visual_vanguard": card.bgVanguardData = nil
        case "pure_minimal": card.bgMinimalData = nil
        case "premium_gold": card.bgGoldData = nil
        default: break
        }
    }

    @MainActor func saveAsImage(card: BusinessCard, config: CardTemplate) {
        let renderer = ImageRenderer(content: CardEngineView(card: card, config: config, isExporting: true).clipShape(RoundedRectangle(cornerRadius: 16)))
        renderer.scale = 3.0
        renderer.isOpaque = false
        if let uiImage = renderer.uiImage { UIImageWriteToSavedPhotosAlbum(uiImage, nil, nil, nil) }
    }
}

// MARK: - 辅助组件

struct EditorRow: View {
    let label: String; @Binding var text: String
    var body: some View {
        HStack {
            Text(label).font(.subheadline).foregroundColor(.secondary).frame(width: 70, alignment: .leading)
            TextField("请输入", text: $text).font(.body)
        }.padding(14)
    }
}

struct ActionBtn: View {
    let title: String; let icon: String; var action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 16))
                Text(title).font(.system(size: 10, weight: .bold))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color.white).foregroundColor(.blue).cornerRadius(12).shadow(color: .black.opacity(0.04), radius: 5)
        }
    }
}

struct NativeImagePicker: UIViewControllerRepresentable {
    var allowsEditing: Bool; var completionHandler: (UIImage) -> Void
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController(); p.allowsEditing = allowsEditing; p.delegate = context.coordinator; return p
    }
    func updateUIViewController(_ ui: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let p: NativeImagePicker
        init(_ p: NativeImagePicker) { self.p = p }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let img = info[.editedImage] as? UIImage ?? info[.originalImage] as? UIImage { p.completionHandler(img) }
            picker.dismiss(animated: true)
        }
    }
}
