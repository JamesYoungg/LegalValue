import SwiftUI

struct EditItemSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    // 如果是编辑模式，这个变量会有值；如果是新增模式，它是 nil
    var itemToEdit: FlowItem?
    
    // 回调闭包: 把填好的数据传回给父页面处理
    // 类似于 Python 的 callback function
    var onSave: (String, Date, ItemType, Double) -> Void
    
    // 表单状态
    @State private var name: String = ""
    @State private var date: Date = Date()
    @State private var type: ItemType = .time
    @State private var valueString: String = ""
    
    // 预设快捷标签
    let timeTags = ["阅卷", "起草", "开庭", "会见", "路途", "沟通"]
    let costTags = ["差旅费", "打印费", "餐饮", "分成", "翻译费"]

    var body: some View {
        NavigationStack {
            Form {
                // 1. 类型选择 (Tab切换)
                Section {
                    Picker("类型", selection: $type) {
                        Text("投入时间 (小时)").tag(ItemType.time)
                        Text("硬性支出 (金额)").tag(ItemType.cost)
                    }
                    .pickerStyle(.segmented)
                    // 当切换类型时，清空之前的快捷标签选择，防止逻辑混乱
                    .onChange(of: type) { oldValue, newValue in
                        if name.isEmpty || timeTags.contains(name) || costTags.contains(name) {
                            name = ""
                        }
                    }
                }
                
                // 2. 核心信息录入
                Section("详情") {
                    HStack {
                        // 根据类型显示不同的单位
                        Text(type == .time ? "时长 (小时)" : "金额 (元)")
                        TextField("0", text: $valueString)
                            .keyboardType(.decimalPad) // 数字键盘
                            .multilineTextAlignment(.trailing)
                    }
                    
                    HStack {
                        Text("事项")
                        TextField("做了什么？", text: $name)
                            .multilineTextAlignment(.trailing)
                    }
                    
                    // 完整的日期时间选择器
                    DatePicker("发生时间", selection: $date)
                }
                
                // 3. 快捷标签 (点击直接填入)
                Section("快捷标签") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            // 根据类型显示不同的标签组
                            ForEach(type == .time ? timeTags : costTags, id: \.self) { tag in
                                Button {
                                    name = tag // 点击标签，自动填入名称
                                } label: {
                                    Text(tag)
                                        .font(.caption)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.gray.opacity(0.1))
                                        .foregroundStyle(.primary)
                                        .cornerRadius(15)
                                }
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                }
            }
            .navigationTitle(itemToEdit == nil ? "录入流水" : "编辑流水")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let value = Double(valueString), !name.isEmpty {
                            // 调用回调函数，保存数据
                            onSave(name, date, type, value)
                            dismiss()
                        }
                    }
                    // 必填校验
                    .disabled(name.isEmpty || valueString.isEmpty)
                }
            }
            // onAppear: 页面显示时执行 (类似于 Python 的 __init__ 或 Vue 的 mounted)
            .onAppear {
                // 如果是编辑模式，把旧数据回填到输入框里
                if let item = itemToEdit {
                    name = item.name
                    date = item.date
                    type = item.type
                    valueString = String(format: "%.1f", item.value)
                }
            }
        }
    }
}
