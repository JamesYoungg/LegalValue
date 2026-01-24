import SwiftUI

// MARK: - 数据模型
enum WisdomType: String {
    case quote = "名言"
    case movie = "影视"
    case statute = "法条"
    case love = "专属情书"
    
    var icon: String {
        switch self {
        case .quote: return "quote.opening"
        case .movie: return "film"
        case .statute: return "book.closed.fill"
        case .love: return "heart.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .love: return .red.opacity(0.9)
        default: return .white.opacity(0.9)
        }
    }
}

struct WisdomItem: Equatable {
    let id = UUID() // 增加 ID 以便动画识别
    let content: String
    let source: String
    let type: WisdomType
    let specificImage: String?

    init(content: String, source: String, type: WisdomType, specificImage: String? = nil) {
        self.content = content
        self.source = source
        self.type = type
        self.specificImage = specificImage
    }
}

// MARK: - 每日律言组件 (防卡死稳定版)
struct DailyWisdomView: View {
    @State private var currentItem: WisdomItem = WisdomData.getRandom()
    @State private var currentBgImage: String = "wisdom_bg_\(Int.random(in: 1...4))"
    
    // 交互状态
    @State private var isVisible: Bool = true
    @State private var offset: CGSize = .zero
    
    // ✨ [新增] 自动轮播定时器 (每8秒换一次)
    @State private var timer = Timer.publish(every: 8, on: .main, in: .common).autoconnect()
    // 记录是否正在长按或交互（交互时暂停轮播）
    @State private var isInteracting = false
    
    // 字体设置
    let customFontName: String? = nil
    
    var today: (month: String, day: String) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "MMM"
        let m = formatter.string(from: Date()).uppercased()
        let d = Calendar.current.component(.day, from: Date())
        return (m, "\(d)")
    }
    
    var body: some View {
        if isVisible {
            // ✨ [核心修复] 移除了 GeometryReader，改用 ZStack + frame
            ZStack {
                // 1. 背景层
                Image(currentItem.specificImage ?? currentBgImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: 180) // 固定高度
                    .frame(maxWidth: .infinity) // 宽度自动撑满
                    .clipped()
                    .background(Color(hex: "1a1a1a"))
                    .overlay {
                        LinearGradient(
                            colors: [.black.opacity(0.8), .black.opacity(0.2)],
                            startPoint: .bottomLeading,
                            endPoint: .topTrailing
                        )
                    }
                    // 背景切换动画
                    .id("bg_\(currentItem.id)")
                    .transition(.opacity.animation(.easeInOut(duration: 0.5)))
                
                // 2. 内容层
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        // 标签
                        HStack(spacing: 6) {
                            Image(systemName: currentItem.type.icon)
                                .font(.caption2)
                                .foregroundStyle(currentItem.type.color)
                            Text(currentItem.type.rawValue)
                                .font(.system(size: 10, weight: .bold))
                                .tracking(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .foregroundStyle(.white.opacity(0.9))
                        
                        // 正文
                        Text(currentItem.content)
                            .font(getFont(size: 19))
                            .lineSpacing(5)
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.5), radius: 2, x: 0, y: 1)
                            .minimumScaleFactor(0.8)
                            .multilineTextAlignment(.leading)
                            .lineLimit(4)
                            // 文字切换动画
                            .id("txt_\(currentItem.id)")
                            .transition(.push(from: .bottom).combined(with: .opacity))
                        
                        Spacer()
                        
                        // 来源
                        Text(currentItem.source)
                            .font(getFont(size: 12))
                            .italic()
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .id("src_\(currentItem.id)")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    // 右侧：日期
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
            .frame(height: 180)
            .cornerRadius(20)
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.15), lineWidth: 1))
            .shadow(color: .black.opacity(0.15), radius: 15, x: 0, y: 8)
            // 交互手势
            .contextMenu {
                Button {
                    UIPasteboard.general.string = "\(currentItem.content)\n\(currentItem.source)"
                } label: { Label("复制内容", systemImage: "doc.on.doc") }
                
                Button(role: .destructive) {
                    withAnimation { isVisible = false }
                } label: { Label("隐藏卡片", systemImage: "eye.slash") }
            }
            .offset(x: offset.width)
            .opacity(2 - Double(abs(offset.width / 100)))
            .gesture(
                DragGesture()
                    .onChanged { gesture in
                        self.isInteracting = true // 拖拽时暂停轮播
                        self.offset = gesture.translation
                    }
                    .onEnded { gesture in
                        self.isInteracting = false
                        if abs(gesture.translation.width) > 100 {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                self.offset.width = gesture.translation.width > 0 ? 1000 : -1000
                                self.isVisible = false
                            }
                        } else {
                            withAnimation(.spring()) { self.offset = .zero }
                        }
                    }
            )
            .onTapGesture {
                refresh() // 点击手动切换
                resetTimer() // 重置计时
            }
            .onLongPressGesture(minimumDuration: 0.5, pressing: { pressing in
                self.isInteracting = pressing // 长按暂停
            }) { }
            // ✨ 定时接收器
            .onReceive(timer) { _ in
                if !isInteracting {
                    withAnimation(.spring()) {
                        refresh(isAuto: true)
                    }
                }
            }
        }
    }
    
    func getFont(size: CGFloat) -> Font {
        if let name = customFontName { return .custom(name, size: size) }
        else { return .custom("STSong", size: size) }
    }
    
    func refresh(isAuto: Bool = false) {
        if !isAuto {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
        }
        currentItem = WisdomData.getRandom()
        currentBgImage = "wisdom_bg_\(Int.random(in: 1...4))"
    }
    
    func resetTimer() {
        self.timer.upstream.connect().cancel()
        self.timer = Timer.publish(every: 8, on: .main, in: .common).autoconnect()
    }
}

