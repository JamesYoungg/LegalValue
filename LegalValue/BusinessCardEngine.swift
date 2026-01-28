import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

struct CardEngineView: View {
    let card: BusinessCard
    let config: CardTemplate
    var isExporting: Bool = false
    
    var body: some View {
        ZStack {
            // 1. 背景层
            renderBackground()
            
            // 2. 内容层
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
    
    @ViewBuilder
    func renderBackground() -> some View {
        ZStack {
            if let bgData = card.fetchCurrentBgData(), let uiImage = UIImage(data: bgData) {
                Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
            } else if let bgName = config.defaultBg {
                Image(bgName).resizable().aspectRatio(contentMode: .fill)
            } else {
                Color.white
            }
            
            // 深色遮罩增强文字对比
            if config.mainTextColor == .white {
                Color.black.opacity(0.35)
            }
        }
        .frame(width: 350, height: 210).clipped()
    }
    
    // --- 1. 精英黑金 (已去除律所 Logo) ---
    var eliteLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(card.name).font(.system(size: 32, weight: .bold))
                    Text(card.title).font(.system(size: 16, weight: .semibold)).foregroundColor(config.themeColor)
                }
                Spacer()
                CardMediaCircle(data: card.avatarData, size: 75, color: config.themeColor)
            }
            Spacer()
            Rectangle().fill(config.themeColor.opacity(0.8)).frame(height: 1.5)
            Spacer()
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    IconText(icon: "building.2.fill", text: card.lawFirm, size: 13)
                    IconText(icon: "phone.fill", text: card.phone, size: 12)
                    IconText(icon: "mappin.and.ellipse", text: card.address, size: 10).opacity(0.8)
                    IconText(icon: "sparkles", text: card.businessScope, size: 10, color: config.themeColor).padding(.top, 2)
                }
                Spacer()
                CardMediaSquare(data: card.qrCodeData, size: 55)
            }
        }
        .foregroundColor(.white).shadow(color: .black.opacity(0.8), radius: 2)
    }
    
    // --- 2. 极简纯白 (保留 Logo 支持) ---
    var minimalLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(card.lawFirm).font(.system(size: 26, weight: .black)).tracking(-1)
                Spacer()
                // 极简版保留律所 Logo，支持原色显示
                if let logo = card.firmLogoData, let uiImage = UIImage(data: logo) {
                    Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fit)
                        .frame(width: 60, height: 60)
                }
            }
            Text(card.name + " | " + card.title).font(.system(size: 15)).foregroundColor(.secondary).padding(.top, 4)
            
            Spacer().frame(height: 35)
            Rectangle().fill(Color.gray.opacity(0.15)).frame(height: 1)
            Spacer()
            
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    IconText(icon: "briefcase.fill", text: card.businessScope, size: 11, color: .secondary)
                    IconText(icon: "phone.fill", text: card.phone, size: 12, color: .primary)
                    IconText(icon: "location.fill", text: card.address, size: 10, color: .secondary)
                }
                Spacer()
                CardMediaSquare(data: card.qrCodeData, size: 65)
            }
        }
    }
}

// MARK: - 辅助组件与专业抠图算法
extension UIImage {
    func removingWhiteBackground() -> UIImage? {
        guard let ciImage = CIImage(image: self) else { return nil }
        let grayFilter = CIFilter.colorMonochrome()
        grayFilter.inputImage = ciImage
        grayFilter.color = CIColor(red: 1, green: 1, blue: 1)
        grayFilter.intensity = 1.0
        guard let grayImage = grayFilter.outputImage else { return nil }
        
        let invertFilter = CIFilter.colorInvert()
        invertFilter.inputImage = grayImage
        guard let invertedGrayscale = invertFilter.outputImage else { return nil }
        
        let contrastFilter = CIFilter.colorControls()
        contrastFilter.inputImage = invertedGrayscale
        contrastFilter.contrast = 4.0
        contrastFilter.brightness = -1.5
        guard let highContrastMask = contrastFilter.outputImage else { return nil }

        let maskToAlphaFilter = CIFilter.maskToAlpha()
        maskToAlphaFilter.inputImage = highContrastMask
        guard let alphaMask = maskToAlphaFilter.outputImage else { return nil }

        let blendFilter = CIFilter.blendWithAlphaMask()
        blendFilter.inputImage = ciImage
        blendFilter.maskImage = alphaMask
        blendFilter.backgroundImage = CIImage(color: CIColor.clear)
        
        guard let outputImage = blendFilter.outputImage else { return nil }
        let context = CIContext(options: nil)
        guard let cgImage = context.createCGImage(outputImage, from: outputImage.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: self.scale, orientation: self.imageOrientation)
    }
}

struct IconText: View {
    let icon: String; let text: String; let size: CGFloat; var color: Color = .white
    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: icon).font(.system(size: size - 0.5))
            Text(text).font(.system(size: size)).fixedSize(horizontal: false, vertical: true)
        }.foregroundColor(color)
    }
}

struct CardMediaCircle: View {
    let data: Data?; let size: CGFloat; let color: Color
    var body: some View {
        Group {
            if let data = data, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
            } else {
                Circle().fill(color.opacity(0.15)).overlay(Image(systemName: "person.fill").foregroundColor(color))
            }
        }.frame(width: size, height: size).clipShape(Circle()).overlay(Circle().stroke(color.opacity(0.5), lineWidth: 1.5))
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
