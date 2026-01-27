import SwiftUI
import SwiftData
import PhotosUI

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
                    CompactCalendarCard(selectedDate: $selectedDate, isExpanded: $isCalendarExpanded, events: allHearings)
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
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAddSheet = true } label: { ScheduleToolButton(icon: "plus.circle.fill", text: "日程") }.foregroundStyle(carbonBlack)
                }
            }
            .sheet(isPresented: $showAddSheet) {
                GlobalAddScheduleSheet(activeCases: activeCases).presentationDetents([.large])
            }
        }
    }
    func isToday(_ date: Date) -> Bool { Calendar.current.isDateInToday(date) }
}

// MARK: - 📅 全局新建日程 (包含 OCR)
struct GlobalAddScheduleSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let activeCases: [LegalCase]
    
    @State private var type: EventType = .other
    @State private var name: String = ""
    @State private var date = Date()
    @State private var location = ""
    @State private var summary = ""
    @State private var selectedCase: LegalCase?
    @State private var isImportant = false
    @State private var shouldSync = true
    
    // OCR
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isParsing = false
    @State private var tempAttachment: CaseAttachment?
    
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
                
                // MARK: 2. 类型与 OCR
                Section {
                    Picker("类型", selection: $type) {
                        ForEach(EventType.allCases, id: \.self) { t in Label(t.rawValue, systemImage: t.icon).tag(t) }
                    }
                    
                    if type == .hearing {
                        if isParsing {
                            HStack { ProgressView(); Text(" 正在识别...").font(.caption) }
                        } else {
                            HStack(spacing: 20) {
                                Button { showPhotoPicker = true } label: { Label("图片识别", systemImage: "camera") }
                                    .buttonStyle(.bordered)
                                Button { showFileImporter = true } label: { Label("PDF 识别", systemImage: "doc") }
                                    .buttonStyle(.bordered)
                            }
                            .listRowInsets(EdgeInsets()).padding(.vertical, 8).background(Color.clear)
                        }
                        
                        if let att = tempAttachment {
                            HStack {
                                Text("附件: \(att.name)").font(.caption).lineLimit(1)
                                Spacer()
                                Button("清除") { tempAttachment = nil }.font(.caption).foregroundStyle(.red)
                            }
                        }
                    }
                } header: { Text("类型与识别") }
                
                // MARK: 3. 详细信息 (带 Placeholders)
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("日程名称").font(.caption).foregroundStyle(.secondary)
                        TextField("必填，例如：张三案一审", text: $name)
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
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() }.disabled(name.isEmpty && type == .other) } // 其他类型必填名
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
            .onChange(of: selectedPhotoItem) { _, newItem in if let item = newItem { processPhoto(item) } }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { res in
                if case .success(let urls) = res, let url = urls.first { processFile(url) }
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
        if name.isEmpty, let c = selectedCase { name = "\(c.name)开庭" }
    }
    
    func save() {
        let finalName = name.isEmpty ? type.rawValue : name
        let cleanSum = summary.isEmpty ? nil : summary
        let newEvent = Hearing(name: finalName, date: date, location: location, type: type, summary: cleanSum, isPinned: isImportant)
        if let c = selectedCase { newEvent.legalCase = c }
        
        // 附件处理
        if let att = tempAttachment, let c = selectedCase {
            att.legalCase = c
            att.folder = c.rootFolders.first(where: { $0.name == "传票资料" }) ?? AttachmentFolder(name: "传票资料", legalCase: c)
            if !c.rootFolders.contains(att.folder!) { c.rootFolders.append(att.folder!) }
            c.attachments.append(att)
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

// 辅助组件
struct ScheduleToolButton: View {
    let icon: String; let text: String
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).frame(height: 18)
            Text(text).font(.system(size: 9)).padding(.top, 1).fixedSize()
        }.frame(width: 36, height: 32).contentShape(Rectangle())
    }
}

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
                Text(selectedDate.formatted(.dateTime.year().month())).font(.headline).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                Spacer()
                Button { withAnimation(.spring) { isExpanded.toggle() } } label: {
                    HStack(spacing: 4) { Text(isExpanded ? "收起" : "展开"); Image(systemName: "chevron.down").rotationEffect(.degrees(isExpanded ? 180 : 0)) }
                        .font(.caption).bold().foregroundStyle(.secondary).padding(.horizontal, 10).padding(.vertical, 6).background(Color.gray.opacity(0.1)).clipShape(Capsule())
                }
            }.padding(16)
            if isExpanded {
                DatePicker("选择日期", selection: $selectedDate, displayedComponents: [.date]).datePickerStyle(.graphical).padding(.horizontal).padding(.bottom, 8).transition(.opacity)
            } else {
                HStack(spacing: 0) {
                    ForEach(weekDays, id: \.self) { date in
                        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
                        let hasEvent = events.contains { calendar.isDate($0.date, inSameDayAs: date) }
                        Button { withAnimation { selectedDate = date } } label: {
                            VStack(spacing: 8) {
                                Text(date.formatted(.dateTime.weekday(.abbreviated))).font(.system(size: 11)).foregroundStyle(.secondary)
                                ZStack {
                                    if isSelected { Circle().fill(Color(red: 0.11, green: 0.11, blue: 0.12)).frame(width: 32, height: 32) }
                                    Text(date.formatted(.dateTime.day())).font(.system(size: 15, weight: isSelected ? .bold : .regular)).foregroundStyle(isSelected ? .white : .primary)
                                }
                                Circle().fill(hasEvent ? Color.red : Color.clear).frame(width: 4, height: 4)
                            }.frame(maxWidth: .infinity)
                        }
                    }
                }.padding(.bottom, 16)
            }
        }.background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 8)
    }
}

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
                    Text(event.type.rawValue).font(.system(size: 10, weight: .bold)).padding(.horizontal, 4).padding(.vertical, 2).background(event.type == .hearing ? Color.red.opacity(0.1) : Color.blue.opacity(0.1)).foregroundStyle(event.type == .hearing ? .red : .blue).cornerRadius(4)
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
                    if let c = event.legalCase { Image(systemName: "briefcase.fill").font(.caption2); Text(c.name).font(.caption2) }
                    else { Image(systemName: "person.fill").font(.caption2); Text("独立事务").font(.caption2) }
                    Spacer()
                    if event.legalCase != nil { Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.gray.opacity(0.5)) }
                }.foregroundStyle(.secondary)
            }
        }.padding(12).background(Color(red: 0.975, green: 0.975, blue: 0.985)).cornerRadius(12)
    }
}
