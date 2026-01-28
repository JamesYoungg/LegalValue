import SwiftUI
import SwiftData

// 定义字段枚举，用于编辑器动态显示
enum CardField: String, CaseIterable {
    case name = "姓名", title = "职位", lawFirm = "律所"
    case phone = "电话", address = "办公地址", businessScope = "业务范围"
}

@Model
final class BusinessCard {
    var name: String = "张三律师"
    var title: String = "高级合伙人"
    var lawFirm: String = "泰和泰律师事务所"
    var phone: String = "138-8888-8888"
    var address: String = "上海市浦东新区某某大厦 18 楼 1801 室"
    var businessScope: String = "刑事辩护, 公司并购, 跨境投资"
    var templateId: String = "elite_pro"
    
    // 媒体数据
    @Attribute(.externalStorage) var avatarData: Data?
    @Attribute(.externalStorage) var qrCodeData: Data?
    @Attribute(.externalStorage) var firmLogoData: Data? // 仅极简版显示
    
    // 隔离背景：保留核心模版的独立背景
    @Attribute(.externalStorage) var bgEliteData: Data?
    @Attribute(.externalStorage) var bgMinimalData: Data?
    
    init() {}
    
    func fetchCurrentBgData() -> Data? {
        switch templateId {
        case "elite_pro": return bgEliteData
        case "pure_minimal": return bgMinimalData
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
    let fields: [CardField]
}

let AvailableTemplates = [
    CardTemplate(id: "elite_pro", name: "精英黑金", themeColor: Color(red: 0.9, green: 0.7, blue: 0.3), mainTextColor: .white, defaultBg: "card_bg_gold", fields: CardField.allCases),
    CardTemplate(id: "pure_minimal", name: "极简纯白", themeColor: .gray, mainTextColor: .primary, defaultBg: nil, fields: CardField.allCases)
]
