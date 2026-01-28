import SwiftUI
import SwiftData

struct CardFrontView: View {
    let card: BusinessCard
    let profile: UserProfile
    var isPreview: Bool = false
    
    var body: some View {
        ZStack {
            backgroundView
            
            switch card.templateType {
            case .classicHorizontal:
                classicHorizontalLayout
            case .artisticVertical:
                artisticVerticalLayout
            case .gildedDynamic:
                gildedDynamicLayout
            }
        }
        .frame(width: card.templateType == .artisticVertical ? 320 : 350,
               height: card.templateType == .artisticVertical ? 500 : 200)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(radius: isPreview ? 2 : 10)
    }
    
    @ViewBuilder
    var backgroundView: some View {
        if let data = card.customBgData, let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage).resizable().aspectRatio(contentMode: .fill)
        } else if let bgName = card.systemBgName {
            Image(bgName).resizable().aspectRatio(contentMode: .fill)
        } else {
            Color(card.templateType == .gildedDynamic ? .black : .white)
        }
    }
    
    var classicHorizontalLayout: some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(card.nameOverride ?? (profile.name.isEmpty ? "未设置姓名" : profile.name)).font(.title2).bold()
                Text(card.titleOverride ?? profile.title).font(.caption).foregroundColor(.secondary)
                Spacer()
                Group {
                    Label(profile.phone, systemImage: "phone.fill")
                    Label(profile.lawFirm, systemImage: "building.2.fill")
                }.font(.system(size: 10))
            }
            Spacer()
            if let qr = profile.qrCodeData, let uiqr = UIImage(data: qr) {
                Image(uiImage: uiqr).resizable().frame(width: 50, height: 50)
            }
        }
        .padding()
        .background(Color.white.opacity(0.8))
    }
    
    var artisticVerticalLayout: some View {
        VStack(spacing: 20) {
            if let avatar = profile.avatarData, let uiAvatar = UIImage(data: avatar) {
                Image(uiImage: uiAvatar).resizable().aspectRatio(contentMode: .fill)
                    .frame(height: 300).clipped()
            } else {
                Rectangle().fill(Color.gray.opacity(0.3)).frame(height: 300)
                    .overlay(Image(systemName: "person.fill").font(.largeTitle))
            }
            VStack(spacing: 8) {
                Text(profile.name.isEmpty ? "姓名" : profile.name).font(.title).bold()
                Text(profile.motto).font(.subheadline).italic()
                Divider().padding(.horizontal)
                Text(profile.lawFirm).font(.footnote)
            }
            Spacer()
        }
        .background(Color.white)
    }
    
    var gildedDynamicLayout: some View {
        VStack {
            Text(profile.lawFirm)
                .font(.caption)
                .tracking(4)
                .foregroundColor(Color(red: 0.8, green: 0.7, blue: 0.4))
                .applyGildedEffect(if: true)
            Spacer()
            Text(profile.name.isEmpty ? "姓名" : profile.name)
                .font(.system(size: 40, weight: .thin, design: .serif))
                .foregroundColor(Color(red: 0.9, green: 0.8, blue: 0.5))
                .applyGildedEffect(if: true)
            Spacer()
            Text("JUSTICE & INTEGRITY")
                .font(.system(size: 8, weight: .light))
                .foregroundColor(.white.opacity(0.6))
        }
        .padding(40)
        .background(LinearGradient(colors: [Color(white: 0.1), .black], startPoint: .top, endPoint: .bottom))
    }
}
