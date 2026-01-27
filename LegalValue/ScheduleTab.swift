import SwiftUI
import SwiftData
import PhotosUI
import PDFKit

// MARK: - 主日程视图
struct ScheduleTab: View {
    @Environment(\.modelContext) private var modelContext
    
    // 数据查询
    @Query(sort: \Hearing.date, order: .forward) private var allHearings: [Hearing]
    @Query(filter: #Predicate<LegalCase> { !$0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var activeCases: [LegalCase]
    
    // 状态管理
    @State private var selectedDate: Date = Date()
    @State private var showAddSheet = false
    @State private var editingEvent: Hearing? // 用于编辑状态
    @State private var filterType: EventType? = nil
    @State private var isCalendarExpanded = false
    
    // 控制是否显示日程清单的历史记录
    @State private var showPastEvents = false
    
    // 颜色定义
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.97)
    let darkBlue = Color(red: 0.0, green: 0.2, blue: 0.6) // 深蓝
    
    // MARK: - 逻辑处理
    
    // 1. 重点事项 (未来30天 + 置顶)
    var urgentEvents: [Hearing] {
        let now = Calendar.current.startOfDay(for: Date())
        let oneMonthLater = Calendar.current.date(byAdding: .day, value: 30, to: now)!
        
        let filtered = allHearings.filter { event in
            let isNotDone = event.result == nil
            let isUpcoming = event.date >= now && event.date <= oneMonthLater
            let isPinned = event.isPinned
            return isNotDone && (isUpcoming || isPinned)
        }
        return filtered.sorted { $0.date < $1.date }
    }
    
    // 2. 单日视图 (响应日历选择)
    var selectedDayEvents: [Hearing] {
        allHearings.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
    }
    
    // 3. 日程清单的数据源 (拆分为 历史 和 未来)
    // 为了解决"不生效"的问题，我们在视图层直接把它们拆开显示
    var rawListEvents: [Hearing] {
        if let type = filterType {
            return allHearings.filter { $0.type == type }
        }
        return allHearings
    }
    
