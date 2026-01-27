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
    
    // 1. 近期急办 (未来1个月 + 未完成)
    var urgentEvents: [Hearing] {
        let now = Date()
        let oneMonthLater = Calendar.current.date(byAdding: .month, value: 1, to: now)!
        return allHearings.filter {
            $0.date > now && $0.date < oneMonthLater && $0.result == nil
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
                
                ScrollView {
                    VStack(spacing: 20) {
                        
                        // MARK: - 1. 顶部日历卡片 (可折叠)
                        CompactCalendarCard(
                            selectedDate: $selectedDate,
                            isExpanded: $isCalendarExpanded,
                            events: allHearings
                        )
                        .padding(.horizontal)
                        .padding(.top, 10)
                        
                        // MARK: - 2. 今日安排
                        VStack(spacing: 0) {
                            // 标题头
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
                        
                        // MARK: - 3. 近期急办 (垂直列表样式)
                        if !urgentEvents.isEmpty {
                            VStack(spacing: 0) {
                                HStack {
                                    Label("近期急办", systemImage: "exclamationmark.circle.fill")
                                        .font(.headline)
                                        .foregroundStyle(carbonBlack)
                                    Spacer()
                                    Text("\(urgentEvents.count) 项待办")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(16)
                                
                                VStack(spacing: 0) {
                                    ForEach(Array(urgentEvents.enumerated()), id: \.element.id) { index, event in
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
                                        
                                        // 分割线 (最后一行不显示)
                                        if index < urgentEvents.count - 1 {
                                            Divider().padding(.leading, 56) // 左侧留白对齐文字
                                        }
                                    }
                                }
                                .padding(.bottom, 8)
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
    
    // 获取当前选中日期所在周的7天
    var weekDays: [Date] {
        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: selectedDate)!
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekInterval.start) }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // 顶部标题栏
            HStack {
                Text(selectedDate.formatted(.dateTime.year().month()))
                    .font(.headline)
                    .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                
                Spacer()
                
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(isExpanded ? "收起" : "展开")
                        Image(systemName: "chevron.down")
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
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
            
            if isExpanded {
                // 展开状态：显示月历
                DatePicker(
                    "选择日期",
                    selection: $selectedDate,
                    displayedComponents: [.date]
                )
                .datePickerStyle(.graphical)
                .padding(.horizontal)
                .padding(.bottom, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
                // 选中后自动收起 (可选体验)
                .onChange(of: selectedDate) { _, _ in
                    // withAnimation { isExpanded = false }
                }
            } else {
                // 收起状态：显示精简周视图
                HStack(spacing: 0) {
                    ForEach(weekDays, id: \.self) { date in
                        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
                        let isToday = calendar.isDateInToday(date)
                        let hasEvent = events.contains { calendar.isDate($0.date, inSameDayAs: date) }
                        
                        Button {
                            withAnimation { selectedDate = date }
                        } label: {
                            VStack(spacing: 8) {
                                Text(date.formatted(.dateTime.weekday(.abbreviated)))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                
                                ZStack {
                                    // 选中背景：黑色圆圈
                                    if isSelected {
                                        Circle()
                                            .fill(Color(red: 0.11, green: 0.11, blue: 0.12))
                                            .frame(width: 32, height: 32)
                                    }
                                    
                                    // 日期数字
                                    Text(date.formatted(.dateTime.day()))
                                        .font(.system(size: 15, weight: isSelected ? .bold : .regular))
                                        .foregroundStyle(isSelected ? .white : (isToday ? .blue : .primary))
                                }
                                
                                // 日程标记点 (如果有日程且未被选中)
                                Circle()
                                    .fill(hasEvent ? Color.red : Color.clear)
                                    .frame(width: 4, height: 4)
                                    .opacity(isSelected ? 0 : 1) // 选中时不显示红点，保持干净
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
}

// MARK: - 🚨 组件2：急办事项行 (UrgentListRow) - 类似工作台概览
struct UrgentListRow: View {
    let event: Hearing
    
    // 计算剩余天数
    var daysLeft: Int {
        let diff = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: event.date)).day ?? 0
        return diff
    }
    
    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            // 1. 左侧状态图标
            ZStack {
                Circle()
                    .fill(daysLeft < 0 ? Color.gray.opacity(0.1) : Color.red.opacity(0.1))
                    .frame(width: 40, height: 40)
                
                Image(systemName: daysLeft < 0 ? "exclamationmark.triangle" : "clock.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(daysLeft < 0 ? .gray : .red)
            }
            
            // 2. 中间信息
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(event.summary ?? "无标题事项")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                        .lineLimit(1)
                    
                    if daysLeft == 0 {
                        Text("今天")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .cornerRadius(4)
                    }
                }
                
                Text(event.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(daysLeft < 0 ? .red : .secondary)
            }
            
            Spacer()
            
            // 3. 右侧案件标签
            if let c = event.legalCase {
                Text(c.name)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(4)
                    .lineLimit(1)
                    .frame(maxWidth: 80, alignment: .trailing)
            } else {
                Text("独立")
                    .font(.system(size: 11))
                    .foregroundStyle(.gray.opacity(0.5))
            }
            
            Image(systemName: "chevron.right")
                .font(.caption2)
                .foregroundStyle(.gray.opacity(0.3))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle()) // 扩大点击区域
    }
}

// MARK: - ⏱ 组件3：TimelineRow (保持原样，效果很好)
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
                        Text(event.summary ?? "").font(.subheadline).bold().foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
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
            // 1. 左侧日期方块
            VStack(spacing: 0) {
                Text(event.date.formatted(.dateTime.month(.abbreviated)).uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(event.type == .hearing ? Color.red : Color.blue)
                
                Text(event.date.formatted(.dateTime.day()))
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.gray.opacity(0.05))
            }
            .frame(width: 48, height: 52)
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.1), lineWidth: 1))
            
            // 2. 内容区
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(event.summary ?? "无事项")
                        .font(.subheadline).bold()
                        .lineLimit(1)
                        .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                    
                    Spacer()
                    
                    // 时间
                    Text(event.date.formatted(date: .omitted, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                // 底部信息：案件名
                HStack(spacing: 6) {
                    if let c = event.legalCase {
                        Image(systemName: "briefcase.fill").font(.caption2)
                        Text(c.name).font(.caption2)
                    } else {
                        Image(systemName: "person.fill").font(.caption2)
                        Text("独立事务").font(.caption2)
                    }
                    
                    Spacer()
                    
                    if event.legalCase != nil {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.gray.opacity(0.5))
                    }
                }
                .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(Color(red: 0.975, green: 0.975, blue: 0.985))
        .cornerRadius(12)
    }
}

// MARK: - ➕ 新建日程弹窗
struct GlobalAddScheduleSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let activeCases: [LegalCase]
    
    @State private var summary = ""
    @State private var location = ""
    @State private var date = Date()
    @State private var type: EventType = .other
    @State private var selectedCase: LegalCase?
    @State private var isImportant = false
    @State private var shouldSync = true
    
    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("事项概要 (如: 第一次开庭)", text: $summary)
                    TextField("地点 (如: 第五法庭)", text: $location)
                    DatePicker("时间", selection: $date)
                    Picker("类型", selection: $type) { ForEach(EventType.allCases, id: \.self) { t in Text(t.rawValue).tag(t) } }
                }
                Section("关联与同步") {
                    Picker("关联案件", selection: $selectedCase) {
                        Text("不关联 (独立事务)").tag(nil as LegalCase?)
                        ForEach(activeCases) { c in Text(c.name).tag(c as LegalCase?) }
                    }
                    Toggle("设为急办/重要", isOn: $isImportant)
                    Toggle("同步至系统日历", isOn: $shouldSync)
                }
            }
            .navigationTitle("新建日程").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() }.disabled(summary.isEmpty) }
            }
        }
    }
    
    func save() {
        let newEvent = Hearing(date: date, location: location, type: type, summary: summary, isPinned: isImportant)
        if let c = selectedCase { newEvent.legalCase = c }
        modelContext.insert(newEvent)
        Task {
            if shouldSync {
                let prefix = type.rawValue
                let suffix = selectedCase?.name ?? "独立事务"
                let syncTitle = "【\(prefix)】\(summary) - \(suffix)"
                let sysId = await CalendarManager.shared.syncEvent(title: syncTitle, startDate: date, location: location, notes: summary, savedEventId: nil)
                await MainActor.run { if let id = sysId { newEvent.systemEventId = id }; try? modelContext.save(); dismiss() }
            } else { await MainActor.run { try? modelContext.save(); dismiss() } }
        }
    }
}

// 私有按钮组件
private struct ScheduleToolButton: View {
    let icon: String; let text: String
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).frame(height: 18)
            Text(text).font(.system(size: 9)).padding(.top, 1).fixedSize()
        }.frame(width: 36, height: 32).contentShape(Rectangle())
    }
}
