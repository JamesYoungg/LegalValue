import SwiftUI
import SwiftData

struct ScheduleTab: View {
    @Environment(\.modelContext) private var modelContext
    
    // 数据查询
    @Query(sort: \Hearing.date, order: .forward) private var allHearings: [Hearing]
    @Query(filter: #Predicate<LegalCase> { !$0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var activeCases: [LegalCase]
    
    @State private var selectedDate: Date = Date()
    @State private var showAddSheet = false
    @State private var filterType: EventType? = nil
    
    // 控制日历展开状态
    @State private var isCalendarExpanded = false
    
    // 统一配色
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    let paperWhite = Color(red: 0.95, green: 0.95, blue: 0.97)
    
    // MARK: - 数据源
    
    // 1. 近期急办 (未来30天内 + 未完成) —— 逻辑对齐工作台
    var urgentEvents: [Hearing] {
        let now = Date()
        let oneMonthLater = Calendar.current.date(byAdding: .month, value: 1, to: now)!
        return allHearings.filter {
            $0.date >= now && $0.date <= oneMonthLater && $0.result == nil
        }
    }
    
    // 2. 选中日期的日程
    var selectedDayEvents: [Hearing] {
        allHearings.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
    }
    
    // 3. 全部清单
    var filteredAllEvents: [Hearing] {
        if let type = filterType { return allHearings.filter { $0.type == type } }
        return allHearings
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                paperWhite.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // MARK: - 1. 顶部日历卡片 (可折叠)
                    CompactCalendarCard(
                        selectedDate: $selectedDate,
                        isExpanded: $isCalendarExpanded,
                        events: allHearings
                    )
                    .padding(.horizontal)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                    .zIndex(1)
                    
                    ScrollView {
                        VStack(spacing: 20) {
                            
                            // MARK: - 2. 今日安排
                            VStack(spacing: 0) {
                                HStack {
                                    Label(isToday(selectedDate) ? "今日安排" : selectedDate.formatted(.dateTime.month().day()), systemImage: "clock.fill")
                                        .font(.headline)
                                        .foregroundStyle(carbonBlack)
                                    Spacer()
                                    if !isToday(selectedDate) {
                                        Button("回到今天") { withAnimation { selectedDate = Date() } }
                                            .font(.caption).bold().foregroundStyle(.blue)
                                    }
                                }
                                .padding(16)
                                
                                if selectedDayEvents.isEmpty {
                                    ContentUnavailableView("无日程", systemImage: "mug.fill", description: Text("该日暂无安排"))
                                        .frame(height: 100)
                                        .background(Color.gray.opacity(0.03))
                                        .cornerRadius(12)
                                        .padding(.horizontal, 16)
                                        .padding(.bottom, 16)
                                } else {
                                    VStack(spacing: 0) {
                                        ForEach(Array(selectedDayEvents.enumerated()), id: \.element.id) { index, event in
                                            TimelineRow(event: event, isLast: index == selectedDayEvents.count - 1)
                                        }
                                    }
                                    .padding(.bottom, 16)
                                }
                            }
                            .background(Color.white)
                            .cornerRadius(16)
                            .shadow(color: .black.opacity(0.03), radius: 8, x: 0, y: 4)
                            .padding(.horizontal)
                            
                            // MARK: - 3. 近期急办 (垂直列表样式，仿 MiniStatView)
                            if !urgentEvents.isEmpty {
                                VStack(spacing: 0) {
                                    HStack {
                                        Label("近期急办 (30天内)", systemImage: "flame.fill")
                                            .font(.headline)
                                            .foregroundStyle(carbonBlack)
                                        Spacer()
                                        Text("\(urgentEvents.count) 项")
                                            .font(.caption).bold()
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.red)
                                            .clipShape(Capsule())
                                    }
                                    .padding(16)
                                    
                                    VStack(spacing: 12) { // 列表项间距
                                        ForEach(urgentEvents) { event in
                                            // 点击跳转逻辑
                                            Group {
                                                if let c = event.legalCase {
                                                    NavigationLink(value: c) {
                                                        UrgentListRow(event: event)
                                                    }
                                                } else {
                                                    UrgentListRow(event: event)
                                                }
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.bottom, 20)
                                }
                                .background(Color.white)
                                .cornerRadius(16)
                                .shadow(color: .black.opacity(0.03), radius: 8, x: 0, y: 4)
                                .padding(.horizontal)
                            }
                            
                            // MARK: - 4. 日程清单 (列表样式)
                            VStack(spacing: 0) {
                                HStack {
                                    Label("日程清单", systemImage: "list.bullet.rectangle.portrait.fill")
                                        .font(.headline)
                                        .foregroundStyle(carbonBlack)
                                    Spacer()
                                    Menu {
                                        Button("全部") { filterType = nil }
                                        ForEach(EventType.allCases, id: \.self) { type in
                                            Button(type.rawValue) { filterType = type }
                                        }
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "line.3.horizontal.decrease.circle")
                                            Text(filterType?.rawValue ?? "全部")
                                        }
                                        .font(.caption).bold()
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.gray.opacity(0.1))
                                        .clipShape(Capsule())
                                    }
                                }
                                .padding(16)
                                
                                LazyVStack(spacing: 16) {
                                    ForEach(filteredAllEvents.prefix(20)) { event in
                                        if let c = event.legalCase {
                                            NavigationLink(value: c) {
                                                AestheticScheduleRow(event: event)
                                            }
                                            .buttonStyle(.plain)
                                        } else {
                                            AestheticScheduleRow(event: event)
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.bottom, 20)
                            }
                            .background(Color.white)
                            .cornerRadius(16)
                            .shadow(color: .black.opacity(0.03), radius: 8, x: 0, y: 4)
                            .padding(.horizontal)
                            
                            Color.clear.frame(height: 60)
                        }
                        .padding(.vertical)
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: LegalCase.self) { c in
                ReceiptView(legalCase: c)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAddSheet = true } label: {
                        ScheduleToolButton(icon: "plus.circle.fill", text: "日程")
                    }
                    .foregroundStyle(carbonBlack)
                }
            }
            .sheet(isPresented: $showAddSheet) {
                GlobalAddScheduleSheet(activeCases: activeCases)
            }
        }
    }
    
    func isToday(_ date: Date) -> Bool {
        Calendar.current.isDateInToday(date)
    }
}