    // 动态标题
    var dailyViewTitle: String {
        if Calendar.current.isDateInToday(selectedDate) {
            return "今日安排"
        } else {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "zh_CN")
            formatter.dateFormat = "M月d日 EEEE"
            return formatter.string(from: selectedDate)
        }
    }
    
    // MARK: - 视图主体
    var body: some View {
        NavigationStack {
            ZStack {
                paperWhite.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // 头部卡片
                    CompactCalendarCard(
                        selectedDate: $selectedDate,
                        isExpanded: $isCalendarExpanded,
                        showAddSheet: $showAddSheet,
                        events: allHearings
                    )
                    .padding(.horizontal).padding(.top, 10).padding(.bottom, 16).zIndex(1)
                    
                    ScrollView {
                        VStack(spacing: 20) {
                            
                            // MARK: 1. 单日视图
                            VStack(spacing: 0) {
                                HStack {
                                    Label(dailyViewTitle, systemImage: "clock.fill")
                                        .font(.headline).foregroundStyle(carbonBlack)
                                    
                                    Spacer()
                                    
                                    if !isToday(selectedDate) {
                                        Button("回到今天") { withAnimation { selectedDate = Date() } }
                                            .font(.caption).bold().foregroundStyle(darkBlue)
                                    }
                                }.padding(16)
                                
                                if selectedDayEvents.isEmpty {
                                    ContentUnavailableView("无日程", systemImage: "mug.fill", description: Text("该日暂无安排"))
                                        .frame(height: 100).padding(.bottom, 16)
                                } else {
                                    VStack(spacing: 0) {
                                        ForEach(Array(selectedDayEvents.enumerated()), id: \.element.id) { index, event in
                                            TimelineRow(event: event, isLast: index == selectedDayEvents.count - 1)
                                                .contextMenu { eventContextMenu(for: event) }
                                        }
                                    }.padding(.bottom, 16)
                                }
                            }
                            .background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.03), radius: 8).padding(.horizontal)
                            
                            // MARK: 2. 重点事项
                            if !urgentEvents.isEmpty {
                                VStack(spacing: 0) {
                                    HStack {
                                        Label("重点事项", systemImage: "flame.fill")
                                            .font(.headline).foregroundStyle(carbonBlack)
                                        Spacer()
                                        HStack(spacing: 4) {
                                            Image(systemName: "flame.fill").font(.caption2)
                                            Text("急办/置顶").font(.caption2)
                                            Text("\(urgentEvents.count)").font(.caption.bold())
                                        }
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 10).padding(.vertical, 6)
                                        .background(Color.red).clipShape(Capsule())
                                    }.padding(16)
                                    
                                    VStack(spacing: 12) {
                                        ForEach(urgentEvents) { event in
                                            UrgentListRow(event: event)
                                                .contentShape(Rectangle()) // 增加点击区域
                                                .contextMenu { eventContextMenu(for: event) }
                                        }
                                    }.padding([.horizontal, .bottom], 16)
                                }.background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.03), radius: 8).padding(.horizontal)
                            }
                            
                            // MARK: 3. 日程清单 (重构：分组显示)
                            VStack(spacing: 0) {
                                HStack {
                                    Label("日程清单", systemImage: "list.bullet.rectangle.portrait.fill")
                                        .font(.headline).foregroundStyle(carbonBlack)
                                    
                                    Spacer()
                                    
                                    HStack(spacing: 8) {
                                        // 历史开关
                                        Button {
                                            withAnimation { showPastEvents.toggle() }
                                        } label: {
                                            HStack(spacing: 4) {
                                                Image(systemName: showPastEvents ? "clock.arrow.circlepath" : "clock")
                                                if showPastEvents { Text("历史").font(.caption).bold() }
                                            }
                                            .foregroundStyle(showPastEvents ? .white : carbonBlack.opacity(0.7))
                                            .padding(.horizontal, 10).padding(.vertical, 6)
                                            .background(showPastEvents ? darkBlue : Color.gray.opacity(0.1))
                                            .clipShape(Capsule())
                                        }
                                        
                                        // 筛选菜单
                                        Menu {
                                            Button("全部") { filterType = nil }
                                            ForEach(EventType.allCases, id: \.self) { type in Button(type.rawValue) { filterType = type } }
                                        } label: {
                                            HStack(spacing: 4) {
                                                Image(systemName: "line.3.horizontal.decrease.circle")
                                                Text(filterType?.rawValue ?? "筛选")
                                            }
                                            .font(.caption).bold().foregroundStyle(carbonBlack.opacity(0.7))
                                            .padding(.horizontal, 10).padding(.vertical, 6)
                                            .background(Color.gray.opacity(0.1)).clipShape(Capsule())
                                        }
                                    }
                                }.padding(16)
                                
                                // 🔥 重构列表逻辑：明确区分历史和未来
                                LazyVStack(spacing: 16) {
                                    let now = Calendar.current.startOfDay(for: Date())
                                    let futureEvents = rawListEvents.filter { $0.date >= now }
                                    
                                    // 1. 如果开启了历史，显示历史部分 + 分割线
                                    if showPastEvents {
                                        let pastEvents = rawListEvents.filter { $0.date < now }
                                        
                                        if !pastEvents.isEmpty {
                                            HStack {
                                                Rectangle().fill(Color.gray.opacity(0.3)).frame(height: 1)
                                                Text("历史记录").font(.caption).foregroundStyle(.secondary)
                                                Rectangle().fill(Color.gray.opacity(0.3)).frame(height: 1)
                                            }
                                            .padding(.horizontal)
                                            
                                            ForEach(pastEvents) { event in
                                                AestheticScheduleRow(event: event)
                                                    .contextMenu { eventContextMenu(for: event) }
                                            }
                                            
                                            // 分割未来
                                            HStack {
                                                Rectangle().fill(darkBlue.opacity(0.3)).frame(height: 1)
                                                Text("后续日程").font(.caption).foregroundStyle(darkBlue)
                                                Rectangle().fill(darkBlue.opacity(0.3)).frame(height: 1)
                                            }
                                            .padding(.horizontal)
                                            .padding(.top, 8)
                                        } else {
                                            Text("无历史记录").font(.caption).foregroundStyle(.secondary).padding(.bottom)
                                        }
                                    }
                                    
                                    // 2. 显示未来日程
                                    if !futureEvents.isEmpty {
                                        ForEach(futureEvents.prefix(30)) { event in
                                            AestheticScheduleRow(event: event)
                                                .contextMenu { eventContextMenu(for: event) }
                                        }
                                    } else {
                                        ContentUnavailableView("无后续日程", systemImage: "calendar.badge.clock")
                                            .frame(height: 100)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding([.horizontal, .bottom], 16)
                                
                            }.background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.03), radius: 8).padding(.horizontal)
                            
                            Color.clear.frame(height: 60)
                        }.padding(.vertical)
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            // 新建 Sheet
            .sheet(isPresented: $showAddSheet) {
                GlobalAddScheduleSheet(activeCases: activeCases, eventToEdit: nil)
                    .presentationDetents([.large])
            }
            // 编辑 Sheet
            .sheet(item: $editingEvent) { event in
                GlobalAddScheduleSheet(activeCases: activeCases, eventToEdit: event)
                    .presentationDetents([.large])
            }
        }
    }
    
    func isToday(_ date: Date) -> Bool { Calendar.current.isDateInToday(date) }
    
    // 上下文菜单：删除/编辑
    @ViewBuilder
    func eventContextMenu(for event: Hearing) -> some View {
        Button {
            editingEvent = event
        } label: {
            Label("编辑日程", systemImage: "pencil")
        }
        
        Button(role: .destructive) {
            withAnimation {
                modelContext.delete(event)
            }
        } label: {
            Label("删除日程", systemImage: "trash")
        }
    }
}

