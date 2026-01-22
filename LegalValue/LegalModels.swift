import Foundation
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

// MARK: - 附件实体
@Model
final class CaseAttachment {
    var id: UUID = UUID()
    var createDate: Date = Date()
    var name: String
    var type: AttachmentType
    
    // 原始数据：开启外部存储，避免数据库索引文件过大导致查询变慢
    @Attribute(.externalStorage) var data: Data
    
    // 性能优化：新增缩略图字段，用于列表秒级渲染
    @Attribute(.externalStorage) var thumbnailData: Data?
    
    var legalCase: LegalCase?
    
    init(name: String, type: AttachmentType, data: Data, thumbnail: Data? = nil) {
        self.name = name
        self.type = type
        self.data = data
        self.thumbnailData = thumbnail
    }
}

// MARK: - 案件实体
@Model
final class LegalCase {
    var id: UUID = UUID()
    var name: String
    var createDate: Date
    var caseType: String
    var caseNote: String = ""
    var isArchived: Bool = false
    var revenueCap: Double
    var costLimit: Double
    
    // 诉讼专项字段
    var caseNumber: String = ""
    var courtDate: Date? = nil
    var courtLocation: String = ""
    
    @Relationship(deleteRule: .cascade, inverse: \FlowItem.legalCase) var items: [FlowItem] = []
    @Relationship(deleteRule: .cascade, inverse: \CaseAttachment.legalCase) var attachments: [CaseAttachment] = []
    
    init(name: String, createDate: Date = Date(), caseType: String, caseNote: String = "", revenueCap: Double, costLimit: Double, isArchived: Bool = false) {
        self.name = name; self.createDate = createDate; self.caseType = caseType; self.caseNote = caseNote
        self.revenueCap = revenueCap; self.costLimit = costLimit; self.isArchived = isArchived
    }
    
    // MARK: - 核心量化指标
    var totalHours: Double { items.filter { $0.type == .time }.reduce(0) { $0 + $1.value } }
    var totalCost: Double { items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value } }
    var totalIncome: Double { items.filter { $0.type == .income }.reduce(0) { $0 + $1.value } }
    
    var validFeeIncome: Double {
        items.filter { $0.type == .income && ($0.incomeCategory == .fee || $0.incomeCategory == nil) }.reduce(0) { $0 + $1.value }
    }
    
    var extraIncome: Double {
        items.filter { $0.type == .income && ($0.incomeCategory == .reimbursement || $0.incomeCategory == .bonus) }.reduce(0) { $0 + $1.value }
    }
    
    var projectedProfit: Double { revenueCap - totalCost }
    
    // 核心价值公式：
    // $realHourlyRate = \frac{totalIncome - totalCost}{totalHours}$
    var realHourlyRate: Double { totalHours > 0 ? (totalIncome - totalCost) / totalHours : 0 }
    
    var durationDays: Int { max(1, Calendar.current.dateComponents([.day], from: createDate, to: Date()).day ?? 1) }
    
    var rating: CaseRating {
        let r = realHourlyRate
        if r > 2000 { return .excellent } else if r > 1000 { return .good } else if r > 500 { return .normal } else { return .bad }
    }
}

// MARK: - 流水实体
@Model
final class FlowItem {
    var id: UUID = UUID()
    var date: Date; var name: String; var type: ItemType; var value: Double; var note: String = ""
    var incomeCategory: IncomeCategory?; var legalCase: LegalCase?
    init(date: Date, name: String, type: ItemType, value: Double, note: String = "", incomeCategory: IncomeCategory? = nil) {
        self.date = date; self.name = name; self.type = type; self.value = value; self.note = note
        if type == .income { self.incomeCategory = incomeCategory ?? .fee }
    }
}

// MARK: - 标签实体
@Model
final class FlowTag {
    var id: UUID = UUID()
    var name: String; var icon: String; var type: ItemType; var isSystem: Bool; var order: Int
    init(name: String, icon: String, type: ItemType, isSystem: Bool = false, order: Int = 0) {
        self.name = name; self.icon = icon; self.type = type; self.isSystem = isSystem; self.order = order
    }
}
