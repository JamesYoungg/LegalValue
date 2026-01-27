import SwiftUI
import SwiftData

struct InvoiceEditSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // 使用 @Bindable 直接关联数据库对象
    @Bindable var invoice: InvoiceItem
    
    var body: some View {
        NavigationStack {
            Form {
                Section("发票核心信息") {
                    // ✅ 修正：使用 sellerName 且确保不传递 nil
                    TextField("销售方/商户名称", text: $invoice.sellerName)
                    
                    HStack {
                        Text("金额")
                        Spacer()
                        TextField("0.00", value: $invoice.amount, format: .currency(code: "CNY"))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    
                    TextField("发票号码", text: $invoice.invoiceNumber)
                    TextField("类目", text: $invoice.category)
                    
                    // ✅ 修正：使用 issueDate
                    DatePicker("开票日期", selection: $invoice.issueDate, displayedComponents: .date)
                }
                
                Section("状态") {
                    Picker("当前状态", selection: $invoice.status) {
                        ForEach(InvoiceStatus.allCases, id: \.self) { status in
                            Text(status.rawValue).tag(status)
                        }
                    }
                }
                
                Section("其他备注") {
                    // ✅ 修复 nil 报错：直接赋值 $0，不使用 nil
                    TextField("添加备注信息...", text: Binding(
                        get: { invoice.note ?? "" },
                        set: { invoice.note = $0 }
                    ), axis: .vertical)
                    .lineLimit(3...5)
                }
                
                Section {
                    Button(role: .destructive) {
                        modelContext.delete(invoice)
                        try? modelContext.save()
                        dismiss()
                    } label: {
                        HStack {
                            Spacer()
                            Text("删除这张发票")
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("编辑发票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        try? modelContext.save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}
