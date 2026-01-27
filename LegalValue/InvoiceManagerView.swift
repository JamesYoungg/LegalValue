import SwiftUI
import SwiftData
import PhotosUI

struct InvoiceManagerView: View {
    @Environment(\.modelContext) private var modelContext
    
    // 基础查询
    @Query(sort: \InvoiceItem.issueDate, order: .reverse)
    private var allInvoices: [InvoiceItem]
    
    // 用户设置：发票有效期
    @AppStorage("invoiceValidityDays") private var validityDays: Int = 180
    @State private var showSettingsSheet = false
    
    // 内存过滤
    var unusedInvoices: [InvoiceItem] { allInvoices.filter { $0.status == .unused } }
    var usedInvoices: [InvoiceItem] { allInvoices.filter { $0.status == .used } }
    
    @State private var selectedSegment = 0
    @State private var showImportSheet = false
    @State private var showSmartPickSheet = false
    
    // 用于记录当前正在编辑的发票
    @State private var editingInvoice: InvoiceItem?
    
    // 统计
    var totalUnusedAmount: Double { unusedInvoices.reduce(0) { $0 + $1.amount } }
    var expiringCount: Int { unusedInvoices.filter { $0.checkExpiry(validDays: validityDays) }.count }
    
    // 统一配色
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
                
                VStack(spacing: 0) {
                    assetHeader
                    
                    Picker("", selection: $selectedSegment) {
                        Text("票据池 (\(unusedInvoices.count))").tag(0)
                        Text("已核销 (\(usedInvoices.count))").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding()
                    
                    List {
                        if selectedSegment == 0 {
                            // --- 分段 1: 票据池 (未使用) ---
                            ForEach(unusedInvoices) { invoice in
                                NavigationLink(destination: InvoiceDetailView(invoice: invoice)) {
                                    InvoiceRow(invoice: invoice, validityDays: validityDays)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { deleteInvoice(invoice) } label: { Label("删除", systemImage: "trash") }
                                    
                                    Button {
                                        editingInvoice = invoice
                                    } label: {
                                        Label("编辑", systemImage: "pencil")
                                    }
                                    .tint(.orange)
                                    
                                    Button { toggleStatus(invoice) } label: { Label("标记已用", systemImage: "checkmark.circle") }.tint(.green)
                                }
                            }
                        } else {
                            // --- 分段 2: 已核销 (已使用) ---
                            ForEach(usedInvoices) { invoice in
                                NavigationLink(destination: InvoiceDetailView(invoice: invoice)) {
                                    InvoiceRow(invoice: invoice, validityDays: validityDays).opacity(0.6)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        deleteInvoice(invoice)
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                    
                                    Button {
                                        editingInvoice = invoice
                                    } label: {
                                        Label("编辑", systemImage: "pencil")
                                    }
                                    .tint(.blue)
                                    
                                    Button {
                                        toggleStatus(invoice)
                                    } label: {
                                        Label("撤回", systemImage: "arrow.uturn.backward")
                                    }
                                    .tint(.orange)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("票据助手")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // MARK: - 左侧：设置按钮 (图标+文字)
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettingsSheet = true } label: {
                        InvoiceToolButton(icon: "gearshape", text: "设置")
                    }
                    .foregroundStyle(carbonBlack)
                }
                
                // MARK: - 右侧：录入按钮 (图标+文字)
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showImportSheet = true } label: {
                        InvoiceToolButton(icon: "plus.circle.fill", text: "录入")
                    }
                    .foregroundStyle(carbonBlack)
                }
            }
            .sheet(isPresented: $showImportSheet) { InvoiceImportSheet() }
            .sheet(isPresented: $showSmartPickSheet) { SmartPickView(targetAmount: 5000) }
            .sheet(isPresented: $showSettingsSheet) {
                ValiditySettingSheet(days: $validityDays)
                    .presentationDetents([.height(350)])
            }
            .sheet(item: $editingInvoice) { invoice in
                InvoiceEditSheet(invoice: invoice)
            }
        }
    }
    
    var assetHeader: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "lock.open.fill").font(.caption).foregroundStyle(.blue)
                    Text("可用额度").font(.caption).bold().foregroundStyle(.secondary)
                }
                Text("¥\(Int(totalUnusedAmount).formatted())")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color.white)
            .cornerRadius(16)
            
            VStack(spacing: 12) {
                Button { showSmartPickSheet = true } label: {
                    HStack { Image(systemName: "wand.and.stars"); Text("一键凑单") }
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(Color.blue).cornerRadius(10)
                }
                if expiringCount > 0 {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        Text("\(expiringCount)张即将过期").font(.caption2).foregroundStyle(.orange)
                    }
                }
            }
            .frame(width: 120)
        }
        .padding()
    }
    
    // MARK: - 逻辑操作
    func deleteInvoice(_ item: InvoiceItem) {
        withAnimation {
            modelContext.delete(item)
        }
    }
    
    func toggleStatus(_ item: InvoiceItem) {
        withAnimation {
            item.status = (item.status == .unused) ? .used : .unused
        }
    }
}

