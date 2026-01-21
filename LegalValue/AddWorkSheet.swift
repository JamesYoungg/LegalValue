import SwiftUI
import SwiftData

struct AddWorkSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    // [新增] 可选参数：如果有值，则是编辑模式；如果是 nil，则是新增模式
    var caseToEdit: LegalCase?

    @State private var name: String = ""
    @State private var selectedType: String = "民事"
    @State private var createDate: Date = Date()
    @State private var note: String = ""
    @State private var revenueCapString: String = ""
    @State private var costLimitString: String = ""
    
    let caseTypes = ["民事", "刑事", "非诉", "常法", "尽调", "顾问"]

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Label("基本信息", systemImage: "doc.text.fill")) {
                    TextField("工作名称", text: $name)
                    Picker("工作类型", selection: $selectedType) {
                        ForEach(caseTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                    }
                    DatePicker("开始时间", selection: $createDate, displayedComponents: [.date])
                    TextField("备注 (选填)", text: $note, axis: .vertical).lineLimit(2...4)
                }
                
                Section(header: Label("预算锚定", systemImage: "chart.line.uptrend.xyaxis")) {
                    HStack {
                        Image(systemName: "yensign.circle")
                        Text("合同/预算金额")
                        Spacer()
                        TextField("0", text: $revenueCapString)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    HStack {
                        Image(systemName: "exclamationmark.shield")
                            .foregroundStyle(.red)
                        Text("硬成本红线")
                        Spacer()
                        TextField("0", text: $costLimitString)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(caseToEdit == nil ? "新增工作" : "编辑工作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { saveWork() }
                    .disabled(name.isEmpty || revenueCapString.isEmpty)
                }
            }
            .onAppear {
                // 如果是编辑模式，回填数据
                if let c = caseToEdit {
                    name = c.name
                    selectedType = c.caseType
                    createDate = c.createDate
                    note = c.caseNote
                    revenueCapString = String(Int(c.revenueCap))
                    costLimitString = String(Int(c.costLimit))
                }
            }
        }
    }
    
    private func saveWork() {
        let revenue = Double(revenueCapString) ?? 0
        let costLimit = Double(costLimitString) ?? 0
        
        if let c = caseToEdit {
            // 更新逻辑
            c.name = name
            c.caseType = selectedType
            c.createDate = createDate
            c.caseNote = note
            c.revenueCap = revenue
            c.costLimit = costLimit
        } else {
            // 新增逻辑
            let newCase = LegalCase(
                name: name,
                createDate: createDate,
                caseType: selectedType,
                caseNote: note,
                revenueCap: revenue,
                costLimit: costLimit,
                isArchived: false
            )
            modelContext.insert(newCase)
        }
        dismiss()
    }
}
