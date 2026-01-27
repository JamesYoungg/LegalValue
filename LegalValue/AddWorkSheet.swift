import SwiftUI
import SwiftData

struct AddWorkSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // [收费逻辑变量]
    @Query private var allCases: [LegalCase]
    @AppStorage("isVIPUser") private var isVIPUser = false
    @State private var showLimitAlert = false
    
    // 读取配置的比例
    @AppStorage("commissionRate") private var commissionRate: Double = 0.0
    
    var caseToEdit: LegalCase?
    
    @State private var name: String = ""
    @State private var revenueCap: String = ""
    @State private var costLimit: String = ""
    
    private let standardTypes = ["民事", "刑事", "顾问", "非诉", "行政", "仲裁"]
    @State private var selectedType: String = "民事"
    @State private var customType: String = ""
    
    @State private var note: String = ""
    @State private var caseNumber: String = ""
    
    // 移除旧的 OCR 状态变量 (showFileImporter, showPhotoPicker 等)

    var body: some View {
        NavigationStack {
            Form {
                // MARK: - 核心信息区
                Section("基本信息") {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("案件名称 (必填)", text: $name)
                        Text("例如：张三诉李四民间借贷纠纷")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Picker("案件类型", selection: $selectedType) {
                        ForEach(standardTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                        Text("自定义...").tag("Custom")
                    }
                    
                    if selectedType == "Custom" {
                        TextField("请输入类型 (如: 劳动争议)", text: $customType)
                            .foregroundStyle(.blue)
                    }
                }
                
                
                // MARK: - 财务配置
                Section("财务信息") {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("合同总额", text: $revenueCap).keyboardType(.decimalPad)
                        Text("委托合同约定的律师费总额")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("支出上限", text: $costLimit).keyboardType(.decimalPad)
                        Text("设定办案成本红线，用于超支预警")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                // MARK: - 备注
                Section("备注") {
                    TextEditor(text: $note)
                        .frame(height: 80)
                        .overlay(
                            Text("可记录委托人联系方式或其他备忘...")
                                .foregroundStyle(.gray.opacity(0.5))
                                .padding(.top, 8)
                                .padding(.leading, 5)
                                .opacity(note.isEmpty ? 1 : 0)
                                .allowsHitTesting(false),
                            alignment: .topLeading
                        )
                }
            }
            .navigationTitle(caseToEdit == nil ? "新建工作" : "编辑工作")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() }.disabled(name.isEmpty) }
            }
            .alert("达到体验上限", isPresented: $showLimitAlert) {
                Button("确定", role: .cancel) { }
            } message: {
                Text("免费版仅支持录入 5 个案件。升级至 Pro 专业版解锁无限录入权限。")
            }
            .onAppear { loadData() }
        }
    }

    private func save() {
        // [拦截检查：新建案件且超过5个]
        if caseToEdit == nil && !isVIPUser && allCases.count >= 5 {
            showLimitAlert = true
            return
        }

        let finalType: String
        if selectedType == "Custom" {
            finalType = customType.isEmpty ? "其他" : customType
        } else {
            finalType = selectedType
        }
        
        let rev = Double(revenueCap) ?? 0
        let lim = Double(costLimit) ?? 0
        
        if let c = caseToEdit {
            c.name = name; c.caseType = finalType; c.revenueCap = rev; c.costLimit = lim
            c.caseNote = note; c.caseNumber = caseNumber
            // 编辑模式下不再处理 courtDate/courtLocation，交由日程模块统一管理
        } else {
            // MARK: - 新建逻辑
            let n = LegalCase(name: name, caseType: finalType, revenueCap: rev, costLimit: lim)
            n.caseNumber = caseNumber; n.caseNote = note
            // 新逻辑下，新建案件时不直接设置 courtDate，所有时间节点统一走 Hearing
            
            modelContext.insert(n)
            
            // 自动预提律所抽成
            if commissionRate > 0 && rev > 0 {
                let deduction = rev * commissionRate
                let ratePercent = Int(commissionRate * 100)
                
                let costItem = FlowItem(
                    date: Date(), // 记在当前
                    name: "律所管理费(预提)",
                    type: .cost,
                    value: deduction,
                    note: "自动生成：按合同额 ¥\(Int(rev)) 的 \(ratePercent)% 预提"
                )
                
                // 建立关联
                costItem.legalCase = n
                modelContext.insert(costItem)
                n.items.append(costItem)
            }
        }
        try? modelContext.save(); dismiss()
    }

    private func loadData() {
        guard let c = caseToEdit else { return }
        name = c.name
        revenueCap = c.revenueCap > 0 ? String(Int(c.revenueCap)) : ""
        costLimit = c.costLimit > 0 ? String(Int(c.costLimit)) : ""
        note = c.caseNote
        caseNumber = c.caseNumber
        
        if standardTypes.contains(c.caseType) {
            selectedType = c.caseType
        } else {
            selectedType = "Custom"
            customType = c.caseType
        }
    }
}
