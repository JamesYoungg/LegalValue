import SwiftUI
import SwiftData
import PhotosUI
import PDFKit

struct ScheduleTab: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Hearing.date, order: .forward) private var allHearings: [Hearing]
    @Query(filter: #Predicate<LegalCase> { !$0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var activeCases: [LegalCase]
    
    @State private var selectedDate: Date = Date()
    @State private var showAddSheet = false
    @State private var filterType: EventType? = nil
    @State private var isCalendarExpanded = false
    
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.97)
    
    // 数据源逻辑
    var urgentEvents: [Hearing] {
        let now = Date()
        let oneMonthLater = Calendar.current.date(byAdding: .month, value: 1, to: now)!
        return allHearings.filter { $0.date >= now && $0.date <= oneMonthLater && $0.result == nil }
    }
    var selectedDayEvents: [Hearing] { allHearings.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) } }
    var filteredAllEvents: [Hearing] {
        if let type = filterType { return allHearings.filter { $0.type == type } }
        return allHearings
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                paperWhite.ignoresSafeArea()
                VStack(spacing: 0) {
                    // 头部卡片：包含日期选择、展开控制和新增按钮
                    CompactCalendarCard(
                        selectedDate: $selectedDate,
                        isExpanded: $isCalendarExpanded,
                        showAddSheet: $showAddSheet, // 传递新增事件
                        events: allHearings
                    )
                    .padding(.horizontal).padding(.top, 10).padding(.bottom, 16).zIndex(1)
                    
                    ScrollView {
                        VStack(spacing: 20) {
                            // 1. 今日安排
                            VStack(spacing: 0) {
                                HStack {
                                    Label(isToday(selectedDate) ? "今日安排" : selectedDate.formatted(.dateTime.month().day()), systemImage: "clock.fill").font(.headline).foregroundStyle(carbonBlack)
                                    Spacer()
                                    if !isToday(selectedDate) { Button("回到今天") { withAnimation { selectedDate = Date() } }.font(.caption).bold().foregroundStyle(.blue) }
                                }.padding(16)
                                
                                if selectedDayEvents.isEmpty {
                                    ContentUnavailableView("无日程", systemImage: "mug.fill", description: Text("该日暂无安排")).frame(height: 100).padding(.bottom, 16)
                                } else {
                                    VStack(spacing: 0) {
                                        ForEach(Array(selectedDayEvents.enumerated()), id: \.element.id) { index, event in
                                            TimelineRow(event: event, isLast: index == selectedDayEvents.count - 1)
                                        }
                                    }.padding(.bottom, 16)
                                }
                            }.background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.03), radius: 8).padding(.horizontal)
                            
                            // 2. 近期急办
                            if !urgentEvents.isEmpty {
                                VStack(spacing: 0) {
                                    HStack {
                                        Label("近期急办 (30天内)", systemImage: "flame.fill").font(.headline).foregroundStyle(carbonBlack)
                                        Spacer()
                                        Text("\(urgentEvents.count)").font(.caption).bold().foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 4).background(Color.red).clipShape(Capsule())
                                    }.padding(16)
                                    VStack(spacing: 12) {
                                        ForEach(urgentEvents) { event in
                                            if let c = event.legalCase { NavigationLink(value: c) { UrgentListRow(event: event) }.buttonStyle(.plain) }
                                            else { UrgentListRow(event: event) }
                                        }
                                    }.padding([.horizontal, .bottom], 16)
                                }.background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.03), radius: 8).padding(.horizontal)
                            }
                            
                            // 3. 全部清单
                            VStack(spacing: 0) {
                                HStack {
                                    Label("日程清单", systemImage: "list.bullet.rectangle.portrait.fill").font(.headline).foregroundStyle(carbonBlack)
                                    Spacer()
                                    Menu {
                                        Button("全部") { filterType = nil }
                                        ForEach(EventType.allCases, id: \.self) { type in Button(type.rawValue) { filterType = type } }
                                    } label: {
                                        HStack(spacing: 4) { Image(systemName: "line.3.horizontal.decrease.circle"); Text(filterType?.rawValue ?? "全部") }
                                            .font(.caption).bold().foregroundStyle(.secondary).padding(.horizontal, 10).padding(.vertical, 6).background(Color.gray.opacity(0.1)).clipShape(Capsule())
                                    }
                                }.padding(16)
                                LazyVStack(spacing: 16) {
                                    ForEach(filteredAllEvents.prefix(30)) { event in
                                        if let c = event.legalCase { NavigationLink(value: c) { AestheticScheduleRow(event: event) }.buttonStyle(.plain) }
                                        else { AestheticScheduleRow(event: event) }
                                    }
                                }.padding([.horizontal, .bottom], 16)
                            }.background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.03), radius: 8).padding(.horizontal)
                            
                            Color.clear.frame(height: 60)
                        }.padding(.vertical)
                    }
                }
            }
            .navigationTitle("").navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: LegalCase.self) { c in ReceiptView(legalCase: c) }
            .sheet(isPresented: $showAddSheet) {
                GlobalAddScheduleSheet(activeCases: activeCases).presentationDetents([.large])
            }
        }
    }
    func isToday(_ date: Date) -> Bool { Calendar.current.isDateInToday(date) }
}

