import SwiftUI
import SwiftData
import PhotosUI

// MARK: - 基础枚举
enum InvoiceSortOption {
    case dateDesc, dateAsc, amountDesc, amountAsc
}

struct InvoiceManagerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allInvoices: [InvoiceItem]
    @AppStorage("invoiceValidityDays") private var validityDays: Int = 180
    
    // 状态控制
    @State private var showSettingsSheet = false
    @State private var showImportSheet = false
    @State private var showSmartPickSheet = false
    @State private var editingInvoice: InvoiceItem?
    
    // 筛选与搜索
    @State private var selectedSegment = 0 // 0: 票据池, 1: 已核销
    @State private var searchText = ""
    @State private var sortOption: InvoiceSortOption = .dateDesc
    
    // 统一配色
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    // 计算属性
    var unusedInvoices: [InvoiceItem] { allInvoices.filter { $0.status == .unused } }
    var usedInvoices: [InvoiceItem] { allInvoices.filter { $0.status == .used } }
    
    var totalUnusedAmount: Double { unusedInvoices.reduce(0) { $0 + $1.amount } }
    var expiringCount: Int { unusedInvoices.filter { $0.checkExpiry(validDays: validityDays) }.count }
    
    // 核心过滤逻辑：状态 -> 搜索 -> 排序
    var filteredInvoices: [InvoiceItem] {
        let baseList = (selectedSegment == 0 ? unusedInvoices : usedInvoices)
        
        // 1. 搜索
        let searchedList = searchText.isEmpty ? baseList : baseList.filter {
            $0.sellerName.localizedCaseInsensitiveContains(searchText) ||
            $0.category.localizedCaseInsensitiveContains(searchText) ||
            String($0.amount).contains(searchText)
        }
        
        // 2. 排序
        return searchedList.sorted {
            switch sortOption {
            case .dateDesc: return $0.issueDate > $1.issueDate
            case .dateAsc: return $0.issueDate < $1.issueDate
            case .amountDesc: return $0.amount > $1.amount
            case .amountAsc: return $0.amount < $1.amount
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // MARK: - 1. 资产概览卡片
                    AssetHeaderCard(
                        totalAmount: totalUnusedAmount,
                        expiringCount: expiringCount,
                        onSmartPick: { showSmartPickSheet = true }
                    )
                    .padding(.horizontal)
                    .padding(.top, 10)
                    
                    // MARK: - 2. 功能操作区 (设置 & 录入)
                    HStack(spacing: 12) {
                        Button { showSettingsSheet = true } label: {
                            ActionBubbleCard(
                                icon: "gearshape.fill",
                                iconColor: .gray,
                                title: "规则设置",
                                subtitle: "有效期与预警"
                            )
                        }
                        
                        Button { showImportSheet = true } label: {
                            ActionBubbleCard(
                                icon: "plus.circle.fill",
                                iconColor: carbonBlack,
                                title: "录入发票",
                                subtitle: "拍照或扫码"
                            )
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 16)
                    
                    // MARK: - 3. 筛选与排序栏
                    VStack(spacing: 0) {
                        HStack {
                            // 分段控制器
                            Picker("", selection: $selectedSegment) {
                                Text("票据池 (\(unusedInvoices.count))").tag(0)
                                Text("已核销 (\(usedInvoices.count))").tag(1)
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 200)
                            
                            Spacer()
                            
                            // 排序菜单
                            Menu {
                                Picker("排序方式", selection: $sortOption) {
                                    Label("按日期 (新→旧)", systemImage: "arrow.down").tag(InvoiceSortOption.dateDesc)
                                    Label("按日期 (旧→新)", systemImage: "arrow.up").tag(InvoiceSortOption.dateAsc)
                                    Label("按金额 (高→低)", systemImage: "yensign.circle").tag(InvoiceSortOption.amountDesc)
                                    Label("按金额 (低→高)", systemImage: "yensign.circle").tag(InvoiceSortOption.amountAsc)
                                }
                            } label: {
                                Image(systemName: "arrow.up.arrow.down.circle")
                                    .font(.title3)
                                    .foregroundStyle(carbonBlack)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 10)
                        
                        Divider()
                    }
                    .background(Color(uiColor: .systemGroupedBackground)) // 保持背景色一致
                    
                    // MARK: - 4. 列表区域
                    if filteredInvoices.isEmpty {
                        ContentUnavailableView(
                            searchText.isEmpty ? "暂无数据" : "无搜索结果",
                            systemImage: "doc.text.magnifyingglass",
                            description: Text(searchText.isEmpty ? "点击“录入发票”添加第一张" : "换个关键词试试")
                        )
                        .padding(.top, 40)
                        Spacer()
                    } else {
                        List {
                            ForEach(filteredInvoices) { invoice in
                                NavigationLink(destination: InvoiceDetailView(invoice: invoice)) {
                                    InvoiceRow(invoice: invoice, validityDays: validityDays)
                                        .opacity(selectedSegment == 1 ? 0.6 : 1.0) // 已核销稍微变淡
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { deleteInvoice(invoice) } label: { Label("删除", systemImage: "trash") }
                                    Button { editingInvoice = invoice } label: { Label("编辑", systemImage: "pencil") }.tint(.blue)
                                    Button { toggleStatus(invoice) } label: {
                                        Label(selectedSegment == 0 ? "核销" : "撤回", systemImage: selectedSegment == 0 ? "checkmark.circle" : "arrow.uturn.backward")
                                    }.tint(.orange)
                                }
                            }
                        }
                        .listStyle(.plain)
                        // 让 List 背景透明，露出底色
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            // ✅ 新增：原生搜索框
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索发票名称、类别或金额")
            .sheet(isPresented: $showImportSheet) { InvoiceImportSheet() }
            .sheet(isPresented: $showSmartPickSheet) { SmartPickView(targetAmount: 5000) }
            .sheet(isPresented: $showSettingsSheet) {
                ValiditySettingSheet(days: $validityDays).presentationDetents([.height(350)])
            }
            .sheet(item: $editingInvoice) { invoice in
                InvoiceEditSheet(invoice: invoice)
            }
        }
    }
    
    // MARK: - 逻辑方法
    func deleteInvoice(_ item: InvoiceItem) { withAnimation { modelContext.delete(item) } }
    func toggleStatus(_ item: InvoiceItem) { withAnimation { item.status = (item.status == .unused) ? .used : .unused } }
}

// MARK: - 🧩 组件：资产概览卡片
struct AssetHeaderCard: View {
    let totalAmount: Double
    let expiringCount: Int
    var onSmartPick: () -> Void
    
    var body: some View {
        HStack(alignment: .center) {
            // 左侧：金额
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "lock.open.fill").font(.caption).foregroundStyle(.blue)
                    Text("可用报销额度").font(.caption).bold().foregroundStyle(.secondary)
                }
                Text("¥\(Int(totalAmount).formatted())")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
            }
            
            Spacer()
            
            // 右侧：智能操作
            VStack(alignment: .trailing, spacing: 8) {
                Button(action: onSmartPick) {
                    HStack(spacing: 4) {
                        Image(systemName: "wand.and.stars")
                        Text("一键凑单")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.blue)
                    .clipShape(Capsule())
                }
                
                if expiringCount > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text("\(expiringCount)张即将过期")
                    }
                    .font(.caption2)
                    .foregroundStyle(.orange)
                }
            }
        }
        .padding(20)
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
}

