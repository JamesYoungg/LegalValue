import SwiftUI
import PhotosUI

// MARK: - 1. 数据模型
enum WisdomType: String, Codable {
    case quote = "quote"
    case movie = "movie"
    case statute = "statute"
    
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
    
    var color: Color { .white.opacity(0.9) }
}

struct WisdomItem: Codable, Equatable {
    let id = UUID()
    let content: String
    let source: String
    let type: WisdomType
    
    // 自定义 CodingKeys 忽略 id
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
            // 兜底数据，防止 crash
            allItems = [
                WisdomItem(content: "法律的生命不在于逻辑，而在于经验。", source: "奥利弗·温德尔·霍姆斯", type: .quote),
                WisdomItem(content: "一次不公正的审判，其恶果甚至超过十次犯罪。", source: "培根", type: .quote),
                WisdomItem(content: "法治意味着，政府除非获得法律许可，否则不得行事。", source: "戴雪", type: .statute)
            ]
            return
        }
        
        do {
            let data = try Data(contentsOf: url)
            allItems = try JSONDecoder().decode([WisdomItem].self, from: data)
        } catch {
            print("JSON 解析失败: \(error)")
            // 发生错误时的默认数据
            allItems = [WisdomItem(content: "受人之托，忠人之事。", source: "律师格言", type: .quote)]
        }
    }
    
    func getRandom() -> WisdomItem {
        allItems.randomElement() ?? WisdomItem(content: "暂无数据", source: "", type: .quote)
    }
    
    // 背景图管理
    func saveCustomImage(data: Data) {
        try? data.write(to: customBgURL)
        objectWillChange.send()
    }
    
    func loadCustomImage() -> UIImage? {
        if let data = try? Data(contentsOf: customBgURL), let image = UIImage(data: data) {
            return image
        }
        return nil
    }
    
    func removeCustomImage() {
        try? FileManager.default.removeItem(at: customBgURL)
        objectWillChange.send()
    }
    
    var hasCustomImage: Bool {
        FileManager.default.fileExists(atPath: customBgURL.path)
    }
}

// MARK: - 3. 每日律言视图 (核心组件)
struct DailyWisdomView: View {
    @StateObject private var manager = WisdomManager.shared
    @State private var currentItem: WisdomItem
    
    // 背景图控制
    @State private var currentBgIndex: Int = Int.random(in: 1...2)
    @State private var showPhotoPicker = false
    @State private var selectedItem: PhotosPickerItem?
    
    // 计时器与交互
    @State private var timer = Timer.publish(every: 8, on: .main, in: .common).autoconnect()
    @State private var isInteracting = false
    
    init() {
        // 初始化时获取一条随机格言
        _currentItem = State(initialValue: WisdomManager.shared.getRandom())
    }
    
    var today: (month: String, day: String) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "MMM"
        let m = formatter.string(from: Date()).uppercased()
        let d = Calendar.current.component(.day, from: Date())
        return (m, "\(d)")
    }
    
    var body: some View {
        ZStack {
            // [Layer 0] 永久安全底座 (防止图片切换时的闪黑)
            Image("wisdom_bg_1") // ⚠️ 请确保 Assets 中有 wisdom_bg_1
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipped()
            
            // [Layer 1] 动态背景层 (支持自定义或预设)
            Group {
                if let customImg = manager.loadCustomImage() {
                    Image(uiImage: customImg)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    // 随机显示预设图片 wisdom_bg_1 或 wisdom_bg_2
                    Image("wisdom_bg_\(currentBgIndex)")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                }
            }
            .frame(height: 180)
            .frame(maxWidth: .infinity)
            .clipped()
            .id(manager.hasCustomImage ? "custom" : "bg_\(currentBgIndex)")
            .transition(.opacity.animation(.easeInOut(duration: 0.8)))
            
            // [Layer 2] 黑色渐变遮罩 (保证文字清晰度)
            LinearGradient(
                colors: [.black.opacity(0.8), .black.opacity(0.2)],
                startPoint: .bottomLeading,
                endPoint: .topTrailing
            )
            
            // [Layer 3] 文字内容层
            HStack(alignment: .top, spacing: 16) {
                // 左侧文本
                VStack(alignment: .leading, spacing: 10) {
                    // 类型标签
                    HStack(spacing: 6) {
                        Image(systemName: currentItem.type.icon)
                            .font(.caption2)
                            .foregroundStyle(currentItem.type.color)
                        Text(currentItem.type.label)
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .foregroundStyle(.white.opacity(0.9))
                    
                    // 格言正文
                    Text(currentItem.content)
                        .font(.custom("STSong", size: 19)) // 尝试使用宋体
                        .lineSpacing(5)
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.5), radius: 2, x: 0, y: 1)
                        .minimumScaleFactor(0.8)
                        .multilineTextAlignment(.leading)
                        .lineLimit(4)
                        .id("txt_\(currentItem.id)") // ID 变化触发动画
                        .transition(.push(from: .bottom).combined(with: .opacity))
                    
                    Spacer()
                    
                    // 出处
                    Text("—— \(currentItem.source)")
                        .font(.system(size: 12))
                        .italic()
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .id("src_\(currentItem.id)")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                // 右侧日期 (仪式感)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(today.month)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.7))
                    Text(today.day)
                        .font(.system(size: 42, weight: .light, design: .serif))
                        .foregroundStyle(.white)
                }
                .padding(.top, 4)
            }
            .padding(24)
        }
        // 容器样式
        .frame(height: 180)
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(.white.opacity(0.15), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.15), radius: 15, x: 0, y: 8)
        // 交互逻辑
        .contextMenu {
            Button {
                UIPasteboard.general.string = "\(currentItem.content)\n—— \(currentItem.source)"
            } label: {
                Label("复制内容", systemImage: "doc.on.doc")
            }
            
            Button {
                showPhotoPicker = true
            } label: {
                Label("更换背景图片...", systemImage: "photo")
            }
            
            if manager.hasCustomImage {
                Button(role: .destructive) {
                    manager.removeCustomImage()
                } label: {
                    Label("恢复默认背景", systemImage: "arrow.counterclockwise")
                }
            }
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedItem, matching: .images)
        .onChange(of: selectedItem) { _, newItem in
            if let item = newItem {
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        await MainActor.run {
                            manager.saveCustomImage(data: data)
                        }
                    }
                }
            }
        }
        // 点击刷新 (并重置计时器)
        .onTapGesture {
            refresh()
            resetTimer()
        }
        // 长按暂停轮播
        .onLongPressGesture(minimumDuration: 0.5, pressing: { pressing in
            isInteracting = pressing
        }) { }
        // 自动轮播
        .onReceive(timer) { _ in
            if !isInteracting {
                withAnimation(.spring()) {
                    refresh(isAuto: true)
                }
            }
        }
    }
    
    // 刷新逻辑
    func refresh(isAuto: Bool = false) {
        if !isAuto {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
        }
        
        // 切换内容
        currentItem = manager.getRandom()
        
        // 切换背景 (只有在非自定义背景模式下)
        if !manager.hasCustomImage {
            // 简单逻辑：在 1 和 2 之间切换，模拟动态感
            currentBgIndex = (currentBgIndex == 1) ? 2 : 1
        }
    }
    
    // 重置计时器
    func resetTimer() {
        self.timer.upstream.connect().cancel()
        self.timer = Timer.publish(every: 8, on: .main, in: .common).autoconnect()
    }
}
