import SwiftUI

// MARK: - 名片渲染引擎主入口
struct CardEngineView: View {
    let card: BusinessCard
    let config: CardTemplate
    var isExporting: Bool = false
    
    // ✅ 拟真金属烫金渐变 (全项目通用)
    private let goldFoilGradient = LinearGradient(
        colors: [
            Color(red: 0.7, green: 0.5, blue: 0.2),
            Color(red: 0.95, green: 0.85, blue: 0.5),
            Color(red: 0.7, green: 0.5, blue: 0.2)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    var body: some View {
        Group {
            // 长图逻辑 (帝王黑 / 清雅白)
            if config.id == "long_vertical_pro" || config.id == "light_long_vertical" {
                if isExporting {
                    TahotaLongVerticalContent(card: card, config: config)
                        .padding(.vertical, 30)
                        .frame(width: 360)
                        .background(longCardBackground) // 强制带上背景导出
                } else {
                    TahotaLongVerticalView(card: card, config: config)
                }
            } else {
                // 横版名片逻辑
                ZStack {
                    renderStandardBackground()
                    if config.id == "elite_pro" {
                        RoundedRectangle(cornerRadius: isExporting ? 0 : 16)
                            .stroke(goldFoilGradient, lineWidth: 2)
                    }
                    Group {
                        if config.id == "pure_minimal" { minimalLayout }
                        else { eliteLayout }
                    }.padding(22)
                }
                .frame(width: 350, height: 210)
                .clipShape(RoundedRectangle(cornerRadius: isExporting ? 0 : 16))
            }
        }
    }
    
    // ✅ 长图专用的背景逻辑封装 (导出用)
    private var longCardBackground: some View {
        ZStack {
            if config.id == "light_long_vertical" {
                // 浅色模式：优先用 selectedLongLightBg
                if let bgName = card.selectedLongLightBg, let uiImage = UIImage(named: bgName) {
                    Rectangle().fill(ImagePaint(image: Image(uiImage: uiImage), scale: 1.0))
                } else if let bgImage = UIImage(named: "light_card_bg") {
                    Rectangle().fill(ImagePaint(image: Image(uiImage: bgImage), scale: 1.0))
                } else {
                    Color(red: 0.97, green: 0.97, blue: 0.98)
                }
            } else {
                // 深色模式：优先用 selectedLongDarkBg
                if let bgName = card.selectedLongDarkBg, let uiImage = UIImage(named: bgName) {
                    Rectangle().fill(ImagePaint(image: Image(uiImage: uiImage), scale: 1.0))
                } else if let bgImage = UIImage(named: "long_card_bg") {
                    Rectangle().fill(ImagePaint(image: Image(uiImage: bgImage), scale: 0.5)) // 默认背景缩放
                } else { Color.black }
                Color.black.opacity(0.4)
            }
        }
    }
    
    @ViewBuilder
    private func renderStandardBackground() -> some View {
        ZStack {
            if let bgData = card.fetchCurrentBgData(), let uiImage = UIImage(data: bgData) {
                Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
            } else if let bgName = config.defaultBg {
                Image(bgName).resizable().aspectRatio(contentMode: .fill)
            } else { Color.white }
            if config.mainTextColor == .white { Color.black.opacity(0.4) }
        }.frame(width: 350, height: 210).clipped()
    }
    
    // --- 1. 精英黑金 (横版) ---
    var eliteLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(card.name).font(.system(size: 34, weight: .heavy)).foregroundColor(config.themeColor).tracking(1)
                    HStack(spacing: 0) {
                        Text(card.lawFirm).font(.system(size: 13, weight: .bold)).foregroundColor(.white).lineLimit(1)
                        Rectangle().fill(goldFoilGradient).frame(width: 1.2, height: 14).padding(.horizontal, 10)
                        Text(card.title).font(.system(size: 13, weight: .bold)).foregroundColor(.white).fixedSize(horizontal: true, vertical: false)
                    }
                }
                Spacer()
                LVC_MediaCircle(data: card.avatarData, size: 82, color: config.themeColor)
                    .overlay(Circle().stroke(goldFoilGradient, lineWidth: 1.5))
            }
            Rectangle().fill(goldFoilGradient).frame(height: 1.2).padding(.vertical, 12)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    LVC_IconText(icon: "phone.fill", text: card.phone, size: 11, color: config.themeColor)
                    LVC_IconText(icon: "mappin.and.ellipse", text: card.address, size: 9, color: config.themeColor.opacity(0.8))
                    Text("领域: " + card.businessScope).font(.system(size: 9)).foregroundColor(.white).italic()
                }
                Spacer()
                LVC_MediaSquare(data: card.qrCodeData, size: 55).overlay(RoundedRectangle(cornerRadius: 8).stroke(goldFoilGradient, lineWidth: 1.2))
            }
        }.shadow(color: .black.opacity(0.5), radius: 2)
    }
    
    // --- 2. 极简纯白 ---
    var minimalLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.lawFirm).font(.system(size: 24, weight: .black)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(card.name + " | " + card.title).font(.system(size: 15)).foregroundColor(.secondary).lineLimit(1)
                }
                Spacer()
                renderLogoInside(height: 38)
            }
            Spacer()
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    LVC_IconText(icon: "phone.fill", text: card.phone, size: 11, color: .primary)
                    LVC_IconText(icon: "location.fill", text: card.address, size: 9, color: .secondary)
                    Text("领域: " + card.businessScope).font(.system(size: 9, weight: .medium)).foregroundColor(.blue)
                }
                Spacer()
                LVC_MediaSquare(data: card.qrCodeData, size: 55)
            }
        }
    } // Added missing closing brace for minimalLayout


    @ViewBuilder
    func renderLogoInside(height: CGFloat) -> some View {
        if let logoData = card.firmLogoData, let uiImage = UIImage(data: logoData) {
            Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fit).frame(height: height)
        } else if let defaultLogo = UIImage(named: "logo") {
            Image(uiImage: defaultLogo).resizable().aspectRatio(contentMode: .fit).frame(height: height)
        }
    }
}