// MARK: - 📅 修改后的日历卡片 (热力图 + 新 Header)
struct CompactCalendarCard: View {
    @Binding var selectedDate: Date
    @Binding var isExpanded: Bool
    @Binding var showAddSheet: Bool
    
    let events: [Hearing]
    let calendar = Calendar.current
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let themeRed = Color.red // 主题红
    
    // 生成单周数据
    var weekDays: [Date] {
        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: selectedDate)!
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekInterval.start) }
    }
    
    // 生成当月数据 (用于展开视图)
    var monthDays: [Date?] {
        let interval = calendar.dateInterval(of: .month, for: selectedDate)!
        let daysInMonth = calendar.dateComponents([.day], from: interval.start, to: interval.end).day!
        let firstWeekday = calendar.component(.weekday, from: interval.start)
        let offset = firstWeekday - calendar.firstWeekday // 根据周几调整偏移
        
        var days: [Date?] = Array(repeating: nil, count: offset < 0 ? offset + 7 : offset) // 前置空白
        
        for i in 0..<daysInMonth {
            days.append(calendar.date(byAdding: .day, value: i, to: interval.start))
        }
        return days
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // MARK: 顶部 Header
            HStack(alignment: .center) {
                // 左侧：日期 (大字号) + 展开指示器
                Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { isExpanded.toggle() } } label: {
                    HStack(spacing: 8) {
                        Text(selectedDate.formatted(.dateTime.year().month()))
                            .font(.system(size: 26, weight: .heavy, design: .rounded)) // 字号更大
                            .foregroundStyle(carbonBlack)
                        
                        Image(systemName: "chevron.down")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.gray)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                }
                
                Spacer()
                
                // 右侧：添加按钮 (胶囊样式)
                Button { showAddSheet = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                        Text("添加日程")
                    }
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        LinearGradient(colors: [Color.blue, Color.blue.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .clipShape(Capsule())
                    .shadow(color: .blue.opacity(0.3), radius: 4, x: 0, y: 2)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            
            // MARK: 分隔线 (可选)
            // Divider().padding(.horizontal, 16).opacity(0.5)
            
            // MARK: 日历网格
            Group {
                if isExpanded {
                    // 展开视图：月视图 (自定义网格实现热力图)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 12) {
                        // 星期表头
                        ForEach(["日", "一", "二", "三", "四", "五", "六"], id: \.self) { d in
                            Text(d).font(.caption2).foregroundStyle(.secondary)
                        }
                        
                        // 日期格子
                        ForEach(0..<monthDays.count, id: \.self) { index in
                            if let date = monthDays[index] {
                                dayCell(date: date)
                            } else {
                                Color.clear.frame(height: 40)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    
                } else {
                    // 收起视图：周视图
                    HStack(spacing: 0) {
                        ForEach(weekDays, id: \.self) { date in
                            dayCell(date: date)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.horizontal, 8)
                    .transition(.identity)
                }
            }
            .padding(.bottom, 16)
            
        }
        .background(Color.white)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
    
    // MARK: 日期单元格构建器 (含热力图逻辑)
    @ViewBuilder
    func dayCell(date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday = calendar.isDateInToday(date)
        
        // 计算当天事项数量
        let eventsCount = events.filter { calendar.isDate($0.date, inSameDayAs: date) }.count
        
        Button {
            withAnimation { selectedDate = date }
        } label: {
            VStack(spacing: 4) {
                // 如果是展开模式，不显示星期，只显示日期数字
                if !isExpanded {
                    Text(date.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                
                ZStack {
                    // 背景：热力图逻辑
                    if eventsCount > 0 {
                        Circle()
                            .fill(heatMapColor(count: eventsCount))
                            .frame(width: 36, height: 36)
                    }
                    
                    // 选中态外圈
                    if isSelected {
                        Circle()
                            .stroke(carbonBlack, lineWidth: 2)
                            .frame(width: 40, height: 40)
                    }
                    
                    // 日期数字
                    Text(date.formatted(.dateTime.day()))
                        .font(.system(size: 15, weight: (isSelected || isToday) ? .bold : .medium))
                        .foregroundStyle(textColor(count: eventsCount))
                }
                
                // 收起模式下的红点提示 (如果热力图不明显，保留这个小点)
                if !isExpanded {
                    Circle()
                        .fill(eventsCount > 0 ? Color.clear : Color.clear) // 既然用了热力背景，这里可以隐藏，或者仅作辅助
                        .frame(width: 4, height: 4)
                }
            }
        }
    }
    
    // MARK: 热力图颜色逻辑
    func heatMapColor(count: Int) -> Color {
        switch count {
        case 0: return .clear
        case 1...2: return themeRed.opacity(0.15) // 浅粉
        case 3...4: return themeRed.opacity(0.5)  // 中红
        default: return themeRed // 深红 (5个及以上)
        }
    }
    
    // MARK: 文本颜色逻辑 (深色背景反白)
    func textColor(count: Int) -> Color {
        if count >= 5 { return .white } // 深红背景用白字
        return carbonBlack
    }
}

// MARK: - 📅 全局新建日程 (包含 OCR & 自定义类型)
struct GlobalAddScheduleSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let activeCases: [LegalCase]
    
    // 数据查询：自定义标签
    @Query(sort: \EventTypeTag.order) private var allTypeTags: [EventTypeTag]
    
    // 状态管理
    @State private var typeEnum: EventType = .other // 兜底逻辑类型
    @State private var selectedTypeName: String = "其他"
    @State private var selectedTypeIcon: String = "calendar"
    
    @State private var name: String = ""
    @State private var date = Date()
    @State private var location = ""
    @State private var summary = ""
    @State private var selectedCase: LegalCase?
    @State private var isImportant = false
    @State private var shouldSync = true
    
    // 自定义类型 Sheet
    @State private var showAddTypeSheet = false
    @State private var newTypeName = ""
    @State private var newTypeIcon = "star.fill"
    
    // OCR
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isParsing = false
    @State private var tempAttachment: CaseAttachment?
    
    // 图标库
    let iconLibrary = [
        "hammer.fill", "person.2.fill", "hourglass", "folder.badge.plus", "calendar",
        "doc.text.fill", "phone.fill", "video.fill", "car.fill", "house.fill",
        "exclamationmark.triangle.fill", "star.fill", "flag.fill", "bell.fill", "tag.fill"
    ]
    
    var body: some View {
        NavigationStack {
            Form {
                // MARK: 1. 关联案件
                Section {
                    Picker("关联案件", selection: $selectedCase) {
                        Text("无 (独立事务)").tag(nil as LegalCase?)
                        ForEach(activeCases) { c in Text(c.name).tag(c as LegalCase?) }
                    }
                } header: { Text("归属") }
                
                // MARK: 2. 类型选择 (网格)
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 12) {
                        ForEach(allTypeTags) { tag in
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .fill(selectedTypeName == tag.name ? Color.blue : Color(uiColor: .systemGroupedBackground))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: tag.icon)
                                        .font(.system(size: 20))
                                        .foregroundStyle(selectedTypeName == tag.name ? .white : .primary)
                                }
                                Text(tag.name)
                                    .font(.caption)
                                    .foregroundStyle(selectedTypeName == tag.name ? .blue : .secondary)
                                    .lineLimit(1)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedTypeName = tag.name
                                selectedTypeIcon = tag.icon
                                if let match = EventType.allCases.first(where: { $0.rawValue == tag.name }) {
                                    typeEnum = match
                                } else {
                                    typeEnum = .other
                                }
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            }
                        }
                        
                        // 自定义按钮
                        Button { showAddTypeSheet = true } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(Color(uiColor: .systemGroupedBackground))
                                    .frame(width: 44, height: 44)
                                    .overlay(Image(systemName: "plus").foregroundStyle(.blue))
                                Text("自定义").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                } header: { Text("日程类型") }
                
                // MARK: 3. 智能识别 (仅当类型含"开庭"或"传票"时)
                if selectedTypeName.contains("开庭") || selectedTypeName.contains("传票") {
                    Section {
                        if isParsing {
                            HStack { ProgressView(); Text(" 正在识别...").font(.caption) }
                        } else {
                            HStack(spacing: 20) {
                                Button { showPhotoPicker = true } label: { Label("图片识别", systemImage: "camera").frame(maxWidth: .infinity) }
                                    .buttonStyle(.bordered)
                                Button { showFileImporter = true } label: { Label("PDF 识别", systemImage: "doc").frame(maxWidth: .infinity) }
                                    .buttonStyle(.bordered)
                            }
                            .listRowInsets(EdgeInsets()).padding(.vertical, 8).background(Color.clear)
                        }
                        
                        if let att = tempAttachment {
                            HStack {
                                Image(systemName: "paperclip").foregroundStyle(.blue)
                                Text("附件: \(att.name)").font(.caption).lineLimit(1)
                                Spacer()
                                Button("清除") { tempAttachment = nil }.font(.caption).foregroundStyle(.red)
                            }
                        }
                    } header: { Text("智能填单") }
                }
                
                // MARK: 4. 详细信息
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("日程名称").font(.caption).foregroundStyle(.secondary)
                            Text("*").font(.caption).foregroundStyle(.red)
                        }
                        TextField("必填，例如：一审开庭", text: $name)
                    }
                    .padding(.vertical, 4)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("时间").font(.caption).foregroundStyle(.secondary)
                        DatePicker("", selection: $date).labelsHidden()
                    }
                    .padding(.vertical, 4)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("地点").font(.caption).foregroundStyle(.secondary)
                        TextField("选填，例如：第五法庭", text: $location)
                    }
                    .padding(.vertical, 4)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("备注").font(.caption).foregroundStyle(.secondary)
                        TextField("选填，事项说明...", text: $summary, axis: .vertical).lineLimit(3)
                    }
                    .padding(.vertical, 4)
                    
                } header: { Text("内容详情") }
                
                Section {
                    Toggle("设为急办", isOn: $isImportant)
                    Toggle("同步系统日历", isOn: $shouldSync)
                } header: { Text("设置") }
            }
            .navigationTitle("新建日程")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    // 必填校验
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { seedTagsIfEmpty() }
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
            .onChange(of: selectedPhotoItem) { _, newItem in if let item = newItem { processPhoto(item) } }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { res in
                if case .success(let urls) = res, let url = urls.first { processFile(url) }
            }
            .sheet(isPresented: $showAddTypeSheet) {
                // 自定义类型添加 Sheet
                NavigationStack {
                    Form {
                        TextField("类型名称 (如：谈话)", text: $newTypeName)
                        Section("选择图标") {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 10) {
                                ForEach(iconLibrary, id: \.self) { icon in
                                    Image(systemName: icon)
                                        .font(.title2)
                                        .frame(width: 44, height: 44)
                                        .background(newTypeIcon == icon ? Color.blue.opacity(0.1) : Color.clear)
                                        .cornerRadius(8)
                                        .foregroundStyle(newTypeIcon == icon ? .blue : .primary)
                                        .onTapGesture { newTypeIcon = icon }
                                }
                            }
                            .padding(.vertical)
                        }
                    }
                    .navigationTitle("新增类型")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("取消") { showAddTypeSheet = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("添加") {
                                let newTag = EventTypeTag(name: newTypeName, icon: newTypeIcon, isSystem: false, order: 99)
                                modelContext.insert(newTag)
                                selectedTypeName = newTypeName
                                selectedTypeIcon = newTypeIcon
                                typeEnum = .other
                                showAddTypeSheet = false
                                newTypeName = ""
                            }
                            .disabled(newTypeName.isEmpty)
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }
    
    // 初始化系统标签
    private func seedTagsIfEmpty() {
        if allTypeTags.isEmpty {
            let defaults: [(String, String, Int)] = [
                ("开庭", "hammer.fill", 1),
                ("会见", "person.2.fill", 2),
                ("期限", "hourglass", 3),
                ("立案", "folder.badge.plus", 4),
                ("其他", "calendar", 99)
            ]
            for (n, i, o) in defaults {
                modelContext.insert(EventTypeTag(name: n, icon: i, isSystem: true, order: o))
            }
        }
    }
    
    // OCR 逻辑复用
    func processPhoto(_ item: PhotosPickerItem) {
        isParsing = true
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                let thumb = SummonsParser.shared.makeThumbnail(from: data)
                let att = CaseAttachment(name: "传票照片", type: .summons, data: data, thumbnail: thumb)
                await MainActor.run { self.tempAttachment = att }
                let res = await SummonsParser.shared.parseImage(data: data)
                await MainActor.run { fill(res); isParsing = false; selectedPhotoItem = nil }
            } else { await MainActor.run { isParsing = false } }
        }
    }
    func processFile(_ url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        let data = (try? Data(contentsOf: url)) ?? Data()
        isParsing = true
        let thumb = SummonsParser.shared.makeThumbnail(from: data)
        let att = CaseAttachment(name: url.lastPathComponent, type: .summons, data: data, thumbnail: thumb)
        self.tempAttachment = att
        let res = SummonsParser.shared.parsePDF(data: data)
        fill(res)
        isParsing = false
    }
    func fill(_ d: ParsedSummonsData?) {
        guard let d = d else { return }
        if let t = d.courtTime { date = t }
        if let l = d.location { location = l }
        // 只有名字为空时才自动填充，避免覆盖
        if name.isEmpty {
            if let c = selectedCase { name = "\(c.name)开庭" }
            else { name = "开庭" }
        }
    }
    
    func save() {
        let finalName = name // 必填校验已在按钮上处理
        let cleanSum = summary.isEmpty ? nil : summary
        
        let newEvent = Hearing(
            name: finalName,
            date: date,
            location: location,
            type: typeEnum,
            summary: cleanSum,
            isPinned: isImportant,
            customTypeName: selectedTypeName,
            customIconName: selectedTypeIcon
        )
        
        if let c = selectedCase {
            newEvent.legalCase = c
            c.hearings.append(newEvent)
        }
        
        // 附件处理
        if let att = tempAttachment {
            if let c = selectedCase {
                att.legalCase = c
                att.folder = c.rootFolders.first(where: { $0.name == "传票资料" }) ?? AttachmentFolder(name: "传票资料", legalCase: c)
                if !c.rootFolders.contains(att.folder!) { c.rootFolders.append(att.folder!) }
                c.attachments.append(att)
            }
            newEvent.attachment = att
        }
        
        modelContext.insert(newEvent)
        
        Task {
            if shouldSync {
                let suffix = selectedCase?.name ?? "独立事务"
                let sysId = await CalendarManager.shared.syncEvent(title: finalName + "-\(suffix)", startDate: date, location: location, notes: cleanSum, savedEventId: nil)
                await MainActor.run { if let id = sysId { newEvent.systemEventId = id }; try? modelContext.save(); dismiss() }
            } else { await MainActor.run { try? modelContext.save(); dismiss() } }
        }
    }
}

