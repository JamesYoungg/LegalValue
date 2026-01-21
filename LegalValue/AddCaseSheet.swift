import SwiftUI
import SwiftData

struct AddCaseSheet: View {
    @Environment(\.modelContext) private var modelContext
    // dismiss: 用于关闭当前弹窗
    @Environment(\.dismiss) private var dismiss

    // 表单数据的暂存区
    @State private var name: String = ""
    @State private var revenueCapString: String = "" // 输入框绑定的是字符串
    @State private var costLimitString: String = ""
    @State private var selectedType: String = "民事"
    @State private var createDate: Date = Date() // 默认为当前时间
    
    // 预设的案件类型
    let caseTypes = ["民事", "刑事", "非诉", "常法", "尽调"]

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("基本信息")) {
                    TextField("案件名称 (如: 张三借款纠纷)", text: $name)
                    
                    // 下拉选择器
                    Picker("案件类型", selection: $selectedType) {
                        ForEach(caseTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                    }
                    
                    // 日期选择器 (只显示日期，不显示时间)
                    DatePicker("立案时间", selection: $createDate, displayedComponents: [.date])
                }
                
                Section(header: Text("预算锚定")) {
                    HStack {
                        Text("代理费总额")
                        Spacer()
                        // keyboardType(.numberPad): 弹出数字键盘
                        TextField("¥", text: $revenueCapString)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    
                    HStack {
                        Text("硬成本红线")
                        Spacer()
                        TextField("¥", text: $costLimitString)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(.red) // 红色警示文字
                    }
                }
            }
            .navigationTitle("新建案件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") {
                        saveCase()
                    }
                    // 只有当名字和代理费都填了，按钮才可用
                    .disabled(name.isEmpty || revenueCapString.isEmpty)
                }
            }
        }
    }
    
    // 保存逻辑
    private func saveCase() {
        // 将字符串转为 Double，如果转换失败则默认为 0
        let revenue = Double(revenueCapString) ?? 0
        let costLimit = Double(costLimitString) ?? 0
        
        let newCase = LegalCase(
            name: name,
            createDate: createDate,
            revenueCap: revenue,
            costLimit: costLimit,
            caseType: selectedType
        )
        
        // 插入数据库
        modelContext.insert(newCase)
        // 关闭弹窗
        dismiss()
    }
}