// MARK: - 🏆 长图名片视图容器 (屏幕预览用)

struct TahotaLongVerticalView: View {
    let card: BusinessCard; let config: CardTemplate
    var body: some View {
        ScrollView(showsIndicators: false) {
            TahotaLongVerticalContent(card: card, config: config).padding(.vertical, 30)
        }
        .frame(width: 360)
        .background(
            ZStack {
                if config.id == "light_long_vertical" {
                    // 浅色模式逻辑
                    if let bgName = card.selectedLongLightBg, let uiImage = UIImage(named: bgName) {
                        Rectangle().fill(ImagePaint(image: Image(uiImage: uiImage), scale: 1.0))
                    } else if let bgImage = UIImage(named: "light_card_bg") {
                        Rectangle().fill(ImagePaint(image: Image(uiImage: bgImage), scale: 1.0))
                    } else {
                        Color(red: 0.97, green: 0.97, blue: 0.98)
                    }
                } else {
                    // 深色模式逻辑
                    if let bgName = card.selectedLongDarkBg, let uiImage = UIImage(named: bgName) {
                        Rectangle().fill(ImagePaint(image: Image(uiImage: uiImage), scale: 1.0))
                    } else if let bgImage = UIImage(named: "long_card_bg") {
                        Rectangle().fill(ImagePaint(image: Image(uiImage: bgImage), scale: 0.5)) // 默认图保持原样
                    } else { Color.black }
                    Color.black.opacity(0.4)
                }
            }.edgesIgnoringSafeArea(.all)
        )
    }
}

// MARK: - 长图内容组件 (核心排版)

struct TahotaLongVerticalContent: View {
    let card: BusinessCard; let config: CardTemplate
    
    private var isLight: Bool { config.id == "light_long_vertical" }
    
    // 动态字体颜色
    private var primaryText: Color { isLight ? .black.opacity(0.9) : .white }
    private var secondaryText: Color { isLight ? .black.opacity(0.7) : .white.opacity(0.8) }
    private var tertiaryText: Color { isLight ? .black.opacity(0.6) : .white.opacity(0.7) }
    
