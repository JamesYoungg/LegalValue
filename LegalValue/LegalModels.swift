import SwiftUI
import SwiftData

// MARK: - 顶级枚举

enum CaseRating: String, Codable {
    case excellent = "S", good = "A", normal = "B", bad = "C"
}

enum IncomeCategory: String, Codable, CaseIterable, Identifiable {
    case fee = "律师费", reimbursement = "报销款", bonus = "奖金/红包"
    var id: String { self.rawValue }
    var icon: String {
        switch self {
        case .fee: return "dollarsign.circle.fill"
        case .reimbursement: return "car.fill"
        case .bonus: return "gift.fill"
        }
    }
}

enum AttachmentType: String, Codable, CaseIterable {
    case general = "一般附件", summons = "传票"
    var icon: String { self == .general ? "doc.fill" : "briefcase.fill" }
}

enum ItemType: String, Codable, CaseIterable { case time, cost, income }

// MARK: - 日程相关枚举
// 保留此枚举用于系统逻辑判断（如OCR识别后的归类），展示层优先使用 storedTypeName
enum EventType: String, Codable, CaseIterable {
    case hearing = "开庭", meeting = "会见", deadline = "期限", file = "立案", other = "其他"
    var icon: String {
        switch self {
        case .hearing: return "hammer.fill"
        case .meeting: return "person.2.fill"
        case .deadline: return "hourglass"
        case .file: return "folder.badge.plus"
        case .other: return "calendar"
        }
    }
}

enum HearingStage: String, Codable, CaseIterable {
    case firstInstance = "一审", secondInstance = "二审", retrial = "再审", arbitration = "仲裁", preTrial = "庭前会议", inquiry = "询问/谈话", execution = "执行听证", other = "其他"
}

enum HearingResult: String, Codable, CaseIterable {
    case win = "胜诉", loss = "败诉", partialWin = "部分胜诉", settlement = "调解/和解", withdrawal = "撤诉", remanded = "发回重审", jurisdictionObjection = "管辖权异议", objectionEstablished = "管辖异议成立", objectionRejected = "管辖异议驳回", other = "其他"
    var colorName: String {
        switch self {
        case .win, .objectionEstablished, .settlement: return "green"
        case .loss, .objectionRejected: return "red"
        case .partialWin, .remanded: return "orange"
        default: return "gray"
        }
    }
}

func safeColor(name: String) -> Color {
    switch name {
    case "green": return .green
    case "red": return .red
    case "orange": return .orange
    case "blue": return .blue
    case "purple": return .purple
    default: return .gray
    }
}

// MARK: - 实体模型

// MARK: 新增：自定义日程类型标签
@Model
final class EventTypeTag {
    var id: UUID = UUID()
    var name: String
    var icon: String
    var isSystem: Bool // 是否为系统预设
    var order: Int
    
    init(name: String, icon: String, isSystem: Bool = false, order: Int = 0) {
        self.name = name
        self.icon = icon
        self.isSystem = isSystem
        self.order = order
    }
}

@Model
final class AttachmentFolder {
    var id: UUID = UUID(); var name: String; var createDate: Date = Date()
    var legalCase: LegalCase?; var parentFolder: AttachmentFolder?
    @Relationship(deleteRule: .cascade, inverse: \AttachmentFolder.parentFolder) var subfolders: [AttachmentFolder] = []
    @Relationship(deleteRule: .cascade, inverse: \CaseAttachment.folder) var files: [CaseAttachment] = []
    init(name: String, legalCase: LegalCase? = nil, parentFolder: AttachmentFolder? = nil) {
        self.name = name; self.legalCase = legalCase; self.parentFolder = parentFolder
    }
}

@Model
final class CaseAttachment {
    var id: UUID = UUID(); var createDate: Date = Date(); var name: String; var type: AttachmentType
    @Attribute(.externalStorage) var data: Data
    @Attribute(.externalStorage) var thumbnailData: Data?
    var legalCase: LegalCase?; var folder: AttachmentFolder?; var hearing: Hearing?
    init(name: String, type: AttachmentType, data: Data, thumbnail: Data? = nil) {
        self.name = name; self.type = type; self.data = data; self.thumbnailData = thumbnail
    }
}

