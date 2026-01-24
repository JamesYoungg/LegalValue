import SwiftUI
import PhotosUI

// MARK: - 1. 数据模型 (移除 Love 类型)
enum WisdomType: String, Codable {
    case quote = "quote"
    case movie = "movie"
    case statute = "statute"
    // case love = "love" // 🗑️ 已移除
    
    var label: String {
        switch self {
        case .quote: return "名言"
        case .movie: return "影视"
        case .statute: return "法条"
        }
    }
    
    var icon: String {
        switch self {
        case .quote: return "quote.opening"
        case .movie: return "film"
        case .statute: return "book.closed.fill"
        }
    }
    
    var color: Color {
        // 统一使用白色或根据需要区分
        return .white.opacity(0.9)
    }
}

struct WisdomItem: Codable, Equatable {
    let id = UUID()
    let content: String
    let source: String
    let type: WisdomType
    
    enum CodingKeys: String, CodingKey {
        case content, source, type
    }
}

// MARK: - 2. 数据管理器
class WisdomManager: ObservableObject {
    static let shared = WisdomManager()
    @Published var allItems: [WisdomItem] = []
    
    private let customBgURL: URL = {
        let urls = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        return urls[0].appendingPathComponent("custom_wisdom_bg.jpg")
    }()
    
    init() { loadJSON() }
    
    func loadJSON() {
        guard let url = Bundle.main.url(forResource: "wisdoms", withExtension: "json") else {
            // 兜底数据
            allItems = [WisdomItem(content: "请检查 wisdoms.json 文件", source: "系统提示", type: .quote)]
            return
        }
        do {
            let data = try Data(contentsOf: url)
            // 过滤掉解析失败的项目 (比如旧的 love 类型) 以防崩溃
            // 这里为了严谨，直接尝试解码。请确保 JSON 中没有非法 type。
            allItems = try JSONDecoder().decode([WisdomItem].self, from: data)
        } catch {
            print("JSON 解析错误: \(error)")
            // 如果解析失败，给一条默认数据防止白屏
            allItems = [WisdomItem(content: "解析错误，请移除 JSON 中的 love 类型数据", source: "调试信息", type: .quote)]
        }
    }
    
    func getRandom() -> WisdomItem {
        allItems.randomElement() ?? WisdomItem(content: "暂无数据", source: "", type: .quote)
    }
    
    func saveCustomImage(data: Data) {
        try? data.write(to: customBgURL); objectWillChange.send()
    }
    func loadCustomImage() -> UIImage? {
        if let data = try? Data(contentsOf: customBgURL), let image = UIImage(data: data) { return image }
        return nil
    }
    func removeCustomImage() {
        try? FileManager.default.removeItem(at: customBgURL); objectWillChange.send()
    }
    var hasCustomImage: Bool { FileManager.default.fileExists(atPath: customBgURL.path) }
}

// MARK: - 3. 每日律言组件
struct DailyWisdomView: View {
    @StateObject private var manager = WisdomManager.shared
    @State private var currentItem: WisdomItem = WisdomManager.shared.getRandom()
    // 默认背景只在 1 和 2 之间切换 (假设你只预设了这两张)
    @State private var currentBgIndex: Int = Int.random(in: 1...2)
    
    @State private var isVisible: Bool = true
    @State private var offset: CGSize = .zero
    @State private var showPhotoPicker = false
    @State private var selectedItem: PhotosPickerItem?
    
    @State private var timer = Timer.publish(every: 8, on: .main, in: .common).autoconnect()
    @State private var isInteracting = false
    
    let customFontName: String? = nil
    
    var today: (month: String, day: String) {
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US"); formatter.dateFormat = "MMM"
        let m = formatter.string(from: Date()).uppercased()
        let d = Calendar.current.component(.day, from: Date())
        return (m, "\(d)")
    }
    
