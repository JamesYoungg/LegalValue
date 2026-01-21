import Foundation
import SwiftData

// 案件/工作实体
@Model
final class LegalCase {
    var id: UUID
    var name: String
    var createDate: Date
    var caseType: String
    var caseNote: String
    var isArchived: Bool
    
    var revenueCap: Double // 代理费
    var costLimit: Double  // 硬成本红线
    
    @Relationship(deleteRule: .cascade) var items: [FlowItem] = []
    
    init(name: String, createDate: Date = Date(), caseType: String, caseNote: String = "", revenueCap: Double, costLimit: Double, isArchived: Bool = false) {
        self.id = UUID()
        self.name = name
        self.createDate = createDate
        self.caseType = caseType
        self.caseNote = caseNote
        self.revenueCap = revenueCap
        self.costLimit = costLimit
        self.isArchived = isArchived
    }
    
    // MARK: - 核心计算指标
    var totalHours: Double { items.filter { $0.type == .time }.reduce(0) { $0 + $1.value } }
    var totalCost: Double { items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value } }
    var totalIncome: Double { items.filter { $0.type == .income }.reduce(0) { $0 + $1.value } }
    
    var realHourlyRate: Double {
        guard totalHours > 0 else { return 0 }
        return (revenueCap - totalCost) / totalHours
    }
    
    var cashHourlyRate: Double {
        guard totalHours > 0 else { return 0 }
        return (totalIncome - totalCost) / totalHours
    }
    
    var durationDays: Int {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: createDate, to: Date())
        return max(1, components.day ?? 1)
    }
    
    var projectedProfit: Double { revenueCap - totalCost }
    
    var rating: CaseRating {
        let rate = realHourlyRate
        if rate > 2000 { return .excellent }
        if rate > 1000 { return .good }
        if rate > 500 { return .normal }
        return .bad
    }
}

enum CaseRating: String {
    case excellent = "S"
    case good = "A"
    case normal = "B"
    case bad = "C"
}

enum ItemType: String, Codable, CaseIterable {
    case time   // 时间投入
    case cost   // 硬性支出
    case income // 实际回款
    
    var title: String {
        switch self {
        case .time: return "投入时间"
        case .cost: return "硬性支出"
        case .income: return "实际回款"
        }
    }
}

@Model
final class FlowItem {
    var id: UUID
    var date: Date
    var name: String
    var type: ItemType
    var value: Double
    var note: String
    
    var legalCase: LegalCase?
    
    init(date: Date, name: String, type: ItemType, value: Double, note: String = "") {
        self.id = UUID()
        self.date = date
        self.name = name
        self.type = type
        self.value = value
        self.note = note
    }
}

// [新增] 标签模型，支持用户自定义
@Model
final class FlowTag {
    var id: UUID
    var name: String
    var icon: String
    var type: ItemType // 归属于哪种类型
    var isSystem: Bool // 是否为预设
    var order: Int     // 排序权重
    
    init(name: String, icon: String, type: ItemType, isSystem: Bool = false, order: Int = 0) {
        self.id = UUID()
        self.name = name
        self.icon = icon
        self.type = type
        self.isSystem = isSystem
        self.order = order
    }
}