// MARK: - 📅 日历卡片
struct CompactCalendarCard: View {
    @Binding var selectedDate: Date
    @Binding var isExpanded: Bool
    @Binding var showAddSheet: Bool
    
    let events: [Hearing]
    let calendar = Calendar.current
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let themeRed = Color.red
    
    var weekDays: [Date] {
        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: selectedDate)!
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekInterval.start) }
    }
    var monthDays: [Date?] {
        let interval = calendar.dateInterval(of: .month, for: selectedDate)!
        let daysInMonth = calendar.dateComponents([.day], from: interval.start, to: interval.end).day!
        let firstWeekday = calendar.component(.weekday, from: interval.start)
        let offset = firstWeekday - calendar.firstWeekday
        var days: [Date?] = Array(repeating: nil, count: offset < 0 ? offset + 7 : offset)
        for i in 0..<daysInMonth { days.append(calendar.date(byAdding: .day, value: i, to: interval.start)) }
        return days
    }
    
    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center) {
                Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { isExpanded.toggle() } } label: {
                    HStack(spacing: 8) {
                        Text(selectedDate.formatted(.dateTime.year().month()))
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .foregroundStyle(carbonBlack)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.gray)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                }
                Spacer()
                Button { showAddSheet = true } label: {
                    HStack(spacing: 6) { Image(systemName: "plus"); Text("添加日程") }
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(LinearGradient(colors: [Color.blue, Color.blue.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .clipShape(Capsule())
                        .shadow(color: .blue.opacity(0.3), radius: 4, x: 0, y: 2)
                }
            }.padding(.horizontal, 16).padding(.top, 16)
            
            Group {
                if isExpanded {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 12) {
                        ForEach(["日", "一", "二", "三", "四", "五", "六"], id: \.self) { d in Text(d).font(.caption2).foregroundStyle(carbonBlack.opacity(0.6)) }
                        ForEach(0..<monthDays.count, id: \.self) { index in
                            if let date = monthDays[index] { dayCell(date: date) } else { Color.clear.frame(height: 40) }
                        }
                    }.padding(.horizontal, 16).transition(.move(edge: .top).combined(with: .opacity))
                } else {
                    HStack(spacing: 0) {
                        ForEach(weekDays, id: \.self) { date in dayCell(date: date).frame(maxWidth: .infinity) }
                    }.padding(.horizontal, 8).transition(.identity)
                }
            }.padding(.bottom, 16)
        }
        .background(Color.white).cornerRadius(20).shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
    
    @ViewBuilder
    func dayCell(date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday = calendar.isDateInToday(date)
        let eventsCount = events.filter { calendar.isDate($0.date, inSameDayAs: date) }.count
        Button { withAnimation { selectedDate = date } } label: {
            VStack(spacing: 4) {
                if !isExpanded { Text(date.formatted(.dateTime.weekday(.abbreviated))).font(.system(size: 11)).foregroundStyle(carbonBlack.opacity(0.6)) }
                ZStack {
                    if eventsCount > 0 { Circle().fill(heatMapColor(count: eventsCount)).frame(width: 36, height: 36) }
                    if isSelected { Circle().stroke(carbonBlack, lineWidth: 2).frame(width: 40, height: 40) }
                    Text(date.formatted(.dateTime.day())).font(.system(size: 15, weight: (isSelected || isToday) ? .bold : .medium)).foregroundStyle(textColor(count: eventsCount))
                }
                if !isExpanded { Circle().fill(eventsCount > 0 ? Color.clear : Color.clear).frame(width: 4, height: 4) }
            }
        }
    }
    func heatMapColor(count: Int) -> Color {
        switch count { case 0: return .clear; case 1...2: return themeRed.opacity(0.15); case 3...4: return themeRed.opacity(0.5); default: return themeRed }
    }
    func textColor(count: Int) -> Color { if count >= 5 { return .white }; return carbonBlack }
}

