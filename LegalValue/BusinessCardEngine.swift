import SwiftUI

// MARK: - 名片渲染引擎主入口
struct CardEngineView: View {
    let card: BusinessCard
    let config: CardTemplate
    var isExporting: Bool = false
    
    var body: some View {
        Group {
            if config.id == "long_vertical_pro" {
                // ✅ 长图名片渲染分发
                if isExporting {
                    TahotaLongVerticalContent(card: card, config: config)
                        .frame(width: 360)
                } else {
                    TahotaLongVerticalView(card: card, config: config)
                }
            } else {
                // ✅ 标准横版名片 (350x210)
                ZStack {
                    renderStandardBackground()
                    
                    // 精英黑金专属金色外边框
                    if config.id == "elite_pro" {
                        RoundedRectangle(cornerRadius: isExporting ? 0 : 16)
                            .stroke(config.themeColor.opacity(0.6), lineWidth: 1.5)
                    }
                    
                    Group {
                        if config.id == "pure_minimal" {
                            minimalLayout
                        } else {
                            eliteLayout
                        }
                    }
                    .padding(22)
                }
                .frame(width: 350, height: 210)
                .clipShape(RoundedRectangle(cornerRadius: isExporting ? 0 : 16))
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
            } else {
                Color.white
            }
            // 深色模版加半透明遮罩确保文字清晰
            if config.mainTextColor == .white {
                Color.black.opacity(0.4)
            }
        }
        .frame(width: 350, height: 210).clipped()
    }
    
    // --- 1. 精英黑金 (视觉增强版) ---
    var eliteLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(card.name).font(.system(size: 32, weight: .bold))
                    Text(card.title).font(.system(size: 16, weight: .bold)).foregroundColor(config.themeColor)
                }
                Spacer()
                LVC_MediaCircle(data: card.avatarData, size: 85, color: config.themeColor)
            }
            
            // 金色渐变分割线
            Rectangle()
                .fill(LinearGradient(colors: [.clear, config.themeColor, .clear], startPoint: .leading, endPoint: .trailing))
                .frame(height: 1.5)
                .padding(.vertical, 12)
            
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    LVC_IconText(icon: "building.2.fill", text: card.lawFirm, size: 12)
                    LVC_IconText(icon: "phone.fill", text: card.phone, size: 11)
                    LVC_IconText(icon: "mappin.and.ellipse", text: card.address, size: 10).opacity(0.8)
                    Text("业务领域: " + card.businessScope).font(.system(size: 9)).foregroundColor(config.themeColor).italic()
                }
                Spacer()
                LVC_MediaSquare(data: card.qrCodeData, size: 62)
            }
        }.foregroundColor(.white).shadow(color: .black.opacity(0.5), radius: 2)
    }
    
    // --- 2. 极简纯白 (字段全回归版) ---
    var minimalLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.lawFirm).font(.system(size: 24, weight: .black))
                    Text(card.name + " | " + card.title).font(.system(size: 15)).foregroundColor(.secondary)
                }
                Spacer()
                // 直接显示 Logo，不再处理透明度
                renderLogo(size: 55)
            }
            Spacer()
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    LVC_IconText(icon: "phone.fill", text: card.phone, size: 11, color: .primary)
                    LVC_IconText(icon: "envelope.fill", text: card.email, size: 10, color: .secondary)
                    LVC_IconText(icon: "location.fill", text: card.address, size: 9, color: .secondary)
                    Text("领域: " + card.businessScope).font(.system(size: 9, weight: .medium)).foregroundColor(.blue)
                }
                Spacer()
                LVC_MediaSquare(data: card.qrCodeData, size: 55)
            }
        }
    }

    @ViewBuilder
    func renderLogo(size: CGFloat) -> some View {
        if let logoData = card.firmLogoData, let uiImage = UIImage(data: logoData) {
            Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fit).frame(width: size, height: size)
        } else if let defaultLogo = UIImage(named: "logo") {
            // ✅ 使用你上传到 Assets 的 logo.png
            Image(uiImage: defaultLogo).resizable().aspectRatio(contentMode: .fit).frame(width: size, height: size)
        }
    }
}

// MARK: - 🏆 长图名片渲染组件

struct TahotaLongVerticalView: View {
    let card: BusinessCard
    let config: CardTemplate
    var body: some View {
        ScrollView(showsIndicators: false) {
            TahotaLongVerticalContent(card: card, config: config)
        }
        .frame(width: 360)
        .background(Color.white)
    }
}

struct TahotaLongVerticalContent: View {
    let card: BusinessCard
    let config: CardTemplate
    private let deepBlue = Color(red: 0, green: 51/255, blue: 102/255)
    
    var body: some View {
        VStack(spacing: 0) {
            // 1. 顶部 Logo (上传或默认)
            Group {
                if let logoData = card.firmLogoData, let uiImage = UIImage(data: logoData) {
                    Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fit).frame(height: 48).padding(.vertical, 25)
                } else if let defaultLogo = UIImage(named: "logo") {
                    Image(uiImage: defaultLogo).resizable().aspectRatio(contentMode: .fit).frame(height: 48).padding(.vertical, 25)
                } else {
                    Spacer().frame(height: 30)
                }
            }
            Divider().background(Color(white: 0.95))
            
            // 2. 个人信息整合卡片
            VStack(spacing: 20) {
                HStack(spacing: 16) {
                    LVC_MediaCircle(data: card.avatarData, size: 85, color: .white).shadow(color: .black.opacity(0.1), radius: 8)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(card.name).font(.system(size: 28, weight: .heavy))
                        Text(card.title).font(.system(size: 16, weight: .bold)).foregroundColor(deepBlue)
                        Text(card.lawFirm).font(.system(size: 14)).foregroundColor(.gray)
                    }
                    Spacer()
                }
                Divider()
                VStack(alignment: .leading, spacing: 12) {
                    LVC_IconText(icon: "phone.fill", text: card.phone, size: 14, color: .primary)
                    LVC_IconText(icon: "envelope.fill", text: card.email, size: 14, color: .primary)
                    LVC_IconText(icon: "mappin.and.ellipse", text: card.address, size: 14, color: .primary)
                }
            }
            .padding(24).background(Color.white).cornerRadius(12).shadow(color: .black.opacity(0.04), radius: 10, y: 5)
            .padding(.horizontal, 16).padding(.top, 25)
            
