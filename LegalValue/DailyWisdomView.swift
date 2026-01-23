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

struct WisdomItem {
    let content: String
    let source: String
    let type: WisdomType
    // ✨ [修复] 去掉了声明时的默认值，改为在 init 中处理
    let specificImage: String?

    // ✨ [修复] 显式添加 init 方法，确保 specificImage 可以被传入，且默认为 nil
    init(content: String, source: String, type: WisdomType, specificImage: String? = nil) {
        self.content = content
        self.source = source
        self.type = type
        self.specificImage = specificImage
    }
}

// MARK: - 每日律言组件 (完美适配版)
struct DailyWisdomView: View {
    @State private var currentItem: WisdomItem = WisdomData.getRandom()
    // 随机背景图池 (请确保 Assets 中有这些图片: wisdom_bg_1 ~ wisdom_bg_4)
    @State private var currentBgImage: String = "wisdom_bg_\(Int.random(in: 1...4))"
    
    // 交互状态
    @State private var isVisible: Bool = true
    @State private var offset: CGSize = .zero
    
    // ✨ 自定义字体 (如导入了字体文件，填入 PostScript Name，否则用宋体)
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
            GeometryReader { geo in
                ZStack {
                    // 1. 背景层
                    Image(currentItem.specificImage ?? currentBgImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: 180)
                        .clipped()
                        .background(Color(hex: "1a1a1a")) // 兜底深色
                        .overlay {
                            LinearGradient(
                                colors: [.black.opacity(0.8), .black.opacity(0.2)],
                                startPoint: .bottomLeading,
                                endPoint: .topTrailing
                            )
                        }
                    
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
                            
                            // ✨ 正文 (自适应大小)
                            Text(currentItem.content)
                                .font(getFont(size: 19))
                                .lineSpacing(5)
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.5), radius: 2, x: 0, y: 1)
                                // 关键修改：允许缩放，最小缩到 50%
                                .minimumScaleFactor(0.5)
                                .multilineTextAlignment(.leading)
                                // 限制行数，防止把下面顶出去
                                .lineLimit(4)
                            
                            Spacer()
                            
                            // ✨ 来源 (已移除任何装饰线)
                            Text(currentItem.source)
                                .font(getFont(size: 12))
                                .italic()
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(maxWidth: .infinity, alignment: .trailing) // 靠右对齐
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
            }
            .frame(height: 180)
            .cornerRadius(20)
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(.white.opacity(0.15), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.15), radius: 15, x: 0, y: 8)
            .contextMenu {
                Button {
                    UIPasteboard.general.string = "\(currentItem.content)\n\(currentItem.source)"
                } label: { Label("复制内容", systemImage: "doc.on.doc") }
                
                Button { refresh() } label: { Label("换一句", systemImage: "arrow.triangle.2.circlepath") }
                
                Button(role: .destructive) {
                    withAnimation { isVisible = false }
                } label: { Label("隐藏卡片", systemImage: "eye.slash") }
            }
            // 滑动消失手势
            .offset(x: offset.width)
            .opacity(2 - Double(abs(offset.width / 100)))
            .gesture(
                DragGesture()
                    .onChanged { gesture in self.offset = gesture.translation }
                    .onEnded { gesture in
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
            .transition(.asymmetric(insertion: .identity, removal: .move(edge: .leading).combined(with: .opacity)))
            .onTapGesture { refresh() }
        }
    }
    
    func getFont(size: CGFloat) -> Font {
        if let name = customFontName {
            return .custom(name, size: size)
        } else {
            return .custom("STSong", size: size)
        }
    }
    
    func refresh() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        withAnimation(.spring()) {
            currentItem = WisdomData.getRandom()
            // 随机切图，但如果 currentItem 有指定 specificImage，View 层会自动优先使用 specificImage
            currentBgImage = "wisdom_bg_\(Int.random(in: 1...4))"
        }
    }
}

// MARK: - 数据源
struct WisdomData {
    static let list: [WisdomItem] = [
        // 💖 示例：指定特定背景图 (假设 Assets 里有一张叫 wisdom_bg_love 的合照)
        WisdomItem(
            content: "亲爱的陈大律师，今天也要在这个复杂的法律世界里，做那道最亮的光。",
            source: "永远支持你的老公",
            type: .love,
            specificImage: "love" // ✨ 强制使用这张图
        ),
        
        WisdomItem(content: "办案辛苦了！无论外面多累，家里的灯永远为你亮着。", source: "爱你的", type: .love, specificImage: "love" ),
        WisdomItem(content: "你守护当事人的正义，我守护你的发际线（划掉）...守护你的开心！", source: "头号粉丝", type: .love, specificImage: "love" ),
        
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

#Preview {
    VStack {
        DailyWisdomView()
            .padding()
        Spacer()
    }
    .background(Color(uiColor: .systemGroupedBackground))
}
