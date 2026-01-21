import SwiftUI
import SwiftData

struct ReceiptView: View {
    // @Bindable: 数据绑定
    // 这里接收从首页传过来的 legalCase 对象。
    // 如果在这里修改了 legalCase (比如增加了一条流水)，数据库会自动更新。
    @Bindable var legalCase: LegalCase
    @Environment(\.modelContext) private var modelContext
    
    @State private var showEntrySheet = false
    @State private var editingItem: FlowItem? // 记录当前正在编辑哪一条
    
    // 定义设计规范颜色 (灰、黑、红)
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.95)
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let stampRed = Color(red: 0.84, green: 0.0, blue: 0.08)

    var body: some View {
        ZStack {
            // 1. 背景铺满热敏纸灰色
            paperWhite.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // 2. 小票头部 (显示案件名、日期)
                receiptHeader
                
                // 3. 锯齿分割线 (视觉装饰)
                jaggedLine
                
                // 4. 可滚动的流水列表
                ScrollView {
                    VStack(spacing: 12) {
                        // 排序逻辑: 按日期正序排列 (最早的在上面，像打印机一样)
                        let sortedItems = legalCase.items.sorted { $0.date < $1.date }
                        
                        ForEach(sortedItems) { item in
                            // 调用下方的子视图组件
                            FlowItemRow(item: item, black: carbonBlack, red: stampRed)
                                .contentShape(Rectangle()) // 增大点击热区
                                .onTapGesture {
                                    // 点击某一行 -> 将其赋值给 editingItem -> 触发编辑弹窗
                                    editingItem = item
                                }
                                .contextMenu {
                                    // 长按菜单 -> 删除
                                    Button(role: .destructive) {
                                        deleteItem(item)
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 100) // 底部留白，防止被按钮遮挡
                }
            }
        }
        // 底部悬浮按钮: "录入流水"
        .overlay(alignment: .bottom) {
            Button(action: { showEntrySheet = true }) {
                HStack {
                    Image(systemName: "plus")
                    Text("录入流水")
                        .font(.system(.headline, design: .monospaced))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(carbonBlack)
                .clipShape(Capsule())
                .shadow(radius: 4, y: 2)
            }
            .padding(.bottom, 20)
        }
        .navigationTitle("") // 隐藏系统默认标题，用我们自定义的 Header
        .navigationBarTitleDisplayMode(.inline)
        
        // 弹窗 1: 新增流水
        .sheet(isPresented: $showEntrySheet) {
            EditItemSheet(itemToEdit: nil) { name, date, type, value in
                addItem(name: name, date: date, type: type, value: value)
            }
            .presentationDetents([.medium]) // 半屏显示
        }
        
        // 弹窗 2: 编辑流水 (当 editingItem 有值时自动弹出)
        .sheet(item: $editingItem) { item in
            EditItemSheet(itemToEdit: item) { name, date, type, value in
                updateItem(item, name: name, date: date, type: type, value: value)
            }
            .presentationDetents([.medium])
        }
    }
    
    // MARK: - 逻辑处理函数
    
    func addItem(name: String, date: Date, type: ItemType, value: Double) {
        let newItem = FlowItem(date: date, name: name, type: type, value: value)
        // 只要把新 Item 加到数组里，SwiftData 会自动处理数据库插入
        legalCase.items.append(newItem)
    }
    
    func updateItem(_ item: FlowItem, name: String, date: Date, type: ItemType, value: Double) {
        // 直接修改对象属性，SwiftData 自动保存
        item.name = name; item.date = date; item.type = type; item.value = value
    }
    
    func deleteItem(_ item: FlowItem) {
        if let index = legalCase.items.firstIndex(of: item) {
            legalCase.items.remove(at: index)
            modelContext.delete(item)
        }
    }
    
    // MARK: - 子视图组件
    
    var receiptHeader: some View {
        VStack(spacing: 8) {
             Text(legalCase.name)
                 .font(.system(.title2, design: .monospaced)) // 等宽字体
                 .fontWeight(.bold)
                 .foregroundStyle(carbonBlack)
             
            // 日期格式化: 2026年1月21日
            Text(legalCase.createDate.formatted(date: .long, time: .omitted))
                 .font(.system(.caption, design: .monospaced))
                 .foregroundStyle(.secondary)
             
            Divider().background(carbonBlack)
             
             HStack {
                 VStack(alignment: .leading) {
                     Text("代理费总额")
                         .font(.system(size: 10, design: .monospaced))
                         .foregroundStyle(.secondary)
                     Text("¥\(Int(legalCase.revenueCap))")
                         .font(.system(.body, design: .monospaced))
                         .fontWeight(.bold)
                 }
                 Spacer()
                 VStack(alignment: .trailing) {
                     Text("硬成本红线")
                         .font(.system(size: 10, design: .monospaced))
                         .foregroundStyle(.secondary)
                     Text("¥\(Int(legalCase.costLimit))")
                         .font(.system(.body, design: .monospaced))
                         .fontWeight(.bold)
                         .foregroundStyle(stampRed)
                 }
             }
         }
         .padding(20)
         .background(paperWhite)
    }

    // 绘制锯齿线的代码
    var jaggedLine: some View {
        Rectangle()
            .fill(paperWhite)
            .frame(height: 10)
            .overlay(
                // Path: 自定义绘图路径
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 5))
                    path.addLine(to: CGPoint(x: 400, y: 5))
                }
                .stroke(style: StrokeStyle(lineWidth: 1, dash: [4])) // 虚线样式
                .foregroundStyle(Color.gray.opacity(0.5))
            )
    }
}

// 单行流水组件 (每一行长什么样)
struct FlowItemRow: View {
    let item: FlowItem
    let black: Color
    let red: Color
    
    var body: some View {
        HStack(alignment: .center) {
            // 左侧: 日期与时间
            VStack(alignment: .trailing, spacing: 2) {
                // 上面: 年月日 (如 2026/01/21)
                Text(item.date.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits)))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                
                // 下面: 时间 (如 14:30)
                Text(item.date.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(black.opacity(0.8))
            }
            .frame(width: 80, alignment: .trailing) // 固定宽度，保证对齐
            
            // 中间: 内容胶囊 (时间) 或 空心框 (成本)
            if item.type == .time {
                // 黑色实心胶囊
                HStack {
                    Text(item.name)
                        .lineLimit(1)
                    Spacer()
                    Text("\(String(format: "%.1f", item.value))h")
                }
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(.white) // 白字
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(black) // 黑底
                .clipShape(Capsule()) // 胶囊形状
            } else {
                // 红色空心框
                HStack {
                    Text(item.name)
                        .lineLimit(1)
                    Spacer()
                    Text("-¥\(Int(item.value))")
                }
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(red) // 红字
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .overlay(
                    // 红色边框
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(red, lineWidth: 1.5)
                )
            }
        }
        .padding(.horizontal, 20)
    }
}
