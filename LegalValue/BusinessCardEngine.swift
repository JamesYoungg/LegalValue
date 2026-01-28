import SwiftUI

struct CardEngineView: View {
    let card: BusinessCard
    let config: CardTemplate
    var isExporting: Bool = false
    
    @State private var goldFlow: Double = 0.0
    
    var body: some View {
        ZStack {
            renderBackground()
            
            // 鎏金动画
            if config.id == "premium_gold" {
                GildedLoopView(progress: goldFlow)
                    .onAppear {
                        withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) {
                            goldFlow = 1.0
                        }
                    }
            }
            
            Group {
                switch config.id {
                case "visual_vanguard": visualVanguardLayout
                case "pure_minimal": pureMinimalLayout
                case "premium_gold": premiumGoldLayout
                case "test_mode": testModeLayout
                default: eliteProLayout
                }
            }
            .padding(20)
        }
        .frame(width: 350, height: 210)
        .clipShape(RoundedRectangle(cornerRadius: isExporting ? 0 : 16))
    }
    
    @ViewBuilder
    func renderBackground() -> some View {
        ZStack {
            if let bgData = card.fetchCurrentBgData(), let uiImage = UIImage(data: bgData) {
                Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
            } else if let bgName = config.defaultBg {
                Image(bgName).resizable().aspectRatio(contentMode: .fill)
            } else if config.id == "premium_gold" {
                Color(red: 0.02, green: 0.02, blue: 0.04)
            } else {
                Color.white
            }
            
            if config.mainTextColor == .white {
                Color.black.opacity(0.4) // 确保深色模版文字清晰
            }
        }
        .frame(width: 350, height: 210).clipped()
    }
    
    // --- 模版：精英黑金 (全字段+图标) ---
    var eliteProLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.name).font(.system(size: 28, weight: .bold))
                    Text(card.title).font(.system(size: 15, weight: .semibold)).foregroundColor(config.themeColor)
                }
                Spacer()
                CardMediaCircle(data: card.avatarData, size: 70, color: config.themeColor)
            }
            Spacer()
            Rectangle().fill(config.themeColor.opacity(0.8)).frame(height: 1)
            Spacer()
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    IconText(icon: "building.2.fill", text: card.lawFirm, size: 12)
                    IconText(icon: "phone.fill", text: card.phone, size: 11)
                    IconText(icon: "mappin.and.ellipse", text: card.address, size: 9).opacity(0.8)
                    Text("业务范围: \(card.businessScope)").font(.system(size: 9)).foregroundColor(config.themeColor).italic().padding(.top, 2)
                }
                Spacer()
                CardMediaSquare(data: card.qrCodeData, size: 50)
            }
        }
        .foregroundColor(.white).shadow(color: .black, radius: 1)
    }
    
    // --- 模版：视觉先锋 (两翼对称，绝不出格) ---
    var visualVanguardLayout: some View {
        VStack(spacing: 8) {
            VStack(spacing: 2) {
                Text(card.name).font(.system(size: 26, weight: .heavy)).tracking(4)
                Text(card.title).font(.system(size: 13, weight: .bold)).foregroundColor(config.themeColor)
            }
            
            Spacer()
            
            HStack(alignment: .center, spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    IconText(icon: "phone.fill", text: card.phone, size: 10)
                    IconText(icon: "building.2.fill", text: card.lawFirm, size: 10)
                }
                .frame(width: 95, alignment: .leading)
                
                Spacer()
                CardMediaCircle(data: card.avatarData, size: 85, color: .white).shadow(radius: 10)
                Spacer()
                
                VStack(alignment: .trailing, spacing: 6) {
                    Text("业务范围").font(.system(size: 8, weight: .bold)).foregroundColor(config.themeColor)
                    Text(card.businessScope).font(.system(size: 9)).multilineTextAlignment(.trailing)
                }
                .frame(width: 95, alignment: .trailing)
            }
            
            Spacer()
            IconText(icon: "location.fill", text: card.address, size: 9).opacity(0.7)
        }
        .foregroundColor(.white).shadow(color: .black.opacity(0.5), radius: 2)
    }
    
    // --- 模版：极简纯白 (无头像，Logo贴合) ---
    var pureMinimalLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.lawFirm).font(.system(size: 24, weight: .black)).tracking(-1)
                    Text(card.name + " | " + card.title).font(.system(size: 14)).foregroundColor(.secondary)
                }
                Spacer()
                if let logoData = card.firmLogoData, let uiImage = UIImage(data: logoData) {
                    Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fit)
                        .frame(width: 55, height: 55).grayscale(1.0).opacity(0.6)
                }
            }
            Spacer().frame(height: 30)
            Rectangle().fill(Color.gray.opacity(0.15)).frame(height: 1)
            Spacer()
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    IconText(icon: "briefcase.fill", text: card.businessScope, size: 10, color: .secondary)
                    IconText(icon: "phone.fill", text: card.phone, size: 11, color: .primary)
                    IconText(icon: "mappin.circle.fill", text: card.address, size: 10, color: .secondary)
                }
                Spacer()
                CardMediaSquare(data: card.qrCodeData, size: 60)
            }
        }
    }
    
    // --- 模版：尊享鎏金 (高级感，全文字带图标) ---
    var premiumGoldLayout: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.name).font(.system(size: 34, weight: .bold, design: .serif))
                    Text(card.title).font(.system(size: 16)).foregroundColor(config.themeColor).tracking(5)
                }
                Spacer()
                CardMediaCircle(data: card.avatarData, size: 70, color: config.themeColor)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                IconText(icon: "building.2.fill", text: card.lawFirm, size: 14)
                IconText(icon: "mappin.and.ellipse", text: card.address, size: 10).opacity(0.7)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        IconText(icon: "phone.circle.fill", text: card.phone, size: 12)
                        IconText(icon: "briefcase.fill", text: card.businessScope, size: 10, color: config.themeColor)
                    }
                    Spacer()
                    CardMediaSquare(data: card.qrCodeData, size: 45)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(config.themeColor.opacity(0.3), lineWidth: 1))
                }
            }
        }
        .foregroundColor(.white).shadow(color: .black.opacity(0.8), radius: 2)
    }
    
    // --- 模版：测试模版 (仅3字段) ---
    var testModeLayout: some View {
        VStack(spacing: 20) {
            Text(card.name).font(.system(size: 40, weight: .bold))
            Text(card.title).font(.title2).foregroundColor(.blue)
            Divider()
            Text(card.lawFirm).font(.headline)
        }
        .foregroundColor(.primary)
    }
}