            // 3. 专业领域
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Image(systemName: "tag.fill").foregroundColor(deepBlue)
                    Text("专业领域").font(.system(size: 17, weight: .bold))
                }
                LVC_FlowLayout(items: card.businessScope.components(separatedBy: ",")) { tag in
                    Text(tag.trimmingCharacters(in: CharacterSet.whitespaces))
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(deepBlue.opacity(0.07)).foregroundColor(deepBlue).cornerRadius(10)
                }
            }.padding(24)
            
            // 4. 律师简介模块
            LVC_StaticSection(title: "律师简介", icon: "person.text.rectangle.fill") {
                VStack(alignment: .leading, spacing: 18) {
                    if let imgData = card.lawyerPhotoData, let uiImg = UIImage(data: imgData) {
                        Image(uiImg: uiImg).resizable().aspectRatio(contentMode: .fill)
                            .frame(height: 220).cornerRadius(12).clipped()
                    }
                    Text(card.bio).font(.system(size: 15)).lineSpacing(7).foregroundColor(.primary.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
                    
                    HStack(spacing: 8) {
                        Image(systemName: "graduationcap.fill").foregroundColor(deepBlue).font(.system(size: 14))
                        Text("教育背景").font(.system(size: 16, weight: .bold)).foregroundColor(deepBlue)
                    }
                    Text(card.education).font(.system(size: 14)).lineSpacing(6).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            
            // 5. 业务精要
            LVC_StaticSection(title: "业务精要", icon: "doc.text.fill") {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("✦ 典型案例").font(.system(size: 15, weight: .bold)).foregroundColor(deepBlue)
                        Text(card.majorCases).font(.system(size: 14)).foregroundColor(.secondary).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("✦ 主要著述").font(.system(size: 15, weight: .bold)).foregroundColor(deepBlue)
                        Text(card.publications).font(.system(size: 14)).foregroundColor(.secondary).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            
            // 6. 律所介绍
            LVC_StaticSection(title: "律所介绍", icon: "building.2.fill") {
                VStack(alignment: .leading, spacing: 18) {
                    if let imgData = card.firmPhotoData, let uiImg = UIImage(data: imgData) {
                        Image(uiImg: uiImg).resizable().aspectRatio(contentMode: .fill)
                            .frame(height: 180).cornerRadius(12).clipped()
                    }
                    Text(card.firmIntro).font(.system(size: 14)).lineSpacing(6).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            
            // 7. 底部二维码
            VStack(spacing: 15) {
                LVC_MediaSquare(data: card.qrCodeData, size: 110).overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.2), lineWidth: 1))
                Text("扫码与我联系").font(.system(size: 12)).foregroundColor(.gray)
                Spacer().frame(height: 60)
            }.padding(.top, 40)
        }
        .background(Color.white)
    }
}

// MARK: - 🛠 内部基础组件库 (带 LVC 前缀)

struct LVC_FlowLayout<Content: View>: View {
    let items: [String]
    let content: (String) -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(items, id: \.self) { item in
                content(item)
            }
        }
    }
}

struct LVC_StaticSection<Content: View>: View {
    let title: String; let icon: String; let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundColor(Color(red: 0, green: 0.2, blue: 0.4)).font(.system(size: 18))
                Text(title).font(.system(size: 18, weight: .bold))
                Spacer()
            }
            .padding(.horizontal, 24).padding(.vertical, 20)
            content().padding(.horizontal, 24).padding(.bottom, 30)
            Divider().padding(.horizontal, 24)
        }
    }
}

struct LVC_IconText: View {
    let icon: String; let text: String; let size: CGFloat; var color: Color = .white
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).font(.system(size: size-1)).frame(width: 16)
            Text(text).font(.system(size: size)).fixedSize(horizontal: false, vertical: true)
        }.foregroundColor(color)
    }
}

struct LVC_MediaCircle: View {
    let data: Data?; let size: CGFloat; let color: Color
    var body: some View {
        Group {
            if let data = data, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
            } else {
                Circle().fill(color.opacity(0.15)).overlay(Image(systemName: "person.fill").foregroundColor(color))
            }
        }.frame(width: size, height: size).clipShape(Circle())
    }
}

struct LVC_MediaSquare: View {
    let data: Data?; let size: CGFloat
    var body: some View {
        Group {
            if let data = data, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
            } else {
                Rectangle().fill(Color.gray.opacity(0.1)).overlay(Image(systemName: "qrcode").foregroundColor(.gray))
            }
        }.frame(width: size, height: size).cornerRadius(8).clipped()
    }
}

// 辅助 UIImage 转换
extension Image {
    init(uiImg: UIImage) {
        self.init(uiImage: uiImg)
    }
}