// MARK: - 数据源

struct WisdomData {

    static let list: [WisdomItem] = [

        // 💖 示例：指定特定背景图 (假设 Assets 里有一张叫 wisdom_bg_love 的合照)

        WisdomItem(

            content: "亲爱的范大律师，今天也要在这个复杂的法律世界里，做那道最亮的光。",

            source: "永远支持你的老公",

            type: .love,

            specificImage: "love" // ✨ 强制使用这张图

        ),

        

        WisdomItem(content: "办案辛苦了！无论外面多累，家里的灯永远为你亮着。", source: "爱你的", type: .love, specificImage: "love" ),

        WisdomItem(content: "你守护当事人的正义，我守护你！", source: "头号粉丝", type: .love, specificImage: "love" ),

        

        // ⚖️ 法条与名言 (使用默认随机背景)

        WisdomItem(content: "民事主体从事民事活动，应当遵循诚信原则，秉持诚实，恪守承诺。", source: "民法典 · 第七条", type: .statute, specificImage: "love" ),

        WisdomItem(content: "法律面前人人平等。", source: "宪法 · 第三十三条", type: .statute, specificImage: "love" ),

        // 这条比较长，用来测试自适应缩小效果

        WisdomItem(content: "为了保护民事主体的合法权益，调整民事关系，维护社会和经济秩序，适应中国特色社会主义发展要求，弘扬社会主义核心价值观，根据宪法，制定本法。", source: "民法典 · 第一条", type: .statute, specificImage: "love" ),

        

        WisdomItem(content: "法律不仅仅是规则，它是文明社会的基石。", source: "霍姆斯大法官", type: .quote, specificImage: "love" ),

        WisdomItem(content: "迟来的正义非正义。", source: "法学格言", type: .quote, specificImage: "love" ),

        WisdomItem(content: "所谓正义，就是把应该给的东西给该给的人。", source: "李狗嗨 Legal High", type: .movie, specificImage: "love" )

    ]
    
    static func getRandom() -> WisdomItem { list.randomElement()! }
}
