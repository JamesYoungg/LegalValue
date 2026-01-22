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

// MARK: - 日程类型枚举
enum EventType: String, Codable, CaseIterable {
    case hearing = "开庭"
    case meeting = "会见"
    case deadline = "期限"
    case file = "立案"
    case other = "其他"
    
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

// MARK: - 庭审阶段与结果枚举
enum HearingStage: String, Codable, CaseIterable {
    case firstInstance = "一审"
    case secondInstance = "二审"
    case retrial = "再审"
    case arbitration = "仲裁"
    case preTrial = "庭前会议"
    case inquiry = "询问/谈话"
    case execution = "执行听证"
    case other = "其他"
}

enum HearingResult: String, Codable, CaseIterable {
    case win = "胜诉"
    case loss = "败诉"
    case partialWin = "部分胜诉"
    case settlement = "调解/和解"
    case withdrawal = "撤诉"
    case remanded = "发回重审"
    case jurisdictionObjection = "管辖权异议"
    case objectionEstablished = "管辖异议成立"
    case objectionRejected = "管辖异议驳回"
    case other = "其他"
    
    var colorName: String {
        switch self {
        case .win, .objectionEstablished, .settlement: return "green"
        case .loss, .objectionRejected: return "red"
        case .partialWin, .remanded: return "orange"
        default: return "gray"
        }
    }
}

// MARK: - 文件夹实体
@Model
final class AttachmentFolder {
    var id: UUID = UUID()
    var name: String
    var createDate: Date = Date()
    
    var legalCase: LegalCase?
    var parentFolder: AttachmentFolder?
    
    @Relationship(deleteRule: .cascade, inverse: \AttachmentFolder.parentFolder) var subfolders: [AttachmentFolder] = []
    @Relationship(deleteRule: .cascade, inverse: \CaseAttachment.folder) var files: [CaseAttachment] = []
    
    init(name: String, legalCase: LegalCase? = nil, parentFolder: AttachmentFolder? = nil) {
        self.name = name
        self.legalCase = legalCase
        self.parentFolder = parentFolder
    }
}

// MARK: - 附件实体
@Model
final class CaseAttachment {
    var id: UUID = UUID()
    var createDate: Date = Date()
    var name: String
    var type: AttachmentType
    
    @Attribute(.externalStorage) var data: Data
    @Attribute(.externalStorage) var thumbnailData: Data?
    
    var legalCase: LegalCase?
    var folder: AttachmentFolder?
    
    // [关键新增] 关联日程 (反向关系)
    var hearing: Hearing?
    
    init(name: String, type: AttachmentType, data: Data, thumbnail: Data? = nil) {
        self.name = name
        self.type = type
        self.data = data
        self.thumbnailData = thumbnail
    }
}

// MARK: - 日程/庭审实体
@Model
final class Hearing {
    var id: UUID = UUID()
    var date: Date
    var location: String
    var stage: HearingStage
    
    var type: EventType = EventType.hearing
    var isPinned: Bool = false
    
    var summary: String?
    var result: HearingResult?
    
    var legalCase: LegalCase?
    
    // [新增] 用于存储系统日历事件的唯一 ID
    var systemEventId: String?
    
    // [关键新增] 关联附件 (一对一)
    @Relationship(deleteRule: .nullify, inverse: \CaseAttachment.hearing) var attachment: CaseAttachment?
    
    var isPast: Bool { date < Date() }
    
    init(date: Date, location: String, stage: HearingStage = .other, type: EventType = .hearing, summary: String? = nil, result: HearingResult? = nil, isPinned: Bool = false, systemEventId: String? = nil) {
        self.date = date
        self.location = location
        self.stage = stage
        self.type = type
        self.summary = summary
        self.result = result
        self.isPinned = isPinned
        self.systemEventId = systemEventId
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
    
    var caseNumber: String = ""
    var courtDate: Date? = nil
    var courtLocation: String = ""
    
    @Relationship(deleteRule: .cascade, inverse: \FlowItem.legalCase) var items: [FlowItem] = []
    @Relationship(deleteRule: .cascade, inverse: \CaseAttachment.legalCase) var attachments: [CaseAttachment] = []
    
    @Relationship(deleteRule: .cascade, inverse: \Hearing.legalCase) var hearings: [Hearing] = []
    @Relationship(deleteRule: .cascade, inverse: \AttachmentFolder.legalCase) var rootFolders: [AttachmentFolder] = []
    
    init(name: String, createDate: Date = Date(), caseType: String, caseNote: String = "", revenueCap: Double, costLimit: Double, isArchived: Bool = false) {
        self.name = name; self.createDate = createDate; self.caseType = caseType; self.caseNote = caseNote
        self.revenueCap = revenueCap; self.costLimit = costLimit; self.isArchived = isArchived
    }
    
    var displayEvents: [Hearing] {
        let pinned = hearings.filter { $0.isPinned }.sorted { $0.date < $1.date }
        if pinned.count >= 3 { return Array(pinned.prefix(3)) }
        
        let others = hearings.filter { !$0.isPinned && $0.date >= Date().addingTimeInterval(-86400) }
            .sorted { $0.date < $1.date }
        
        var result = pinned
        for item in others {
            if result.count >= 3 { break }
            if !result.contains(where: { $0.id == item.id }) { result.append(item) }
        }
        return result.sorted { $0.date < $1.date }
    }
    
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
