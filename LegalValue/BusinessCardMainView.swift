import SwiftUI
import SwiftData
import PhotosUI

struct BusinessCardMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var cards: [BusinessCard]
    
    // 媒体状态
    @State private var activePicker: PhotoType?
    enum PhotoType { case avatar, qr, background, firmLogo, lawyerPhoto, firmPhoto }
    @State private var showImagePicker = false
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let card = cards.first {
                    // --- 1. 顶部模版切换 (独立置顶，不随滚动条走) ---
                    VStack(spacing: 0) {
                        HStack(spacing: 40) {
                            ForEach(AvailableTemplates) { t in
                                Button {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    withAnimation(.spring(response: 0.3)) { card.templateId = t.id }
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
                        .padding(.bottom, 10)
                        Divider()
                    }
                    .background(Color.white)

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 20) {
                            let config = AvailableTemplates.first { $0.id == card.templateId } ?? AvailableTemplates[0]
                            
                            // --- 2. 名片预览区 ---
                            CardEngineView(card: card, config: config, isExporting: false)
                                .padding(.top, 15)
                                .contextMenu {
                                    Button { saveAsImage(card: card, config: config) } label: { Label("保存高清图片", systemImage: "photo") }
                                    Button(role: .destructive) { withAnimation { card.resetAllMedia(); try? modelContext.save() } } label: { Label("恢复默认样式", systemImage: "arrow.counterclockwise") }
                                }
                            
                            // --- 3. 动态上传入口 (一字排开) ---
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
                                }.padding(.horizontal).padding(.vertical, 5)
                            }

                            // --- 4. 资料编辑区 ---
                            VStack(alignment: .leading, spacing: 12) {
                                Text("资料编辑").font(.system(size: 14, weight: .bold)).foregroundColor(.secondary).padding(.leading, 6)
                                VStack(spacing: 0) {
                                    ForEach(config.fields, id: \.self) { field in
                                        if field == .businessScope {
                                            TagEditorRow(text: bindingFor(field, in: card)).focused($isFieldFocused)
                                        } else {
                                            EditorRow(label: field.rawValue, text: bindingFor(field, in: card)).focused($isFieldFocused)
                                        }
                                        if field != config.fields.last { Divider().padding(.leading) }
                                    }
                                }.background(Color.white).cornerRadius(16)
                            }.padding(.horizontal)
                        }
                        .padding(.bottom, 120)
                    }
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            // ✅ 正确放置 Toolbar，确保“完成”按钮回归
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { isFieldFocused = false }.bold().foregroundColor(.blue)
                }
            }
            .onAppear { if cards.isEmpty { modelContext.insert(BusinessCard()) } }
            .sheet(isPresented: $showImagePicker) { NativeImagePicker(allowsEditing: true) { handleSelection($0) } }
        }
    }
    
    // MARK: - 逻辑分发
    func handleSelection(_ image: UIImage) {
        guard let card = cards.first else { return }
        let data = image.jpegData(compressionQuality: 0.8)
        switch activePicker {
        case .firmLogo: card.firmLogoData = image.pngData() ?? data
        case .lawyerPhoto: card.lawyerPhotoData = image.jpegData(compressionQuality: 0.7)
        case .firmPhoto: card.firmPhotoData = image.jpegData(compressionQuality: 0.7)
        case .avatar: card.avatarData = data
        case .qr: card.qrCodeData = data
        case .background:
            if card.templateId == "elite_pro" { card.bgEliteData = data }
            else { card.bgMinimalData = data }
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
        let renderer = ImageRenderer(content: CardEngineView(card: card, config: config, isExporting: true).background(Color.white))
        renderer.scale = 3.0
        if let uiImage = renderer.uiImage { UIImageWriteToSavedPhotosAlbum(uiImage, nil, nil, nil); UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}

// --- 辅助组件 ---
struct TagEditorRow: View {
    @Binding var text: String; @State private var newTag: String = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("业务领域").font(.subheadline).foregroundColor(.secondary).frame(width: 80, alignment: .leading)
                TextField("输入新标签并按回车", text: $newTag, onCommit: addTag).font(.body)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    let tags = text.components(separatedBy: ",").filter { !$0.isEmpty }
                    ForEach(tags, id: \.self) { tag in
                        HStack(spacing: 4) {
                            Text(tag).font(.system(size: 12, weight: .medium))
                            Button { removeTag(tag) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 14)) }
                        }.padding(.horizontal, 10).padding(.vertical, 5).background(Color.blue.opacity(0.1)).foregroundColor(.blue).cornerRadius(8)
                    }
                }
            }
        }.padding(14)
    }
    func addTag() { let trimmed = newTag.trimmingCharacters(in: .whitespaces); if !trimmed.isEmpty { text += text.isEmpty ? trimmed : ",\(trimmed)"; newTag = "" } }
    func removeTag(_ tag: String) { text = text.components(separatedBy: ",").filter { $0 != tag }.joined(separator: ",") }
}

struct EditorRow: View {
    let label: String; @Binding var text: String
    var body: some View {
        HStack(alignment: .top) {
            Text(label).font(.subheadline).foregroundColor(.secondary).frame(width: 80, alignment: .leading).padding(.top, 2)
            TextField("请输入", text: $text, axis: .vertical).font(.body).lineLimit(1...6)
        }.padding(14)
    }
}

struct ActionTabBtn: View {
    let title: String; let icon: String; var action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) { Image(systemName: icon).font(.system(size: 18)); Text(title).font(.system(size: 11, weight: .bold)) }
            .frame(width: 75, height: 75).background(Color.white).foregroundColor(.blue).cornerRadius(12).shadow(color: .black.opacity(0.04), radius: 5)
        }
    }
}

struct NativeImagePicker: UIViewControllerRepresentable {
    var allowsEditing: Bool; var completionHandler: (UIImage) -> Void
    func makeUIViewController(context: Context) -> UIImagePickerController { let p = UIImagePickerController(); p.allowsEditing = allowsEditing; p.delegate = context.coordinator; return p }
    func updateUIViewController(_ ui: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let p: NativeImagePicker; init(_ p: NativeImagePicker) { self.p = p }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) { if let img = info[.editedImage] as? UIImage ?? info[.originalImage] as? UIImage { p.completionHandler(img) }; picker.dismiss(animated: true) }
    }
}