// MARK: - 📅 GlobalAddScheduleSheet
struct GlobalAddScheduleSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let activeCases: [LegalCase]
    var eventToEdit: Hearing?
    
    @Query(sort: \EventTypeTag.order) private var allTypeTags: [EventTypeTag]
    
    @State private var typeEnum: EventType = .other
    @State private var selectedTypeName: String = "其他"
    @State private var selectedTypeIcon: String = "calendar"
    @State private var name: String = ""
    @State private var date = Date()
    @State private var location = ""
    @State private var summary = ""
    @State private var selectedCase: LegalCase?
    @State private var isImportant = false
    @State private var shouldSync = true
    
    @State private var showAddTypeSheet = false
    @State private var newTypeName = ""
    @State private var newTypeIcon = "star.fill"
    
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isParsing = false
    @State private var tempAttachment: CaseAttachment?
    
    let iconLibrary = ["hammer.fill", "person.2.fill", "hourglass", "folder.badge.plus", "calendar", "doc.text.fill", "phone.fill", "video.fill", "car.fill", "house.fill", "exclamationmark.triangle.fill", "star.fill", "flag.fill", "bell.fill", "tag.fill"]
    
    var body: some View {
        NavigationStack {
            Form {
                caseSelectionSection
                typeSelectionSection
                if selectedTypeName.contains("开庭") || selectedTypeName.contains("传票") { ocrSection }
                detailsSection
                settingsSection
            }
            .navigationTitle(eventToEdit == nil ? "新建日程" : "编辑日程")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
            .onAppear(perform: loadData)
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
            .onChange(of: selectedPhotoItem) { _, newItem in if let item = newItem { processPhoto(item) } }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { res in
                if case .success(let urls) = res, let url = urls.first { processFile(url) }
            }
            .sheet(isPresented: $showAddTypeSheet) {
                customTypeSheet
            }
        }
    }
    
    @ViewBuilder var caseSelectionSection: some View {
        Section {
            Picker("关联案件", selection: $selectedCase) {
                Text("无 (独立事务)").tag(nil as LegalCase?)
                ForEach(activeCases) { c in Text(c.name).tag(c as LegalCase?) }
            }
        } header: { Text("归属") }
    }
    
    @ViewBuilder var typeSelectionSection: some View {
        Section {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 12) {
                ForEach(allTypeTags) { tag in
                    VStack(spacing: 6) {
                        ZStack {
                            Circle().fill(selectedTypeName == tag.name ? Color.blue : Color(uiColor: .systemGroupedBackground)).frame(width: 44, height: 44)
                            Image(systemName: tag.icon).font(.system(size: 20)).foregroundStyle(selectedTypeName == tag.name ? .white : .primary)
                        }
                        Text(tag.name).font(.caption).foregroundStyle(selectedTypeName == tag.name ? .blue : .secondary).lineLimit(1)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedTypeName = tag.name; selectedTypeIcon = tag.icon
                        if let match = EventType.allCases.first(where: { $0.rawValue == tag.name }) { typeEnum = match } else { typeEnum = .other }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                }
                Button { showAddTypeSheet = true } label: {
                    VStack(spacing: 6) {
                        Circle().fill(Color(uiColor: .systemGroupedBackground)).frame(width: 44, height: 44).overlay(Image(systemName: "plus").foregroundStyle(.blue))
                        Text("自定义").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }.padding(.vertical, 8)
        } header: { Text("日程类型") }
    }
    
    @ViewBuilder var ocrSection: some View {
        Section {
            if isParsing {
                HStack { ProgressView(); Text(" 正在识别...").font(.caption) }
            } else {
                HStack(spacing: 20) {
                    Button { showPhotoPicker = true } label: { Label("图片识别", systemImage: "camera").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                    Button { showFileImporter = true } label: { Label("PDF 识别", systemImage: "doc").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                }.listRowInsets(EdgeInsets()).padding(.vertical, 8).background(Color.clear)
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
    
    @ViewBuilder var detailsSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text("日程名称").font(.caption).foregroundStyle(.secondary); Text("*").font(.caption).foregroundStyle(.red) }
                TextField("必填，例如：一审开庭", text: $name)
            }.padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 6) {
                Text("时间").font(.caption).foregroundStyle(.secondary)
                DatePicker("", selection: $date).labelsHidden()
            }.padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 6) {
                Text("地点").font(.caption).foregroundStyle(.secondary)
                TextField("选填，例如：第五法庭", text: $location)
            }.padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 6) {
                Text("备注").font(.caption).foregroundStyle(.secondary)
                TextField("选填，事项说明...", text: $summary, axis: .vertical).lineLimit(3)
            }.padding(.vertical, 4)
        } header: { Text("内容详情") }
    }
    
    @ViewBuilder var settingsSection: some View {
        Section { Toggle("设为急办", isOn: $isImportant); Toggle("同步系统日历", isOn: $shouldSync) } header: { Text("设置") }
    }
    
    var customTypeSheet: some View {
        NavigationStack {
            Form {
                TextField("类型名称 (如：谈话)", text: $newTypeName)
                Section("选择图标") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 10) {
                        ForEach(iconLibrary, id: \.self) { icon in
                            Image(systemName: icon).font(.title2).frame(width: 44, height: 44)
                                .background(newTypeIcon == icon ? Color.blue.opacity(0.1) : Color.clear)
                                .cornerRadius(8).foregroundStyle(newTypeIcon == icon ? .blue : .primary)
                                .onTapGesture { newTypeIcon = icon }
                        }
                    }.padding(.vertical)
                }
            }
            .navigationTitle("新增类型")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { showAddTypeSheet = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加") {
                        let newTag = EventTypeTag(name: newTypeName, icon: newTypeIcon, isSystem: false, order: 99)
                        modelContext.insert(newTag)
                        selectedTypeName = newTypeName; selectedTypeIcon = newTypeIcon; typeEnum = .other
                        showAddTypeSheet = false; newTypeName = ""
                    }.disabled(newTypeName.isEmpty)
                }
            }
        }.presentationDetents([.medium])
    }
    
    func loadData() {
        seedTagsIfEmpty()
        if let e = eventToEdit {
            name = e.name
            date = e.date
            location = e.location
            summary = e.summary ?? ""
            isImportant = e.isPinned
            selectedCase = e.legalCase
            selectedTypeName = e.displayType
            selectedTypeIcon = e.displayIcon
            typeEnum = e.type
            tempAttachment = e.attachment
        }
    }
    
    private func seedTagsIfEmpty() {
        if allTypeTags.isEmpty {
            let defaults: [(String, String, Int)] = [("开庭", "hammer.fill", 1), ("会见", "person.2.fill", 2), ("期限", "hourglass", 3), ("立案", "folder.badge.plus", 4), ("其他", "calendar", 99)]
            for (n, i, o) in defaults { modelContext.insert(EventTypeTag(name: n, icon: i, isSystem: true, order: o)) }
        }
    }
    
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
        fill(res); isParsing = false
    }
    
    func fill(_ d: ParsedSummonsData?) {
        guard let d = d else { return }
        if let t = d.courtTime { date = t }
        if let l = d.location { location = l }
        if name.isEmpty { if let c = selectedCase { name = "\(c.name)开庭" } else { name = "开庭" } }
    }
    
    func save() {
        let finalName = name
        let cleanSum = summary.isEmpty ? nil : summary
        
        if let editing = eventToEdit {
            editing.name = finalName
            editing.date = date
            editing.location = location
            editing.summary = cleanSum
            editing.isPinned = isImportant
            editing.type = typeEnum
            editing.legalCase = selectedCase
        } else {
            let newEvent = Hearing(name: finalName, date: date, location: location, type: typeEnum, summary: cleanSum, isPinned: isImportant, customTypeName: nil, customIconName: nil)
            if let c = selectedCase { newEvent.legalCase = c; c.hearings.append(newEvent) }
            if let att = tempAttachment {
                if let c = selectedCase {
                    att.legalCase = c; att.folder = c.rootFolders.first(where: { $0.name == "传票资料" }) ?? AttachmentFolder(name: "传票资料", legalCase: c)
                    if !c.rootFolders.contains(att.folder!) { c.rootFolders.append(att.folder!) }; c.attachments.append(att)
                }
                newEvent.attachment = att
            }
            modelContext.insert(newEvent)
        }
        
        Task {
            if shouldSync {
                let suffix = selectedCase?.name ?? "独立事务"
                let sysId = await CalendarManager.shared.syncEvent(title: finalName + "-\(suffix)", startDate: date, location: location, notes: cleanSum, savedEventId: nil)
                await MainActor.run { try? modelContext.save(); dismiss() }
            } else {
                await MainActor.run { try? modelContext.save(); dismiss() }
            }
        }
    }
}