// MARK: - 🧩 组件：功能气泡卡片 (ActionBubbleCard)
struct ActionBubbleCard: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 12) {
            // 图标底托
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.1))
                    .frame(width: 40, height: 40)
                
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(iconColor)
            }
            
            // 文字信息
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            
            Spacer()
        }
        .padding(12)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.03), radius: 6, x: 0, y: 3)
    }
}

// MARK: - 🧩 组件：列表行 (InvoiceRow)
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
    
    var isExpiring: Bool {
        invoice.checkExpiry(validDays: validityDays)
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // 图标
            ZStack {
                Color.gray.opacity(0.08)
                Image(systemName: iconName)
                    .foregroundStyle(.blue)
            }
            .frame(width: 44, height: 44)
            .cornerRadius(10)
            
            // 信息
            VStack(alignment: .leading, spacing: 4) {
                Text(invoice.sellerName.isEmpty ? "未命名发票" : invoice.sellerName)
                    .font(.subheadline).bold()
                    .lineLimit(1)
                
                HStack(spacing: 6) {
                    Text(invoice.category)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1))
                        .foregroundStyle(.blue)
                        .cornerRadius(4)
                    
                    Text(invoice.issueDate.formatted(date: .numeric, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    if isExpiring {
                        Text("即将过期")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.red)
                    }
                }
            }
            
            Spacer()
            
            // 金额
            Text("¥\(String(format: "%.2f", invoice.amount))")
                .font(.headline)
                .monospaced()
                .foregroundStyle(isExpiring ? .orange : .primary)
        }
        .padding(.vertical, 6)
    }
}

// MARK: - 设置页 (ValiditySettingSheet)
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
                        Button { withAnimation { days = preset } } label: {
                            VStack(spacing: 4) {
                                Text("\(preset)天").font(.title3).bold()
                                Text(desc(preset)).font(.caption)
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
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
        switch d { case 90: return "约3个月"; case 180: return "约半年"; case 365: return "约一年"; default: return "" }
    }
}