// MARK: - 📅 组件1：精致日历卡片 (CompactCalendarCard)
struct CompactCalendarCard: View {
    @Binding var selectedDate: Date
    @Binding var isExpanded: Bool
    let events: [Hearing]
    let calendar = Calendar.current
    
    var weekDays: [Date] {
        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: selectedDate)!
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekInterval.start) }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(selectedDate.formatted(.dateTime.year().month()))
                    .font(.headline)
                    .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { isExpanded.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text(isExpanded ? "收起" : "展开")
                        Image(systemName: "chevron.down").rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .font(.caption).bold().foregroundStyle(.secondary)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Color.gray.opacity(0.1)).clipShape(Capsule())
                }
            }
            .padding(16)
            
            if isExpanded {
                DatePicker("选择日期", selection: $selectedDate, displayedComponents: [.date])
                    .datePickerStyle(.graphical)
                    .padding(.horizontal).padding(.bottom, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                HStack(spacing: 0) {
                    ForEach(weekDays, id: \.self) { date in
                        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
                        let isToday = calendar.isDateInToday(date)
                        let hasEvent = events.contains { calendar.isDate($0.date, inSameDayAs: date) }
                        
                        Button { withAnimation { selectedDate = date } } label: {
                            VStack(spacing: 8) {
                                Text(date.formatted(.dateTime.weekday(.abbreviated))).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                                ZStack {
                                    if isSelected { Circle().fill(Color(red: 0.11, green: 0.11, blue: 0.12)).frame(width: 32, height: 32) }
                                    Text(date.formatted(.dateTime.day())).font(.system(size: 15, weight: isSelected ? .bold : .regular)).foregroundStyle(isSelected ? .white : (isToday ? .blue : .primary))
                                }
                                Circle().fill(hasEvent ? Color.red : Color.clear).frame(width: 4, height: 4).opacity(isSelected ? 0 : 1)
                            }
                            .frame(maxWidth: .infinity).contentShape(Rectangle())
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
}

// MARK: - 🚨 组件2：急办事项行 (UrgentListRow) - 仿 MiniStatView 风格
struct UrgentListRow: View {
    let event: Hearing
    
    var daysLeft: Int {
        let diff = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: event.date)).day ?? 0
        return diff
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // 左侧日期块 (类似小票)
            VStack(spacing: 2) {
                Text(event.date.formatted(.dateTime.month().day()))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.primary)
                
                Text(daysLeft == 0 ? "今天" : (daysLeft < 0 ? "过期" : "\(daysLeft)天"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(daysLeft < 0 ? .gray : .red)
            }
            .frame(width: 44, height: 44)
            .background(Color.gray.opacity(0.05))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(daysLeft == 0 ? Color.red.opacity(0.3) : Color.clear, lineWidth: 1)
            )
            
            // 中间信息
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    // 类型标签
                    Text(event.type.rawValue)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(event.type == .hearing ? Color.red.opacity(0.1) : Color.blue.opacity(0.1))
                        .foregroundStyle(event.type == .hearing ? .red : .blue)
                        .cornerRadius(4)
                    
                    Text(event.location.isEmpty ? "地点未定" : event.location)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                
                // 修复：显示名称
                Text(event.name.isEmpty ? (event.summary ?? "日程") : event.name)
                    .font(.subheadline).bold()
                    .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                    .lineLimit(1)
            }
            
            Spacer()
            
            // 右侧案件名
            if let c = event.legalCase {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(c.name)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: 80, alignment: .trailing)
                    
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } else {
                Text("独立")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(12)
        .background(Color(red: 0.98, green: 0.98, blue: 0.99)) // 极淡的灰背景
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.black.opacity(0.03), lineWidth: 1)
        )
    }
}