// MARK: - ⚠️ 重点事项列表行
struct UrgentListRow: View {
    let event: Hearing
    var themeColor: Color = Color(red: 0.0, green: 0.2, blue: 0.6)
    
    var daysLeft: Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: event.date)).day ?? 0
    }
    
    var typeColor: Color {
        switch event.type {
        case .hearing: return .red
        case .meeting: return .orange
        case .deadline: return .purple
        default: return themeColor
        }
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 2) {
                Text(event.date.formatted(.dateTime.month().day()))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                Text(daysLeft == 0 ? "今天" : (daysLeft < 0 ? "过期" : "\(daysLeft)天"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(daysLeft < 0 ? .gray : .red)
            }
            .frame(width: 44, height: 44)
            .background(Color.gray.opacity(0.05))
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(daysLeft == 0 ? Color.red.opacity(0.3) : Color.clear, lineWidth: 1))
            
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center) {
                    HStack(spacing: 6) {
                        if event.isPinned {
                            Image(systemName: "pin.fill").font(.system(size: 10)).foregroundStyle(.red).rotationEffect(.degrees(45))
                        }
                        HStack(spacing: 2) {
                            Image(systemName: event.displayIcon).font(.system(size: 10))
                            Text(event.displayType)
                        }
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(typeColor.opacity(0.1)).foregroundStyle(typeColor).cornerRadius(4)
                    }
                    
                    Spacer()
                    
                    if !event.location.isEmpty {
                        HStack(spacing: 3) {
                            Image(systemName: "mappin.and.ellipse").font(.system(size: 12))
                            Text(event.location).font(.system(size: 13, weight: .medium))
                        }
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                Text(event.name.isEmpty ? (event.summary ?? "日程") : event.name)
                    .font(.subheadline).bold()
                    .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(12).background(Color(red: 0.98, green: 0.98, blue: 0.99)).cornerRadius(10).overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.black.opacity(0.03), lineWidth: 1))
    }
}