// 列表行组件保持不变
struct UrgentListRow: View {
    let event: Hearing
    var daysLeft: Int { Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: event.date)).day ?? 0 }
    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 2) {
                Text(event.date.formatted(.dateTime.month().day())).font(.system(size: 10, weight: .bold, design: .monospaced))
                Text(daysLeft == 0 ? "今天" : (daysLeft < 0 ? "过期" : "\(daysLeft)天")).font(.system(size: 10, weight: .bold)).foregroundStyle(daysLeft < 0 ? .gray : .red)
            }.frame(width: 44, height: 44).background(Color.gray.opacity(0.05)).cornerRadius(8).overlay(RoundedRectangle(cornerRadius: 8).stroke(daysLeft == 0 ? Color.red.opacity(0.3) : Color.clear, lineWidth: 1))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    // 兼容显示自定义类型
                    HStack(spacing: 2) {
                        Image(systemName: event.displayIcon).font(.system(size: 8))
                        Text(event.displayType)
                    }
                    .font(.system(size: 10, weight: .bold)).padding(.horizontal, 4).padding(.vertical, 2).background(Color.blue.opacity(0.1)).foregroundStyle(.blue).cornerRadius(4)
                    
                    Text(event.location.isEmpty ? "地点未定" : event.location).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Text(event.name.isEmpty ? (event.summary ?? "日程") : event.name).font(.subheadline).bold().foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)).lineLimit(1)
            }
            Spacer()
            if let c = event.legalCase { Text(c.name).font(.caption2).foregroundStyle(.secondary).lineLimit(1).frame(maxWidth: 80, alignment: .trailing) }
        }.padding(12).background(Color(red: 0.98, green: 0.98, blue: 0.99)).cornerRadius(10).overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.black.opacity(0.03), lineWidth: 1))
    }
}

