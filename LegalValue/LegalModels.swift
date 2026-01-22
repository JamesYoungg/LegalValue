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

// MARK: - 庭审相关枚举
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

// MARK: - [新增] 文件夹实体 (支持无限层级)
@Model
final class AttachmentFolder {
    var id: UUID = UUID()
    var name: String
    var createDate: Date = Date()
    
    // 归属：要么在根目录(legalCase)，要么在父文件夹(parentFolder)
    var legalCase: LegalCase?
    var parentFolder: AttachmentFolder?
    
    // 内容
    @Relationship(deleteRule: .cascade, inverse: \AttachmentFolder.parentFolder) var subfolders: [AttachmentFolder] = []
    @Relationship(deleteRule: .cascade, inverse: \CaseAttachment.folder) var files: [CaseAttachment] = []
    
    init(name: String, legalCase: LegalCase? = nil, parentFolder: AttachmentFolder? = nil) {
        self.name = name
        self.legalCase = legalCase
        self.parentFolder = parentFolder
    }
}

// MARK: - 附件实体 (更新)
@Model
final class CaseAttachment {
    var id: UUID = UUID()
    var createDate: Date = Date()
    var name: String
    var type: AttachmentType
    
    @Attribute(.externalStorage) var data: Data
    @Attribute(.externalStorage) var thumbnailData: Data?
    
    var legalCase: LegalCase?
    var folder: AttachmentFolder? // [新增] 所属文件夹
    
    init(name: String, type: AttachmentType, data: Data, thumbnail: Data? = nil) {
        self.name = name; self.type = type; self.data = data; self.thumbnailData = thumbnail
    }
}

// MARK: - 庭审实体
@Model
final class Hearing {
    var id: UUID = UUID()
    var date: Date; var location: String; var stage: HearingStage
    var summary: String?; var result: HearingResult?
    var legalCase: LegalCase?
    var isPast: Bool { date < Date() }
    
    init(date: Date, location: String, stage: HearingStage, summary: String? = nil, result: HearingResult? = nil) {
        self.date = date; self.location = location; self.stage = stage; self.summary = summary; self.result = result
    }
}

// MARK: - 案件实体
@Model
final class LegalCase {
    var id: UUID = UUID()
    var name: String; var createDate: Date; var caseType: String
    var caseNote: String = ""; var isArchived: Bool = false
    var revenueCap: Double; var costLimit: Double
    var caseNumber: String = ""; var courtDate: Date? = nil; var courtLocation: String = ""
    
    @Relationship(deleteRule: .cascade, inverse: \FlowItem.legalCase) var items: [FlowItem] = []
    @Relationship(deleteRule: .cascade, inverse: \CaseAttachment.legalCase) var attachments: [CaseAttachment] = []
    @Relationship(deleteRule: .cascade, inverse: \Hearing.legalCase) var hearings: [Hearing] = []
    @Relationship(deleteRule: .cascade, inverse: \AttachmentFolder.legalCase) var rootFolders: [AttachmentFolder] = [] // [新增]
    
    init(name: String, createDate: Date = Date(), caseType: String, caseNote: String = "", revenueCap: Double, costLimit: Double, isArchived: Bool = false) {
        self.name = name; self.createDate = createDate; self.caseType = caseType; self.caseNote = caseNote
        self.revenueCap = revenueCap; self.costLimit = costLimit; self.isArchived = isArchived
    }
    
    // 计算属性保持不变
    var totalHours: Double { items.filter { $0.type == .time }.reduce(0) { $0 + $1.value } }
    var totalCost: Double { items.filter { $0.type == .cost }.reduce(0) { $0 + $1.value } }
    var totalIncome: Double { items.filter { $0.type == .income }.reduce(0) { $0 + $1.value } }
    var validFeeIncome: Double { items.filter { $0.type == .income && ($0.incomeCategory == .fee || $0.incomeCategory == nil) }.reduce(0) { $0 + $1.value } }
    var extraIncome: Double { items.filter { $0.type == .income && ($0.incomeCategory == .reimbursement || $0.incomeCategory == .bonus) }.reduce(0) { $0 + $1.value } }
    var projectedProfit: Double { revenueCap - totalCost }
    var realHourlyRate: Double { totalHours > 0 ? (totalIncome - totalCost) / totalHours : 0 }
    var durationDays: Int { max(1, Calendar.current.dateComponents([.day], from: createDate, to: Date()).day ?? 1) }
    var rating: CaseRating {
        let r = realHourlyRate
        if r > 2000 { return .excellent } else if r > 1000 { return .good } else if r > 500 { return .normal } else { return .bad }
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
