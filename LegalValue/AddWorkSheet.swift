import SwiftUI

struct AddWorkSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    var caseToEdit: LegalCase? // 如果是编辑模式，传入该对象
    
    @State private var name: String = ""
    @State private var revenueCap: String = ""
    @State private var costLimit: String = ""
    @State private var selectedType: String = "民事"
    @State private var customType: String = "" // 自定义类型输入
    @State private var isCustomType = false
    @State private var note: String = ""
    
    // 预设类型
    let defaultTypes = ["民事", "刑事", "顾问", "非诉", "行政", "仲裁"]
    
    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("案件/项目名称", text: $name)
                    
                    // 类型选择器
                    Picker("案件类型", selection: $selectedType) {
                        ForEach(defaultTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                        Text("自定义...").tag("Custom")
                    }
                    .onChange(of: selectedType) { _, newValue in
                        withAnimation { isCustomType = (newValue == "Custom") }
                    }
                    
                    if isCustomType {
                        TextField("输入自定义类型 (如: 破产、知产)", text: $customType)
                            .foregroundStyle(.blue)
                    }
                }
                
                Section("财务预算") {
                    TextField("合同总额 (预估收入)", text: $revenueCap)
                        .keyboardType(.decimalPad)
                    TextField("成本红线 (最高支出)", text: $costLimit)
                        .keyboardType(.decimalPad)
                }
                
                Section("备注") {
                    TextEditor(text: $note)
                        .frame(height: 80)
                }
            }
            .navigationTitle(caseToEdit == nil ? "新建工作" : "编辑工作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.isEmpty || (isCustomType && customType.isEmpty))
                }
            }
            .onAppear {
                if let c = caseToEdit {
                    name = c.name
                    revenueCap = String(Int(c.revenueCap))
                    costLimit = String(Int(c.costLimit))
                    note = c.caseNote
                    if defaultTypes.contains(c.caseType) {
                        selectedType = c.caseType
                    } else {
                        selectedType = "Custom"
                        customType = c.caseType
                        isCustomType = true
                    }
                }
            }
        }
    }
    
    private func save() {
        let finalType = isCustomType ? customType : selectedType
        let revenue = Double(revenueCap) ?? 0
        let limit = Double(costLimit) ?? 0
        
        if let c = caseToEdit {
            c.name = name
            c.caseType = finalType
            c.revenueCap = revenue
            c.costLimit = limit
            c.caseNote = note
        } else {
            let newCase = LegalCase(
                name: name,
                createDate: Date(),
                caseType: finalType,
                caseNote: note,
                revenueCap: revenue,
                costLimit: limit,
                isArchived: false
            )
            modelContext.insert(newCase)
        }
        
        try? modelContext.save()
        dismiss()
    }
}