    var body: some View {
        if isVisible {
            ZStack {
                // ✨ [Layer 0] 永久安全底座 (防止闪黑的核心)
                // 永远放一张图垫底。当上层图片淡出时，用户看到的是这张图，而不是黑色。
                Image("wisdom_bg_1") // 请确保 Assets 里有这张图
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: 180)
                    .frame(maxWidth: .infinity)
                    .clipped()
                
                // ✨ [Layer 1] 动态切换层 (覆盖在底座之上)
                Group {
                    if let customImg = manager.loadCustomImage() {
                        Image(uiImage: customImg).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        // 你的 Assets 图片：wisdom_bg_1 ~ wisdom_bg_2
                        Image("wisdom_bg_\(currentBgIndex)").resizable().aspectRatio(contentMode: .fill)
                    }
                }
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipped()
                .id(manager.hasCustomImage ? "custom" : "bg_\(currentBgIndex)")
                // 使用 opacity 过渡，因为底下有图垫着，所以看起来是完美的图片融合
                .transition(.opacity.animation(.easeInOut(duration: 0.8)))
                
                // [Layer 2] 永久存在的黑色遮罩 (增加文字可读性)
                LinearGradient(
                    colors: [.black.opacity(0.8), .black.opacity(0.2)],
                    startPoint: .bottomLeading,
                    endPoint: .topTrailing
                )
                
                // [Layer 3] 内容层
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: currentItem.type.icon).font(.caption2).foregroundStyle(currentItem.type.color)
                            Text(currentItem.type.label).font(.system(size: 10, weight: .bold)).tracking(1)
                        }
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.ultraThinMaterial).clipShape(Capsule()).foregroundStyle(.white.opacity(0.9))
                        
                        Text(currentItem.content)
                            .font(getFont(size: 19))
                            .lineSpacing(5)
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.5), radius: 2, x: 0, y: 1)
                            .minimumScaleFactor(0.8)
                            .multilineTextAlignment(.leading)
                            .lineLimit(4)
                            .id("txt_\(currentItem.id)")
                            .transition(.push(from: .bottom).combined(with: .opacity))
                        
                        Spacer()
                        
                        Text(currentItem.source)
                            .font(getFont(size: 12))
                            .italic()
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .id("src_\(currentItem.id)")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(today.month).font(.system(size: 12, weight: .bold, design: .monospaced)).tracking(1).foregroundStyle(.white.opacity(0.7))
                        Text(today.day).font(.system(size: 42, weight: .light, design: .serif)).foregroundStyle(.white)
                    }.padding(.top, 4)
                }
                .padding(24)
            }
            .frame(height: 180)
            .cornerRadius(20)
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.15), lineWidth: 1))
            .shadow(color: .black.opacity(0.15), radius: 15, x: 0, y: 8)
            // 交互
            .contextMenu {
                Button { UIPasteboard.general.string = "\(currentItem.content)\n\(currentItem.source)" } label: { Label("复制内容", systemImage: "doc.on.doc") }
                Button { showPhotoPicker = true } label: { Label("更换背景图片...", systemImage: "photo") }
                if manager.hasCustomImage {
                    Button(role: .destructive) { manager.removeCustomImage() } label: { Label("恢复默认背景", systemImage: "arrow.counterclockwise") }
                }
                Button(role: .destructive) { withAnimation { isVisible = false } } label: { Label("隐藏卡片", systemImage: "eye.slash") }
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedItem, matching: .images)
            .onChange(of: selectedItem) { _, newItem in
                if let item = newItem {
                    Task {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            await MainActor.run { manager.saveCustomImage(data: data) }
                        }
                    }
                }
            }
            .offset(x: offset.width)
            .opacity(2 - Double(abs(offset.width / 100)))
            .gesture(
                DragGesture()
                    .onChanged { gesture in
                        isInteracting = true; offset = gesture.translation
                    }
                    .onEnded { gesture in
                        isInteracting = false
                        if abs(gesture.translation.width) > 100 {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                offset.width = gesture.translation.width > 0 ? 1000 : -1000
                                isVisible = false
                            }
                        } else {
                            withAnimation(.spring()) { offset = .zero }
                        }
                    }
            )
            .onTapGesture { refresh(); resetTimer() }
            .onLongPressGesture(minimumDuration: 0.5, pressing: { p in isInteracting = p }) { }
            .onReceive(timer) { _ in if !isInteracting { withAnimation(.spring()) { refresh(isAuto: true) } } }
        }
    }
    
    func getFont(size: CGFloat) -> Font {
        if let name = customFontName { return .custom(name, size: size) } else { return .custom("STSong", size: size) }
    }
    
    func refresh(isAuto: Bool = false) {
        if !isAuto { let generator = UIImpactFeedbackGenerator(style: .light); generator.impactOccurred() }
        currentItem = manager.getRandom()
        // 只在 1-2 之间随机，因为你预设了两张
        if !manager.hasCustomImage { currentBgIndex = Int.random(in: 1...2) }
    }
    
    func resetTimer() {
        self.timer.upstream.connect().cancel()
        self.timer = Timer.publish(every: 8, on: .main, in: .common).autoconnect()
    }
}
