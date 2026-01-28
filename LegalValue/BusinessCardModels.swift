import SwiftUI
import SwiftData

// 1. 字段枚举，用于控制编辑器显示
enum CardField: String, CaseIterable {
    case name = "姓名"
    case title = "头衔"
    case lawFirm = "律所"
    case phone = "电话"
    case businessScope = "业务范围"
    case address = "地址"
}

@Model
final class BusinessCard {
    var name: String = "张三律师"
    var title: String = "高级合伙人"
    var lawFirm: String = "泰和泰律师事务所"
    var phone: String = "138-8888-8888"
    var address: String = "上海市浦东新区某某大厦 18 楼 1801 室"
    var businessScope: String = "刑事辩护, 公司并购, 跨境投资, 知识产权争议"
    var templateId: String = "elite_pro"
    
    @Attribute(.externalStorage) var avatarData: Data?
    @Attribute(.externalStorage) var qrCodeData: Data?
    @Attribute(.externalStorage) var firmLogoData: Data?
    
    // 隔离背景
    @Attribute(.externalStorage) var bgEliteData: Data?
    @Attribute(.externalStorage) var bgVanguardData: Data?
    @Attribute(.externalStorage) var bgMinimalData: Data?
    @Attribute(.externalStorage) var bgGoldData: Data?
    
    init() {}
    
    func fetchCurrentBgData() -> Data? {
        switch templateId {
        case "elite_pro": return bgEliteData
        case "visual_vanguard": return bgVanguardData
        case "pure_minimal": return bgMinimalData
        case "premium_gold": return bgGoldData
        default: return nil
        }
    }
}

struct CardTemplate: Identifiable {
    let id: String
    let name: String
    let themeColor: Color
    let mainTextColor: Color
    let defaultBg: String?
    let fields: [CardField] // ✅ 该模版支持展示的字段
}

let AvailableTemplates = [
    CardTemplate(id: "elite_pro", name: "精英黑金", themeColor: Color(red: 0.85, green: 0.65, blue: 0.3), mainTextColor: .white, defaultBg: "card_bg_gold", fields: CardField.allCases),
    CardTemplate(id: "visual_vanguard", name: "视觉先锋", themeColor: Color(red: 0.4, green: 0.7, blue: 1.0), mainTextColor: .white, defaultBg: "card_bg_navy", fields: CardField.allCases),
    CardTemplate(id: "pure_minimal", name: "极简纯白", themeColor: .gray, mainTextColor: .primary, defaultBg: nil, fields: [.name, .title, .lawFirm, .phone, .businessScope, .address]),
    CardTemplate(id: "premium_gold", name: "尊享鎏金", themeColor: Color(red: 1.0, green: 0.85, blue: 0.4), mainTextColor: .white, defaultBg: nil, fields: CardField.allCases),
    CardTemplate(id: "test_mode", name: "测试模版", themeColor: .blue, mainTextColor: .primary, defaultBg: nil, fields: [.name, .title, .lawFirm]) // ✅ 测试模版：仅3个字段
]
