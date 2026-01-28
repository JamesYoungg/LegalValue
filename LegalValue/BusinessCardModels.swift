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
    var name: String = "范可涵"
    var title: String = "高级合伙人"
    var lawFirm: String = "泰和泰律师事务所"
    var phone: String = "139-2170-4889"
    var email: String = "fankehan@tahota.com"
    var address: String = "中国·南京市鼓楼区中海广场A座8-9层"
    var businessScope: String = "房地产/物业/建设工程, 医疗与生命科学, 公司商事"
    
    // ✅ 修复：补回遗漏的教育背景字段
    var education: String = "• 南京大学法学硕士\n• 华东政法大学法学学士"
    
    var bio: String = """
    范可涵律师，泰和泰（南京）律师事务所资深执业律师、合伙人。毕业于国内知名法学院校，拥有法学硕士学位，专注于民商事争议解决、房地产与建设工程、公司合规及投融资领域。
    
    执业十余年来，范律师凭借深厚的法学理论功底与丰富的实战经验，曾为数十家大型国有企业、上市公司及外资机构提供常年法律顾问及专项法律服务。她擅长从复杂的商业交易中抽丝剥茧，为客户提供具有前瞻性和操作性的法律解决方案，以严谨务实、高效专业的服务风格赢得了业界与客户的高度认可。
    """
    
    var majorCases: String = """
    1. 代理某大型房地产集团破产重整案（资产规模超百亿），负责债权申报审查、资产处置方案设计及债权人会议谈判，成功助力企业脱困。
    2. 主导某跨国医药企业中国区合规体系建设专项，涵盖反商业贿赂、数据出境安全评估及内部反舞弊调查，有效降低企业运营风险。
    3. 代理某央企子公司与民营企业的建设工程施工合同纠纷仲裁案，标的额逾 5000 万元，通过精准的证据链重塑，为客户挽回巨额损失。
    4. 全程参与某科技独角兽企业的 B 轮及 C 轮融资项目，负责尽职调查、交易架构设计及增资协议起草谈判。
    """
    
    var publications: String = """
    • 专著：《建设工程法律实务精要与案例解析》- 法律出版社 (2023年版)
    • 参编：《企业合规管理体系构建指南》- 中国法制出版社
    • 论文：《论破产重整程序中债权人利益的平衡保护》- 发表于《中国律师》
    • 论文：《新公司法视角下的董监高履职风险与防范》- 发表于《法治论坛》
    """
    
    var firmIntro: String = """
    泰和泰律师事务所成立于2000年5月，历经20余年持续高速发展，已成为一家覆盖中国、连接世界的大型综合性律师事务所，在北京、成都、重庆、贵阳、济南、昆明、拉萨、深圳、上海、天津、香港、西安、太原、西宁、南京、武汉、海口、乌鲁木齐、福州、广州、南昌、郑州、杭州、长沙、哈尔滨、青岛、苏州、兰州、壤塘、华盛顿、悉尼、加德满都、曼谷、万象、伊斯兰堡以及阿拉木图等国内外主要城市设立了办公机构，各办公室实力均居于本地前列。

    基于对人才建设的不懈投入，我们建立起科学全面的培养机制，并始终保持开放兼容的人才态度。泰和泰目前拥有执业律师4200余名，总员工逾5300名，人数规模位居中国律师行业第一阵列，且已荣晋全球律所规模百强。泰和泰律师大多毕业于国内外著名法学院，逾百名律师拥有博士学位，众多律师具备多专业复合背景，持有跨境律师执业资格，使用多种语言工作。

    触达世界的机构布局，俊杰辈出的人才梯队，让泰和泰有机会将自身发展与中国乃至全球新经济格局的构建紧密相连。目前，泰和泰长期为逾万家境内外客户提供优质、高效的专业服务，涉及金融、地产、航空、高端制造、环保、能源、医疗、商业、旅游、文化等数十个行业领域，囊括房地产、资本市场、投融资、并购重组、知识产权、政府法律顾问等几十个专业领域，并不断拓展互联网、人工智能、区块链、医疗健康、影视娱乐等新兴领域，呼应数字经济时代的提前到来。

    体系化的科学管理，精细化的专业分工，信息化的高效合作，让我们更有信心与客户共同面对新时代的机遇与挑战。目前，泰和泰已推出大量成熟法律服务产品，事务所正积极构建十数个跨地域“法律服务中心”。以科技为法律服务赋能，泰和泰于业内较早部署的信息化、智能化业务办公及行政支持系统使得跨团队、跨省域乃至跨国别的高效对接和紧密协作成为常态。律所设立专门的业务研究部门作为全所的知识管理中心，律师学院为泰和泰律师伴随客户发展不断延伸专业领域覆盖、提升业务精专水平持续提供动能。

    2005年，泰和泰即获评“全国优秀律师事务所”。20余年发展，泰和泰亦得到了钱伯斯（Chambers）、亚洲法律杂志（ALB）、The Legal 500、商法、asialaw Profiles、 IFLR 1000、LEGAL BAND等国际专业评级机构和媒体的广泛关注与认可，连续多次荣登权威专业排名。

    2021年泰和泰正式启动“二五战略”规划，在新的五年里，我们希望建设成为一家跨域高效协作、多核业务领军、深度服务客户的律师事务所，“法律+产业”的泰和泰“国际化一站式专业服务中心”已在建设之中。

    覆盖全国，连接世界；泰而不骄，和而不同。在更长远的未来，我们希望建设更加全面、紧密、专业的全球法律服务网络，以律师专业视角更深入地参与中国法治建设进程，以多产业融合之力更积极地参与到全球经济与发展变革之中。
    """
    
    var templateId: String = "elite_pro"
    
    // 背景风格选择 (互不干扰)
    var selectedLongDarkBg: String?
    var selectedLongLightBg: String?
    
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
        selectedLongDarkBg = nil
        selectedLongLightBg = nil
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
    CardTemplate(id: "elite_pro", name: "精英黑金", themeColor: Color(red: 0.9, green: 0.75, blue: 0.35), mainTextColor: .white, defaultBg: "elite_bg", fields: [.name, .title, .lawFirm, .phone, .address, .businessScope]),
    CardTemplate(id: "pure_minimal", name: "极简纯白", themeColor: .gray, mainTextColor: .primary, defaultBg: nil, fields: [.name, .title, .lawFirm, .phone, .email, .address, .businessScope]),
    CardTemplate(id: "long_vertical_pro", name: "帝王长图", themeColor: Color(red: 0, green: 0.2, blue: 0.4), mainTextColor: .primary, defaultBg: nil, fields: CardField.allCases),
    CardTemplate(id: "light_long_vertical", name: "清雅长图", themeColor: Color(red: 0.2, green: 0.3, blue: 0.4), mainTextColor: .black, defaultBg: nil, fields: CardField.allCases)
]

// 预设背景图列表
let EliteBackgrounds = ["dark_card_bg", "dark_bg_2", "dark_bg_3", "dark_bg_4"]
let LightBackgrounds = ["light_card_bg", "light_bg_2", "light_bg_3", "light_bg_4"]
