import Foundation
import SwiftData

// @Model: 这是一个宏，告诉 SwiftData 把这个类映射为数据库的一张表
// 类似于 Python Django ORM 中的 class LegalCase(models.Model):
@Model
final class LegalCase {
    // ID: 主键，使用 UUID 保证唯一性
    var id: UUID
    // 案件名称
    var name: String
    // 立案日期
    var createDate: Date
    // 案件类型 (民事/刑事等)
    var caseType: String
    
    // 双重锚定数据
    var revenueCap: Double // 代理费总额 (收入锚)
    var costLimit: Double // 硬成本红线 (成本锚)
    
    // @Relationship: 定义表关联
    // deleteRule: .cascade 表示"级联删除"。如果删了这个案件，它下面的所有流水也会自动被删掉。
    // 类似于 Django 的 on_delete=models.CASCADE
    @Relationship(deleteRule: .cascade) var items: [FlowItem] = []
    
    // 初始化方法 (构造函数)，类似于 Python 的 __init__
    init(name: String, createDate: Date = Date(), revenueCap: Double, costLimit: Double, caseType: String) {
        self.id = UUID()
        self.name = name
        self.createDate = createDate
        self.revenueCap = revenueCap
        self.costLimit = costLimit
        self.caseType = caseType
    }
    
    // 计算属性: 实时计算真实时薪
    // 类似于 Python 的 @property
    // 逻辑: (总收入 - 总硬成本) / 总工时
    var realHourlyRate: Double {
        // filter: 过滤出类型为 .time 的条目
        // reduce: 累加求和
        let totalTime = items.filter { $0.type == .time }.reduce(0) { $0 + $1.value }
        let totalCost = items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value }
        
        // 防止除以 0 (如果是新案子还没干活)
        guard totalTime > 0 else { return 0 }
        
        return (revenueCap - totalCost) / totalTime
    }
}

// 枚举: 定义流水的类型 (是时间还是钱)
// String, Codable 表示它可以被存储和序列化
enum ItemType: String, Codable {
    case time // 投入时间
    case cost // 硬性支出
}

// 流水实体: 对应账单上的"每一行"
@Model
final class FlowItem {
    var id: UUID
    var date: Date
    var name: String // 事项名称，如"阅卷"
    var type: ItemType
    var value: Double // 数值 (小时数 或 金额)
    
    // 反向关联: 这一行流水属于哪个案件
    var legalCase: LegalCase?
    
    init(date: Date, name: String, type: ItemType, value: Double) {
        self.id = UUID()
        self.date = date
        self.name = name
        self.type = type
        self.value = value
    }
}