// MARK: - ⏱ 组件3：TimelineRow
struct TimelineRow: View {
    let event: Hearing; let isLast: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 0) {
                Text(event.date.formatted(date: .omitted, time: .shortened)).font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(.primary).frame(width: 50, alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        Circle().fill(event.type == .hearing ? Color.red : Color.blue).frame(width: 8, height: 8).padding(.top, 4)
                        if !isLast { Rectangle().fill(Color.gray.opacity(0.2)).frame(width: 1).frame(minHeight: 40) }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        // 修复：显示名称
                        Text(event.name.isEmpty ? (event.summary ?? "") : event.name).font(.subheadline).bold().foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                        HStack { Image(systemName: "mappin.and.ellipse"); Text(event.location) }.font(.caption).foregroundStyle(.secondary)
                        if let c = event.legalCase { Text(c.name).font(.caption2).padding(.horizontal, 6).padding(.vertical, 2).background(Color.gray.opacity(0.1)).cornerRadius(4).foregroundStyle(.secondary) }
                    }.padding(.bottom, isLast ? 0 : 24)
                }
            }
        }.padding(.horizontal, 16)
    }
}

// MARK: - 📋 组件4：美化版列表行 (AestheticScheduleRow)
struct AestheticScheduleRow: View {
    let event: Hearing
    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 0) {
                Text(event.date.formatted(.dateTime.month(.abbreviated)).uppercased()).font(.system(size: 10, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 4).background(event.type == .hearing ? Color.red : Color.blue)
                Text(event.date.formatted(.dateTime.day())).font(.system(size: 18, weight: .heavy)).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12)).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.gray.opacity(0.05))
            }.frame(width: 48, height: 52).cornerRadius(8).overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.1), lineWidth: 1))
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    // 修复：显示名称
                    Text(event.name.isEmpty ? (event.summary ?? "无事项") : event.name).font(.subheadline).bold().lineLimit(1).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                    Spacer()
                    Text(event.date.formatted(date: .omitted, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing: 6) {
                    if let c = event.legalCase { Image(systemName: "briefcase.fill").font(.caption2); Text(c.name).font(.caption2) }
                    else { Image(systemName: "person.fill").font(.caption2); Text("独立事务").font(.caption2) }
                    Spacer()
                    if event.legalCase != nil { Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.gray.opacity(0.5)) }
                }.foregroundStyle(.secondary)
            }
        }.padding(12).background(Color(red: 0.975, green: 0.975, blue: 0.985)).cornerRadius(12)
    }
}