// MARK: - 渲染辅助组件

struct IconText: View {
    let icon: String; let text: String; let size: CGFloat; var color: Color = .white
    var body: some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: icon).font(.system(size: size - 1))
            Text(text).font(.system(size: size))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
        }.foregroundColor(color)
    }
}

struct GildedLoopView: View {
    var progress: Double
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [.clear, .white.opacity(0.4), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .rotationEffect(.degrees(30))
                    .offset(x: -geo.size.width + (progress * geo.size.width * 3))
                
                RoundedRectangle(cornerRadius: 16)
                    .stroke(LinearGradient(colors: [Color(red: 0.8, green: 0.6, blue: 0.2), .white, Color(red: 0.8, green: 0.6, blue: 0.2)], startPoint: .leading, endPoint: .trailing), lineWidth: 1.5)
                    .opacity(0.25)
            }
        }
    }
}

struct CardMediaCircle: View {
    let data: Data?; let size: CGFloat; let color: Color
    var body: some View {
        Group {
            if let data = data, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
            } else {
                Circle().fill(color.opacity(0.1)).overlay(Image(systemName: "person.fill").foregroundColor(color))
            }
        }.frame(width: size, height: size).clipShape(Circle()).overlay(Circle().stroke(color.opacity(0.5), lineWidth: 1.5)).clipped()
    }
}

struct CardMediaSquare: View {
    let data: Data?; let size: CGFloat
    var body: some View {
        Group {
            if let data = data, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
            } else {
                Rectangle().fill(Color.white.opacity(0.9)).overlay(Image(systemName: "qrcode").foregroundColor(.gray))
            }
        }.frame(width: size, height: size).cornerRadius(8).clipped()
    }
}