    // 动态主题金
    private var themeGold: Color {
        isLight ? Color(red: 0.75, green: 0.6, blue: 0.2) : Color(red: 0.85, green: 0.7, blue: 0.3)
    }
    
    var body: some View {
        VStack(spacing: 18) {
            // 1. Logo
            LVC_ModuleCard(isLight: isLight) {
                HStack { Spacer(); renderLogoInside(height: 45); Spacer() }
                    .padding(.vertical, 8)
            }

            // 2. 核心资料
            LVC_ModuleCard(isLight: isLight) {
                VStack(spacing: 20) {
                    HStack(spacing: 16) {
                        LVC_MediaCircle(data: card.avatarData, size: 85, color: themeGold)
                            .shadow(color: .black.opacity(0.2), radius: 8)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(card.name).font(.system(size: 28, weight: .heavy)).foregroundColor(primaryText)
                            Text(card.title).font(.system(size: 16, weight: .bold)).foregroundColor(themeGold)
                            Text(card.lawFirm).font(.system(size: 14)).foregroundColor(secondaryText)
                        }
                        Spacer()
                    }
                    Divider().background(themeGold.opacity(0.3))
                    VStack(alignment: .leading, spacing: 14) {
                        LVC_IconText(icon: "phone.fill", text: card.phone, size: 14, color: isLight ? .black : .white)
                        LVC_IconText(icon: "envelope.fill", text: card.email, size: 14, color: isLight ? .black : .white)
                        LVC_IconText(icon: "mappin.and.ellipse", text: card.address, size: 14, color: secondaryText)
                    }
                }
            }
            
            // 3. 专业领域
            LVC_ModuleCard(isLight: isLight) {
                VStack(alignment: .leading, spacing: 15) {
                    HStack {
                        Image(systemName: "tag.fill").foregroundColor(themeGold)
                        Text("专业领域").font(.system(size: 17, weight: .bold)).foregroundColor(primaryText)
                    }
                    LVC_TagFlowLayout(tags: card.businessScope.components(separatedBy: ","), color: themeGold)
                }
            }
            
            // 4. 律师简介
            LVC_ModuleCard(isLight: isLight) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Image(systemName: "person.text.rectangle.fill").foregroundColor(themeGold)
                        Text("律师简介").font(.system(size: 17, weight: .bold)).foregroundColor(primaryText)
                    }
                    if let imgData = card.lawyerPhotoData, let uiImage = UIImage(data: imgData) {
                        Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 284, height: 400).clipShape(RoundedRectangle(cornerRadius: 8)).clipped()
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(themeGold.opacity(0.4), lineWidth: 0.5))
                    }
                    Text(card.bio).font(.system(size: 15)).lineSpacing(7).foregroundColor(tertiaryText).fixedSize(horizontal: false, vertical: true)
                }
            }

            // 5. 业务精要
            LVC_ModuleCard(isLight: isLight) {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Image(systemName: "doc.text.fill").foregroundColor(themeGold)
                        Text("业务精要").font(.system(size: 17, weight: .bold)).foregroundColor(primaryText)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("✦ 典型案例").font(.system(size: 15, weight: .bold)).foregroundColor(themeGold)
                        Text(card.majorCases).font(.system(size: 14)).foregroundColor(tertiaryText).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("✦ 主要著述").font(.system(size: 15, weight: .bold)).foregroundColor(themeGold)
                        Text(card.publications).font(.system(size: 14)).foregroundColor(tertiaryText).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // 6. 律所介绍
            LVC_ModuleCard(isLight: isLight) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Image(systemName: "building.2.fill").foregroundColor(themeGold)
                        Text("律所介绍").font(.system(size: 17, weight: .bold)).foregroundColor(primaryText)
                    }
                    if let imgData = card.firmPhotoData, let uiImage = UIImage(data: imgData) {
                        Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 284, height: 180).clipShape(RoundedRectangle(cornerRadius: 8)).clipped()
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(themeGold.opacity(0.4), lineWidth: 0.5))
                    }
                    Text(card.firmIntro).font(.system(size: 14)).lineSpacing(6).foregroundColor(tertiaryText).fixedSize(horizontal: false, vertical: true)
                }
            }
            
            // 7. 二维码
            LVC_ModuleCard(isLight: isLight) {
                VStack(spacing: 15) {
                    HStack {
                        Spacer()
                        LVC_MediaSquare(data: card.qrCodeData, size: 100)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(themeGold.opacity(0.6), lineWidth: 1))
                        Spacer()
                    }
                    HStack {
                        Spacer()
                        Text("扫码与我联系").font(.system(size: 12)).foregroundColor(themeGold.opacity(0.8))
                        Spacer()
                    }
                }.padding(.vertical, 5)
            }
        }.padding(.horizontal, 16)
    }

    @ViewBuilder func renderLogoInside(height: CGFloat) -> some View {
        if let logoData = card.firmLogoData, let uiImage = UIImage(data: logoData) {
            Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fit).frame(height: height)
        } else {
            Image("logo").resizable().aspectRatio(contentMode: .fit).frame(height: height)
        }
    }
}

