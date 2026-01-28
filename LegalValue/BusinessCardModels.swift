import SwiftUI
import SwiftData

enum CardField: String, CaseIterable {
    case name = "姓名", title = "职位", lawFirm = "律所"
    case phone = "电话", email = "邮箱", address = "办公地址"
    case businessScope = "业务领域", bio = "个人简介", education = "教育背景"
    case majorCases = "典型案例", publications = "主要著述", firmIntro = "律所介绍"
}

@Model
final class BusinessCard {
    var name: String = "项炜刚"
    var title: String = "资深律师"
    var lawFirm: String = "泰和泰律师事务所"
    var phone: String = "158-5072-6667"
    var email: String = "xiangweigang@tahota.com"
    var address: String = "中国·南京市鼓楼区中海广场A座8-9层"
    var businessScope: String = "房地产/物业/建设工程, 医疗与生命科学, 公司商事"
    var bio: String = "项炜刚律师是泰和泰（南京）律师事务所资深执业律师..."
    var majorCases: String = "1. 某大型房地产公司破产重整案\n2. 某跨国药企合规审查专项"
    var publications: String = "《建设工程法律实务精要》- 法律出版社"
    var education: String = "• 南京大学法学硕士\n• 华东政法大学法学学士"
    var firmIntro: String = "泰和泰律师事务所成立于2000年，是中国领先的大型综合性律所..."
    
    var templateId: String = "elite_pro"
    
    // 媒体数据
    @Attribute(.externalStorage) var avatarData: Data?
    @Attribute(.externalStorage) var qrCodeData: Data?
    @Attribute(.externalStorage) var firmLogoData: Data?
    @Attribute(.externalStorage) var lawyerPhotoData: Data?
    @Attribute(.externalStorage) var firmPhotoData: Data?
    
    @Attribute(.externalStorage) var bgEliteData: Data?
    @Attribute(.externalStorage) var bgMinimalData: Data?

    init() {}
    
    func resetAllMedia() {
        avatarData = nil; qrCodeData = nil; firmLogoData = nil
        lawyerPhotoData = nil; firmPhotoData = nil
        bgEliteData = nil; bgMinimalData = nil
    }

    func fetchCurrentBgData() -> Data? {
        if templateId == "elite_pro" { return bgEliteData }
        if templateId == "pure_minimal" { return bgMinimalData }
        return nil
    }
}

struct CardTemplate: Identifiable {
    let id: String; let name: String; let themeColor: Color
    let mainTextColor: Color; let defaultBg: String?; let fields: [CardField]
}

let AvailableTemplates = [
    CardTemplate(id: "elite_pro", name: "精英黑金", themeColor: Color(red: 0.9, green: 0.75, blue: 0.35), mainTextColor: .white, defaultBg: "card_bg_gold", fields: [.name, .title, .lawFirm, .phone, .address, .businessScope]),
    CardTemplate(id: "pure_minimal", name: "极简纯白", themeColor: .gray, mainTextColor: .primary, defaultBg: nil, fields: [.name, .title, .lawFirm, .phone, .email, .address, .businessScope]),
    CardTemplate(id: "long_vertical_pro", name: "长图名片", themeColor: Color(red: 0, green: 0.2, blue: 0.4), mainTextColor: .primary, defaultBg: nil, fields: CardField.allCases)
]