@Model
final class Hearing {
    var id: UUID = UUID()
    var name: String
    var date: Date
    var location: String
    var stage: HearingStage
    
    // 逻辑分类类型（保留用于代码逻辑判断）
    var type: EventType = EventType.hearing
    
    // 新增：存储自定义类型名称和图标
    var storedTypeName: String?
    var storedTypeIcon: String?
    
    var isPinned: Bool = false
    var summary: String?
    var result: HearingResult?
    var legalCase: LegalCase?
    var systemEventId: String?
    
    @Relationship(deleteRule: .nullify, inverse: \CaseAttachment.hearing) var attachment: CaseAttachment?
    
    var isPast: Bool { date < Date() }
    
    // 计算属性：优先显示自定义的，没有则回退到枚举
    var displayType: String { storedTypeName ?? type.rawValue }
    var displayIcon: String { storedTypeIcon ?? type.icon }
    
    // 更新初始化方法，加入 customTypeName 和 customIconName
    init(name: String, date: Date, location: String, stage: HearingStage = .other, type: EventType = .hearing, summary: String? = nil, result: HearingResult? = nil, isPinned: Bool = false, systemEventId: String? = nil, customTypeName: String? = nil, customIconName: String? = nil) {
        self.name = name
        self.date = date
        self.location = location
        self.stage = stage
        self.type = type
        self.summary = summary
        self.result = result
        self.isPinned = isPinned
        self.systemEventId = systemEventId
        self.storedTypeName = customTypeName
        self.storedTypeIcon = customIconName
    }
}

@Model
final class LegalCase {
    var id: UUID = UUID(); var name: String; var createDate: Date; var caseType: String; var caseNote: String = ""; var isArchived: Bool = false
    var revenueCap: Double; var costLimit: Double
    var caseNumber: String = ""
    
    // ⚠️ 弃用字段：保留以防止迁移报错，但逻辑中不再使用
    var courtDate: Date? = nil
    var courtLocation: String = ""
    
    // 性能优化：缓存字段
    private var _cachedTotalHours: Double = 0
    private var _cachedTotalCost: Double = 0
    private var _cachedTotalIncome: Double = 0
    private var _cachedValidFeeIncome: Double = 0
    private var _cachedExtraIncome: Double = 0
    private var _cacheVersion: Int = 0  // 用于检测数据变化
    
    @Relationship(deleteRule: .cascade, inverse: \FlowItem.legalCase) var items: [FlowItem] = []
    @Relationship(deleteRule: .cascade, inverse: \CaseAttachment.legalCase) var attachments: [CaseAttachment] = []
    @Relationship(deleteRule: .cascade, inverse: \Hearing.legalCase) var hearings: [Hearing] = []
    @Relationship(deleteRule: .cascade, inverse: \AttachmentFolder.legalCase) var rootFolders: [AttachmentFolder] = []
    
    init(name: String, createDate: Date = Date(), caseType: String, caseNote: String = "", revenueCap: Double, costLimit: Double, isArchived: Bool = false) {
        self.name = name; self.createDate = createDate; self.caseType = caseType; self.caseNote = caseNote
        self.revenueCap = revenueCap; self.costLimit = costLimit; self.isArchived = isArchived
    }
    
    // 性能优化：使用缓存的计算属性
    var totalHours: Double {
        rebuildCacheIfNeeded()
        return _cachedTotalHours
    }
    
    var totalCost: Double {
        rebuildCacheIfNeeded()
        return _cachedTotalCost
    }
    
    var totalIncome: Double {
        rebuildCacheIfNeeded()
        return _cachedTotalIncome
    }
    
    var validFeeIncome: Double {
        rebuildCacheIfNeeded()
        return _cachedValidFeeIncome
    }
    
    var extraIncome: Double {
        rebuildCacheIfNeeded()
        return _cachedExtraIncome
    }
    
    var projectedProfit: Double { revenueCap - totalCost }
    var realHourlyRate: Double { totalHours > 0 ? (totalIncome - totalCost) / totalHours : 0 }
    var durationDays: Int { max(1, Calendar.current.dateComponents([.day], from: createDate, to: Date()).day ?? 1) }
    var rating: CaseRating { let r = realHourlyRate; if r > 2000 { return .excellent } else if r > 1000 { return .good } else if r > 500 { return .normal } else { return .bad } }
    