// MARK: - TimelineRow (今日安排)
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

// MARK: - AestheticScheduleRow (日程清单)
struct AestheticScheduleRow: View {
    let event: Hearing
    var isPast: Bool { event.date < Date() }
    
    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 0) {
                Text(event.date.formatted(.dateTime.month(.abbreviated)).uppercased()).font(.system(size: 10, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 4)
                    .background(event.type == .hearing ? Color.red : Color.blue)
                    .saturation(isPast ? 0.3 : 1.0)
                Text(event.date.formatted(.dateTime.day())).font(.system(size: 18, weight: .heavy)).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.gray.opacity(0.05))
            }
            .frame(width: 48, height: 52)
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.1), lineWidth: 1))
            .opacity(isPast ? 0.6 : 1.0)
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(event.name.isEmpty ? (event.summary ?? "无事项") : event.name)
                        .font(.subheadline).bold().lineLimit(1)
                        .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                        .strikethrough(isPast, color: .gray)
                    Spacer()
                    Text(event.date.formatted(date: .omitted, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing: 6) {
                    Image(systemName: event.displayIcon).font(.caption2).foregroundStyle(.blue)
                    if let c = event.legalCase { Text(c.name).font(.caption2) } else { Text("独立事务").font(.caption2) }
                    Spacer()
                    if event.legalCase != nil { Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.gray.opacity(0.5)) }
                }.foregroundStyle(.secondary)
            }.opacity(isPast ? 0.6 : 1.0)
        }
        .padding(12).background(Color(red: 0.975, green: 0.975, blue: 0.985)).cornerRadius(12)
    }
}
