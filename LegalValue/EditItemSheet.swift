import SwiftUI
import SwiftData

struct EditItemSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Query(sort: \FlowTag.order) private var allTags: [FlowTag]
    
    var itemToEdit: FlowItem?
    // [修改] 回调增加 incomeCategory
    var onSave: (String, Date, ItemType, Double, String, IncomeCategory?) -> Void
    
    @State private var name: String = ""
    @State private var date: Date = Date()
    @State private var type: ItemType = .time
    @State private var valueString: String = ""
    @State private var note: String = ""
    
    // [新增] 收入类型选择
    @State private var selectedIncomeCategory: IncomeCategory = .fee
    
    @State private var showAddTagSheet = false
    @State private var newTagName = ""
    @State private var newTagIcon = "tag.fill"

    let iconLibrary = [
        "doc.text.magnifyingglass", "pencil.and.outline", "building.columns.fill", "person.2.fill", "car.fill", "phone.fill", "bubble.left.and.bubble.right.fill", "folder.badge.plus",
        "airplane", "printer.fill", "fork.knife", "doc.text", "signature", "character.book.closed", "box.truck.badge.clock", "wineglass.fill",
        "yensign.circle.fill", "trophy.fill", "star.fill", "checkmark.seal.fill", "banknote.fill", "creditcard.fill"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 1. 类型切换 (你的设计)
                HStack(spacing: 0) {
                    TypeSegment(title: "投入时间", type: .time, selected: type) { type = .time }
                    TypeSegment(title: "硬性支出", type: .cost, selected: type) { type = .cost }
                    TypeSegment(title: "实际回款", type: .income, selected: type) { type = .income }
                }
                .padding()
                .background(Color(uiColor: .systemGroupedBackground))
                
                // [新增] 如果是收入，在这里插入选择器
                if type == .income {
                    HStack {
                        Text("款项性质:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Picker("", selection: $selectedIncomeCategory) {
                            ForEach(IncomeCategory.allCases) { cat in
                                Label(cat.rawValue, systemImage: cat.icon).tag(cat)
                            }
                        }
                        .pickerStyle(.segmented) // 或者 .menu 看你喜欢
                        .labelsHidden()
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                    .background(Color(uiColor: .systemGroupedBackground))
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                ScrollView {
                    VStack(spacing: 24) {
                        // 2. 数值大卡片 (你的设计)
                        VStack(spacing: 10) {
                            Text(unitText).font(.caption).foregroundStyle(.secondary)
                            TextField("0", text: $valueString)
                                .font(.system(size: 48, weight: .bold, design: .rounded))
                                .multilineTextAlignment(.center)
                                .keyboardType(.decimalPad)
                                .foregroundStyle(activeColor)
                        }
                        .padding(.vertical, 20)
                        .frame(maxWidth: .infinity)
                        .background(activeColor.opacity(0.05))
                        .cornerRadius(16)
                        .padding(.horizontal)
                        
                        // 3. 详情表单 (你的设计)
                        VStack(spacing: 0) {
                            HStack {
                                Image(systemName: "tag.fill").foregroundStyle(.gray)
                                TextField("事项名称", text: $name)
                            }
                            .padding().background(Color.white)
                            Divider().padding(.leading)
                            HStack {
                                Image(systemName: "square.and.pencil").foregroundStyle(.gray)
                                TextField("备注 (选填)", text: $note)
                            }
                            .padding().background(Color.white)
                            Divider().padding(.leading)
                            HStack {
                                Image(systemName: "calendar").foregroundStyle(.gray)
                                DatePicker("发生时间", selection: $date, displayedComponents: [.date, .hourAndMinute])
                                    .environment(\.locale, Locale(identifier: "zh_CN"))
                            }
                            .padding().background(Color.white)
                        }
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.2), lineWidth: 0.5))
                        .padding(.horizontal)
                        
                        // 4. 标签区 (你的设计)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("快速选择").font(.caption).bold().foregroundStyle(.secondary)
                                Spacer()
                                Button { showAddTagSheet = true } label: {
                                    Label("新增标签", systemImage: "plus.circle").font(.caption)
                                }
                            }
                            .padding(.horizontal)
                            
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 10) {
                                let tags = currentTags
                                ForEach(tags) { tag in
                                    Button {
                                        name = tag.name
                                        let generator = UIImpactFeedbackGenerator(style: .light)
                                        generator.impactOccurred()
                                    } label: {
                                        VStack(spacing: 4) {
                                            Image(systemName: tag.icon)
                                            Text(tag.name)
                                        }
                                        .font(.system(size: 12))
                                        .frame(height: 50)
                                        .frame(maxWidth: .infinity)
                                        .background(name == tag.name ? activeColor : Color.gray.opacity(0.1))
                                        .foregroundStyle(name == tag.name ? .white : .primary)
                                        .cornerRadius(8)
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle(itemToEdit == nil ? "记一笔" : "编辑")
            .navigationBarTitleDisplayMode(.inline)
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let value = Double(valueString), !name.isEmpty {
                            // [修改] 传递 category
                            let category = (type == .income) ? selectedIncomeCategory : nil
                            onSave(name, date, type, value, note, category)
                            dismiss()
                        }
                    }
                    .disabled(name.isEmpty || valueString.isEmpty)
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                seedTagsIfEmpty()
                if let item = itemToEdit {
                    name = item.name
                    date = item.date
                    type = item.type
                    valueString = String(format: "%.1f", item.value)
                    note = item.note
                    if let cat = item.incomeCategory { selectedIncomeCategory = cat }
                }
            }
            // 你的新增标签 sheet 代码保持不变...
            .sheet(isPresented: $showAddTagSheet) {
                // (保持你原有的新增标签逻辑)
                NavigationStack {
                    Form {
                        TextField("标签名称 (如: 查档)", text: $newTagName)
                        Section("选择图标") {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 10) {
                                ForEach(iconLibrary, id: \.self) { icon in
                                    Image(systemName: icon)
                                        .font(.title2)
                                        .frame(width: 44, height: 44)
                                        .background(newTagIcon == icon ? Color.blue.opacity(0.1) : Color.clear)
                                        .cornerRadius(8)
                                        .onTapGesture { newTagIcon = icon }
                                        .foregroundStyle(newTagIcon == icon ? .blue : .primary)
                                }
                            }
                            .padding(.vertical)
                        }
                    }
                    .navigationTitle("新增标签")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("取消") { showAddTagSheet = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("添加") {
                                let newTag = FlowTag(name: newTagName, icon: newTagIcon, type: type, order: 99)
                                modelContext.insert(newTag)
                                showAddTagSheet = false
                                newTagName = ""
                            }
                            .disabled(newTagName.isEmpty)
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }
    
    // ... 你的辅助函数 (seedTagsIfEmpty, currentTags 等) 保持不变 ...
    private func seedTagsIfEmpty() {
        if allTags.isEmpty {
            let defaults: [(String, String, ItemType)] = [
                ("阅卷", "doc.text.magnifyingglass", .time), ("起草", "pencil.and.outline", .time), ("开庭", "building.columns.fill", .time), ("会见", "person.2.fill", .time),
                ("差旅费", "airplane", .cost), ("打印费", "printer.fill", .cost), ("餐饮", "fork.knife", .cost),
                ("定金", "1.circle.fill", .income), ("汇款", "yensign.circle.fill", .income)
            ]
            for (n, i, t) in defaults {
                modelContext.insert(FlowTag(name: n, icon: i, type: t, isSystem: true))
            }
        }
    }
    
    var currentTags: [FlowTag] { allTags.filter { $0.type == type } }
    
    var unitText: String {
        switch type { case .time: return "时长 (h)"; case .cost: return "金额 (¥)"; case .income: return "入账 (¥)" }
    }
    var activeColor: Color {
        switch type { case .time: return .blue; case .cost: return .red; case .income: return .green }
    }
    
    struct TypeSegment: View {
        let title: String; let type: ItemType; let selected: ItemType; let action: () -> Void
        var body: some View {
            Button(action: action) {
                VStack(spacing: 6) {
                    Text(title).font(.system(size: 14, weight: type == selected ? .bold : .regular))
                        .foregroundStyle(type == selected ? .black : .gray)
                    Capsule().fill(type == selected ? Color.black : Color.clear).frame(height: 3).padding(.horizontal, 10)
                }.frame(maxWidth: .infinity).padding(.vertical, 8).background(Color(uiColor: .systemGroupedBackground))
            }
        }
    }
}