    // 性能优化：缓存重建方法
    private func rebuildCacheIfNeeded() {
        // 简单的版本检查：如果items数量变化，重新计算
        if _cacheVersion != items.count {
            rebuildCache()
        }
    }
    
    private func rebuildCache() {
        _cachedTotalHours = items.filter { $0.type == .time }.reduce(0) { $0 + $1.value }
        _cachedTotalCost = items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }
        _cachedTotalIncome = items.filter { $0.type == .income }.reduce(0) { $0 + $1.value }
        _cachedValidFeeIncome = items.filter { $0.type == .income && ($0.incomeCategory == .fee || $0.incomeCategory == nil) }.reduce(0) { $0 + $1.value }
        _cachedExtraIncome = items.filter { $0.type == .income && ($0.incomeCategory == .reimbursement || $0.incomeCategory == .bonus) }.reduce(0) { $0 + $1.value }
        _cacheVersion = items.count
    }
}

@Model
final class FlowItem {
    var id: UUID = UUID(); var date: Date; var name: String; var type: ItemType; var value: Double; var note: String = ""
    var incomeCategory: IncomeCategory?; var legalCase: LegalCase?
    init(date: Date, name: String, type: ItemType, value: Double, note: String = "", incomeCategory: IncomeCategory? = nil) {
        self.date = date; self.name = name; self.type = type; self.value = value; self.note = note
        if type == .income { self.incomeCategory = incomeCategory ?? .fee }
    }
}

@Model
final class FlowTag {
    var id: UUID = UUID(); var name: String; var icon: String; var type: ItemType; var isSystem: Bool; var order: Int
    init(name: String, icon: String, type: ItemType, isSystem: Bool = false, order: Int = 0) {
        self.name = name; self.icon = icon; self.type = type; self.isSystem = isSystem; self.order = order
    }
}

// MARK: - 🧾 票据助手模型

enum InvoiceStatus: String, Codable, CaseIterable {
    case unused = "未使用"
    case locked = "报销锁定"
    case used = "已核销"
    case expired = "已过期"
    
    var color: Color {
        switch self {
        case .unused: return .blue
        case .locked: return .orange
        case .used: return .gray
        case .expired: return .red
        }
    }
}

@Model
final class InvoiceItem {
    var id: UUID = UUID()
    var createDate: Date = Date()
    
    // 核心字段
    var invoiceNumber: String // 发票号码
    var invoiceCode: String?  // 发票代码
    var issueDate: Date       // 开票日期
    var amount: Double        // 价税合计
    var sellerName: String    // 销售方名称
    var category: String      // 类目
    
    var status: InvoiceStatus = InvoiceStatus.unused
    var note: String = ""
    
    // 原始凭证
    @Attribute(.externalStorage) var imageData: Data?
    var isPDF: Bool = false
    
    var reimbursementBatch: ReimbursementBatch?
    
    init(number: String, date: Date, amount: Double, seller: String, category: String, image: Data? = nil, isPDF: Bool = false) {
        self.invoiceNumber = number
        self.issueDate = date
        self.amount = amount
        self.sellerName = seller
        self.category = category
        self.imageData = image
        self.isPDF = isPDF
    }
    
    // 支持传入天数的过期检查
    func checkExpiry(validDays: Int) -> Bool {
        let deadline = Calendar.current.date(byAdding: .day, value: validDays, to: issueDate) ?? Date()
        let warningDate = Calendar.current.date(byAdding: .day, value: -30, to: deadline)! // 提前30天预警
        return status == InvoiceStatus.unused && Date() > warningDate
    }
}

@Model
final class ReimbursementBatch {
    var id: UUID = UUID()
    var createDate: Date = Date()
    var targetAmount: Double
    var actualAmount: Double
    var note: String = ""
    
    @Relationship(deleteRule: .nullify, inverse: \InvoiceItem.reimbursementBatch)
    var invoices: [InvoiceItem] = []
    
    init(target: Double, actual: Double, note: String) {
        self.targetAmount = target
        self.actualAmount = actual
        self.note = note
    }
}