struct TimelineRow: View {
    let event: Hearing; let isLast: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(event.date.formatted(date: .omitted, time: .shortened)).font(.system(size: 12, weight: .bold, design: .monospaced)).frame(width: 50, alignment: .trailing)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) { Circle().fill(event.type == .hearing ? Color.red : Color.blue).frame(width: 8, height: 8).padding(.top, 4); if !isLast { Rectangle().fill(Color.gray.opacity(0.2)).frame(width: 1).frame(minHeight: 40) } }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(event.name.isEmpty ? (event.summary ?? "") : event.name).font(.subheadline).bold().foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                        HStack { Image(systemName: "mappin.and.ellipse"); Text(event.location) }.font(.caption).foregroundStyle(.secondary)
                    }.padding(.bottom, isLast ? 0 : 24)
                }
            }
        }.padding(.horizontal, 16)
    }
}

struct AestheticScheduleRow: View {
    let event: Hearing
    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 0) {
                Text(event.date.formatted(.dateTime.month(.abbreviated)).uppercased()).font(.system(size: 10, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 4).background(event.type == .hearing ? Color.red : Color.blue)
                Text(event.date.formatted(.dateTime.day())).font(.system(size: 18, weight: .heavy)).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.gray.opacity(0.05))
            }.frame(width: 48, height: 52).cornerRadius(8).overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.1), lineWidth: 1))
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text(event.name.isEmpty ? (event.summary ?? "无事项") : event.name).font(.subheadline).bold().lineLimit(1).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)); Spacer(); Text(event.date.formatted(date: .omitted, time: .shortened)).font(.caption).foregroundStyle(.secondary) }
                HStack(spacing: 6) {
                    // 显示自定义类型图标
                    Image(systemName: event.displayIcon).font(.caption2).foregroundStyle(.blue)
                    if let c = event.legalCase { Text(c.name).font(.caption2) }
                    else { Text("独立事务").font(.caption2) }
                    Spacer()
                    if event.legalCase != nil { Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.gray.opacity(0.5)) }
                }.foregroundStyle(.secondary)
            }
        }.padding(12).background(Color(red: 0.975, green: 0.975, blue: 0.985)).cornerRadius(12)
    }
}