// MARK: - ➕ 新建日程弹窗 (GlobalAddScheduleSheet) - 已修复
struct GlobalAddScheduleSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let activeCases: [LegalCase]
    
    // 修复点：增加 title 状态
    @State private var title = ""
    @State private var summary = ""; @State private var location = ""; @State private var date = Date()
    @State private var type: EventType = .other; @State private var selectedCase: LegalCase?
    @State private var isImportant = false; @State private var shouldSync = true
    
    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    Picker("类型", selection: $type) { ForEach(EventType.allCases, id: \.self) { t in Text(t.rawValue).tag(t) } }
                    // 新增：名称输入
                    TextField("日程名称 (如: 张三案开庭)", text: $title)
                    
                    TextField("事项备注 (可选)", text: $summary)
                    TextField("地点 (如: 第五法庭)", text: $location)
                    DatePicker("时间", selection: $date)
                }
                Section("关联与同步") {
                    Picker("关联案件", selection: $selectedCase) { Text("不关联 (独立事务)").tag(nil as LegalCase?); ForEach(activeCases) { c in Text(c.name).tag(c as LegalCase?) } }
                    Toggle("设为急办/重要", isOn: $isImportant); Toggle("同步至系统日历", isOn: $shouldSync)
                }
            }
            .navigationTitle("新建日程").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() }.disabled(title.isEmpty && type == .other) }
            }
            .onChange(of: selectedCase) { _, newCase in
                if let c = newCase, title.isEmpty {
                    title = "\(c.name) \(type.rawValue)"
                }
            }
            .onChange(of: type) { _, newType in
                if let c = selectedCase, (title.isEmpty || title.contains(c.name)) {
                    title = "\(c.name) \(newType.rawValue)"
                }
            }
        }
    }
    
    func save() {
        // 确保 name 有值
        let finalName = title.isEmpty ? type.rawValue : title
        let cleanSum = summary.isEmpty ? nil : summary
        
        // 修复：init 包含 name
        let newEvent = Hearing(name: finalName, date: date, location: location, type: type, summary: cleanSum, isPinned: isImportant)
        if let c = selectedCase { newEvent.legalCase = c }
        modelContext.insert(newEvent)
        Task {
            if shouldSync {
                let suffix = selectedCase?.name ?? "独立事务"
                let syncTitle = "【\(finalName)】- \(suffix)"
                let sysId = await CalendarManager.shared.syncEvent(title: syncTitle, startDate: date, location: location, notes: cleanSum, savedEventId: nil)
                await MainActor.run { if let id = sysId { newEvent.systemEventId = id }; try? modelContext.save(); dismiss() }
            } else { await MainActor.run { try? modelContext.save(); dismiss() } }
        }
    }
}

private struct ScheduleToolButton: View {
    let icon: String; let text: String
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).frame(height: 18)
            Text(text).font(.system(size: 9)).padding(.top, 1).fixedSize()
        }.frame(width: 36, height: 32).contentShape(Rectangle())
    }
}