// MARK: - 私有辅助组件 (防止与其他文件冲突)
private struct InvoiceToolButton: View {
    let icon: String
    let text: String
    
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .frame(height: 18)
            Text(text)
                .font(.system(size: 9))
                .padding(.top, 1)
                .fixedSize()
        }
        .frame(width: 36, height: 32)
        .contentShape(Rectangle())
    }
}

// MARK: - 子视图组件
struct InvoiceRow: View {
    let invoice: InvoiceItem
    let validityDays: Int
    
    var iconName: String {
        switch invoice.category {
        case "餐饮": return "fork.knife"
        case "交通": return "car.fill"
        case "住宿": return "bed.double.fill"
        default: return "doc.text"
        }
    }
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Color.gray.opacity(0.1)
                Image(systemName: iconName).foregroundStyle(.blue)
            }
            .frame(width: 48, height: 48).cornerRadius(8)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(invoice.sellerName).font(.subheadline).bold().lineLimit(1)
                HStack {
                    Text(invoice.category)
                        .font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1)).foregroundStyle(.blue).cornerRadius(4)
                    
                    Text(invoice.issueDate.formatted(date: .numeric, time: .omitted))
                        .font(.caption).foregroundStyle(.secondary)
                    
                    if invoice.checkExpiry(validDays: validityDays) {
                        Text("快过期").font(.caption2).foregroundStyle(.red)
                    }
                }
            }
            Spacer()
            Text("¥\(String(format: "%.2f", invoice.amount))").font(.headline).monospaced()
        }
        .padding(.vertical, 4)
    }
}

struct ValiditySettingSheet: View {
    @Binding var days: Int
    @Environment(\.dismiss) var dismiss
    
    let presets = [90, 180, 365]
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text("设置票据有效期").font(.headline)
                
                HStack(spacing: 12) {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            withAnimation { days = preset }
                        } label: {
                            VStack(spacing: 4) {
                                Text("\(preset)天")
                                    .font(.title3).bold()
                                Text(desc(preset))
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(days == preset ? Color.blue : Color.gray.opacity(0.1))
                            .foregroundStyle(days == preset ? .white : .primary)
                            .cornerRadius(12)
                        }
                    }
                }
                .padding(.horizontal)
                
                HStack {
                    Text("自定义天数")
                    Spacer()
                    TextField("天数", value: $days, format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .frame(width: 80, height: 36)
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(8)
                }
                .padding(.horizontal, 24)
                
                Text("系统将根据此设置，自动标记即将过期的发票（提前30天预警），并在智能凑单时优先推荐。")
                    .font(.caption).foregroundStyle(.secondary)
                    .padding(.horizontal, 24)
                
                Spacer()
                
                Button("完成") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .padding(.bottom)
            }
            .padding(.top, 30)
        }
    }
    
    func desc(_ d: Int) -> String {
        switch d {
        case 90: return "约3个月"
        case 180: return "约半年"
        case 365: return "约一年"
        default: return ""
        }
    }
}