// MARK: - 🏷 标签流 (Helpers)
struct LVC_TagFlowLayout: View {
    let tags: [String]; var color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            let cleanTags = tags.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            GeometryReader { geometry in
                ZStack(alignment: .topLeading) {
                    var width = CGFloat.zero; var height = CGFloat.zero
                    ForEach(cleanTags, id: \.self) { tag in
                        Text(tag).font(.system(size: 12, weight: .semibold)).padding(.horizontal, 12).padding(.vertical, 7).background(color.opacity(0.1)).foregroundColor(color).cornerRadius(8)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(0.4), lineWidth: 0.5))
                            .alignmentGuide(.leading) { d in
                                if (abs(width - d.width) > geometry.size.width) { width = 0; height -= d.height + 10 }
                                let result = width
                                if tag == cleanTags.last { width = 0 } else { width -= d.width + 10 }
                                return result
                            }
                            .alignmentGuide(.top) { _ in let result = height; if tag == cleanTags.last { height = 0 }; return result }
                    }
                }
            }.frame(minHeight: 110)
        }
    }
}

// MARK: - 🛠 内部高阶组件库

struct LVC_ModuleCard<Content: View>: View {
    var isLight: Bool = false
    let content: () -> Content
    
    private let goldFoilGradient = LinearGradient(colors: [Color(red: 0.7, green: 0.5, blue: 0.2), Color(red: 0.95, green: 0.85, blue: 0.5), Color(red: 0.7, green: 0.5, blue: 0.2)], startPoint: .topLeading, endPoint: .bottomTrailing)
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(22)
            .frame(width: 328)
            // ✅ 浅色模式下使用 65% 透明度的白色，让背景图透出来
            .background(isLight ? Color.white.opacity(0.65) : Color.white.opacity(0.03))
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(goldFoilGradient, lineWidth: isLight ? 0.5 : 1))
            .shadow(
                color: isLight ? Color.black.opacity(0.08) : Color(red: 0.9, green: 0.7, blue: 0.2).opacity(0.1),
                radius: 8, y: 4
            )
    }
}

struct LVC_IconText: View {
    let icon: String; let text: String; let size: CGFloat; var color: Color = .white
    var body: some View { HStack(alignment: .top, spacing: 8) { Image(systemName: icon).font(.system(size: size-1)).frame(width: 16).foregroundColor(color); Text(text).font(.system(size: size)).foregroundColor(color).fixedSize(horizontal: false, vertical: true) } }
}

struct LVC_MediaCircle: View {
    let data: Data?; let size: CGFloat; let color: Color
    var body: some View { Group { if let data = data, let uiImage = UIImage(data: data) { Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill) } else { Circle().fill(color.opacity(0.15)).overlay(Image(systemName: "person.fill").foregroundColor(color)) } }.frame(width: size, height: size).clipShape(Circle()) }
}

struct LVC_MediaSquare: View {
    let data: Data?; let size: CGFloat
    var body: some View { Group { if let data = data, let uiImage = UIImage(data: data) { Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill) } else { Rectangle().fill(Color.white.opacity(0.1)).overlay(Image(systemName: "qrcode").foregroundColor(.white.opacity(0.5))) } }.frame(width: size, height: size).cornerRadius(8).clipped() }
}
