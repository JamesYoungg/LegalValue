import Foundation
import SwiftData

// MARK: - [新增] 1. 收入款项性质 (核心改动)
enum IncomeCategory: String, Codable, CaseIterable, Identifiable {
    case fee = "律师费"       // 计入合同进度
    case reimbursement = "报销款" // 不计入进度，冲抵成本
    case bonus = "奖金/红包"   // 纯利润，额外惊喜
    
    var id: String { self.rawValue }
    
    var icon: String {
        switch self {
        case .fee: return "gavel.fill"
        case .reimbursement: return "car.fill"
        case .bonus: return "gift.fill"
        }
    }
}

// MARK: - 2. 案件/工作实体 (LegalCase)
@Model
final class LegalCase {
    var id: UUID
    var name: String
    var createDate: Date
    var caseType: String
    var caseNote: String
    var isArchived: Bool
    
    var revenueCap: Double // 代理费 (合同额)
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
    
    // 总入账 (口袋里实际收到的钱：律师费+报销+奖金)
    var totalIncome: Double { items.filter { $0.type == .income }.reduce(0) { $0 + $1.value } }
    
    // [新增] 有效律师费 (仅用于计算合同进度条)
    var validFeeIncome: Double {
        items.filter { $0.type == .income && ($0.incomeCategory == .fee || $0.incomeCategory == nil) }
             .reduce(0) { $0 + $1.value }
    }
    
    // [新增] 额外收入 (报销+奖金)
    var extraIncome: Double {
        items.filter { $0.type == .income && ($0.incomeCategory == .reimbursement || $0.incomeCategory == .bonus) }
             .reduce(0) { $0 + $1.value }
    }
    
    // 真实时薪 (基于合同额)
    var realHourlyRate: Double {
        guard totalHours > 0 else { return 0 }
        return (revenueCap - totalCost) / totalHours
    }
    
    // 现金时薪 (基于实际回款)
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

// 评级枚举 (保持不变)
enum CaseRating: String, Codable {
    case excellent = "S"
    case good = "A"
    case normal = "B"
    case bad = "C"
}

// 类型枚举 (保持不变)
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

// MARK: - 3. 流水模型 (FlowItem)
@Model
final class FlowItem {
    var id: UUID
    var date: Date
    var name: String
    var type: ItemType
    var value: Double
    var note: String
    
    // [新增] 收入细分类型 (可选)
    var incomeCategory: IncomeCategory?
    
    var legalCase: LegalCase?
    
    // [修改] Init 增加可选参数 incomeCategory
    init(date: Date, name: String, type: ItemType, value: Double, note: String = "", incomeCategory: IncomeCategory? = nil) {
        self.id = UUID()
        self.date = date
        self.name = name
        self.type = type
        self.value = value
        self.note = note
        
        // [新增] 智能默认值：如果是收入且没填细分，默认为律师费
        if type == .income && incomeCategory == nil {
            self.incomeCategory = .fee
        } else {
            self.incomeCategory = incomeCategory
        }
    }
}

// MARK: - 4. 标签模型 (FlowTag) - [完全保留你的原代码]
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
