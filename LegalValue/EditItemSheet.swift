import SwiftUI
import SwiftData

struct EditItemSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // 从数据库获取用户自定义的标签
    @Query(sort: \FlowTag.order) private var allTags: [FlowTag]
    
    var itemToEdit: FlowItem?
    var onSave: (String, Date, ItemType, Double, String, IncomeCategory?) -> Void
    
    @State private var name: String = ""
    @State private var date: Date = Date()
    @State private var type: ItemType = .time
    @State private var valueString: String = ""
    @State private var note: String = ""
    
    // 收入类型选择 (默认为律师费)
    @State private var selectedIncomeCategory: IncomeCategory = .fee
    
    @State private var showAddTagSheet = false
    @State private var newTagName = ""
    @State private var newTagIcon = "tag.fill"

    let iconLibrary = [
        "doc.text.magnifyingglass", "pencil.and.outline", "building.columns.fill", "person.2.fill", "car.fill", "phone.fill", "bubble.left.and.bubble.right.fill", "folder.badge.plus",
        "airplane", "printer.fill", "fork.knife", "doc.text", "signature", "character.book.closed", "box.truck.badge.clock", "wineglass.fill",
        "yensign.circle.fill", "trophy.fill", "star.fill", "checkmark.seal.fill", "banknote.fill", "creditcard.fill", "gift.fill", "heart.fill"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 1. 类型切换
                HStack(spacing: 0) {
                    TypeSegment(title: "投入时间", type: .time, selected: type) { type = .time }
                    TypeSegment(title: "硬性支出", type: .cost, selected: type) { type = .cost }
                    TypeSegment(title: "实际回款", type: .income, selected: type) { type = .income }
                }
                .padding()
                .background(Color(uiColor: .systemGroupedBackground))
                
                // 1.5. 收入性质二级菜单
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
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                    .background(Color(uiColor: .systemGroupedBackground))
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                ScrollView {
                    VStack(spacing: 24) {
                        // 2. 数值输入卡片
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
                        
                        // 3. 详情表单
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
                        
                        // 4. 智能标签区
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
                                ForEach(smartDisplayTags, id: \.name) { tagData in
                                    Button {
                                        name = tagData.name
                                        let generator = UIImpactFeedbackGenerator(style: .light)
                                        generator.impactOccurred()
                                    } label: {
                                        VStack(spacing: 4) {
                                            Image(systemName: tagData.icon)
                                            Text(tagData.name)
                                        }
                                        .font(.system(size: 12))
                                        .frame(height: 50)
                                        .frame(maxWidth: .infinity)
                                        .background(name == tagData.name ? activeColor : Color.gray.opacity(0.1))
                                        .foregroundStyle(name == tagData.name ? .white : .primary)
                                        .cornerRadius(8)
                                    }
                                    // [核心修改] 长按删除功能
                                    .contextMenu {
                                        // 仅当该标签存在于 DB 且不是系统预设时，显示删除按钮
                                        if let existingTag = allTags.first(where: { $0.name == tagData.name }), !existingTag.isSystem {
                                            Button(role: .destructive) {
                                                modelContext.delete(existingTag)
                                                // 触觉反馈
                                                let generator = UINotificationFeedbackGenerator()
                                                generator.notificationOccurred(.success)
                                            } label: {
                                                Label("删除标签", systemImage: "trash")
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal)
                            .animation(.snappy, value: selectedIncomeCategory)
                            .animation(.snappy, value: type)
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
            .sheet(isPresented: $showAddTagSheet) {
                NavigationStack {
                    Form {
                        TextField("标签名称", text: $newTagName)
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
    
    // MARK: - 智能标签逻辑
    
    struct TagDisplayData {
        var name: String
        var icon: String
    }
    
    var smartDisplayTags: [TagDisplayData] {
        if type == .income {
            let presets = getIncomePresets(for: selectedIncomeCategory)
            let dbTags = allTags.filter { $0.type == .income }
            let dbDisplayTags = dbTags.compactMap { tag -> TagDisplayData? in
                if presets.contains(where: { $0.name == tag.name }) { return nil }
                return TagDisplayData(name: tag.name, icon: tag.icon)
            }
            return presets + dbDisplayTags
        } else {
            return allTags.filter { $0.type == type }.map { TagDisplayData(name: $0.name, icon: $0.icon) }
        }
    }
    
    func getIncomePresets(for category: IncomeCategory) -> [TagDisplayData] {
        switch category {
        case .fee:
            return [
                TagDisplayData(name: "首期款", icon: "1.circle.fill"),
                TagDisplayData(name: "进度款", icon: "banknote.fill"),
                TagDisplayData(name: "尾款", icon: "checkmark.circle.fill"),
                TagDisplayData(name: "全额", icon: "yensign.circle.fill")
            ]
        case .reimbursement:
            return [
                TagDisplayData(name: "差旅报销", icon: "airplane"),
                TagDisplayData(name: "交通费", icon: "car.fill"),
                TagDisplayData(name: "垫付返还", icon: "arrow.uturn.backward.circle.fill")
            ]
        case .bonus:
            return [
                TagDisplayData(name: "客户红包", icon: "heart.fill"),
                TagDisplayData(name: "胜诉奖励", icon: "trophy.fill"),
                TagDisplayData(name: "过节费", icon: "gift.fill")
            ]
        }
    }
    
    private func seedTagsIfEmpty() {
        if allTags.isEmpty {
            let defaults: [(String, String, ItemType)] = [
                ("阅卷", "doc.text.magnifyingglass", .time), ("起草", "pencil.and.outline", .time), ("开庭", "building.columns.fill", .time), ("会见", "person.2.fill", .time),
                ("差旅费", "airplane", .cost), ("打印费", "printer.fill", .cost), ("餐饮", "fork.knife", .cost),
                ("定金", "1.circle.fill", .income)
            ]
            for (n, i, t) in defaults {
                modelContext.insert(FlowTag(name: n, icon: i, type: t, isSystem: true))
            }
        }
    }
    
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
