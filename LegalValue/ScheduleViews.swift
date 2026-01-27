import SwiftUI
import SwiftData
import PhotosUI
import PDFKit

// MARK: - 1. 日程列表组件
struct ScheduleListSection: View {
    @Bindable var legalCase: LegalCase
    @Binding var selectedEvent: Hearing?
    @Environment(\.modelContext) private var modelContext
    
    @State private var showAddSheet = false
    @State private var hearingToDelete: Hearing?
    @State private var showDeleteScheduleAlert = false
    
    // 按距离当前时间的近远排序（绝对值），近的在前
    var sortedEvents: [Hearing] {
        legalCase.hearings.sorted {
            abs($0.date.timeIntervalSinceNow) < abs($1.date.timeIntervalSinceNow)
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 头部：标题与新增
            HStack {
                Label("日程提醒", systemImage: "calendar.badge.clock")
                    .font(.headline)
                Spacer()
                
                Button {
                    showAddSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                        Text("新增日程")
                    }
                    .font(.caption).bold()
                    .padding(.vertical, 6).padding(.horizontal, 12)
                    .background(Color.black).foregroundStyle(.white).clipShape(Capsule())
                }
            }
            .padding(.horizontal)
            
            if sortedEvents.isEmpty {
                ContentUnavailableView {
                    Label("暂无日程", systemImage: "calendar")
                } description: {
                    Text("记录开庭、期限或会见安排")
                }
                .frame(height: 120)
                .background(Color.gray.opacity(0.05)).cornerRadius(12).padding(.horizontal)
            } else {
                VStack(spacing: 12) {
                    ForEach(sortedEvents) { event in
                        ScheduleCard(event: event)
                            .onTapGesture { selectedEvent = event }
                            .contextMenu {
                                Button(role: .destructive) {
                                    hearingToDelete = event
                                    showDeleteScheduleAlert = true
                                } label: { Label("删除", systemImage: "trash") }
                            }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 12)
        .alert("确认删除该日程？", isPresented: $showDeleteScheduleAlert) {
            Button("删除", role: .destructive) {
                if let h = hearingToDelete {
                    if let sysId = h.systemEventId { CalendarManager.shared.removeEvent(identifier: sysId) }
                    modelContext.delete(h)
                    try? modelContext.save()
                    hearingToDelete = nil
                }
            }
            Button("取消", role: .cancel) {}
        }
        .sheet(isPresented: $showAddSheet) {
            ScheduleInputSheet(legalCase: legalCase, event: nil)
                .presentationDetents([.large])
        }
    }
}

// MARK: - 2. 日程卡片组件
struct ScheduleCard: View {
    let event: Hearing
    
    var urgencyColor: Color {
        if event.isPast { return .gray }
        let diff = event.date.timeIntervalSinceNow
        if diff < 86400 * 2 { return .red }
        if diff < 86400 * 7 { return .orange }
        return .blue
    }
    
    var body: some View {
        HStack(spacing: 0) {
            Rectangle().fill(urgencyColor).frame(width: 5)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    // 显示自定义类型名称 (displayType) 和图标
                    HStack(spacing: 4) {
                        Image(systemName: event.displayIcon)
                            .font(.system(size: 10))
                        Text(event.displayType)
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(urgencyColor.opacity(0.8)).cornerRadius(4)
                    
                    Spacer()
                    Text(event.date.formatted(.dateTime.month().day().hour().minute()))
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(urgencyColor)
                }
                
                Text(event.name.isEmpty ? "无标题日程" : event.name)
                    .font(.system(size: 16, weight: .bold))
                    .lineLimit(2)
                    .foregroundStyle(.primary)
                
                Divider()
                
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.and.ellipse")
                        Text(event.location.isEmpty ? "地点未填" : event.location)
                    }
                    .font(.caption).foregroundStyle(.secondary)
                    
                    Spacer()
                    if let res = event.result {
                        Text(res.rawValue)
                            .font(.caption).bold()
                            .foregroundStyle(safeColor(name: res.colorName))
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.white).cornerRadius(12)
        .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
}

// MARK: - 3. 详情预览页
struct ScheduleDetailView: View {
    @Bindable var hearing: Hearing
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showEditSheet = false
    @State private var showFilePreview = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 16) {
                        // 显示自定义图标
                        Image(systemName: hearing.displayIcon)
                            .font(.system(size: 50)).foregroundStyle(Color.blue)
                            .padding().background(Color.blue.opacity(0.1)).clipShape(Circle())
                        
                        VStack(spacing: 8) {
                            Text(hearing.name.isEmpty ? hearing.displayType : hearing.name)
                                .font(.title2).bold().multilineTextAlignment(.center)
                            Text(hearing.date.formatted(date: .complete, time: .shortened))
                                .font(.headline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 20).frame(maxWidth: .infinity)
                    
                    if let attachment = hearing.attachment {
                        Button { showFilePreview = true } label: {
                            HStack(spacing: 16) {
                                Image(systemName: "doc.text.fill").font(.title).foregroundStyle(.orange)
                                VStack(alignment: .leading) {
                                    Text("关联文件").font(.caption).foregroundStyle(.secondary)
                                    Text(attachment.name).font(.subheadline).bold().lineLimit(1).foregroundStyle(.primary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            .padding(16).background(Color.white).cornerRadius(16)
                            .shadow(color: .black.opacity(0.05), radius: 5)
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Label("地点", systemImage: "mappin").font(.caption).foregroundStyle(.secondary)
                        Text(hearing.location.isEmpty ? "未填写" : hearing.location).padding().frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white).cornerRadius(12)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Label("备注", systemImage: "note.text").font(.caption).foregroundStyle(.secondary)
                        Text(hearing.summary ?? "无备注").padding().frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white).cornerRadius(12)
                    }
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.gray) } }
                ToolbarItem(placement: .topBarTrailing) { Button("编辑") { showEditSheet = true } }
            }
            .sheet(isPresented: $showEditSheet) {
                ScheduleInputSheet(legalCase: hearing.legalCase!, event: hearing)
            }
            .sheet(isPresented: $showFilePreview) {
                if let att = hearing.attachment {
                    FileManageSheet(attachment: att) {
                        hearing.attachment = nil; modelContext.delete(att)
                    }
                }
            }
        }
    }
}

// MARK: - 4. 录入表单组件 (重构版：拆分视图以解决编译器超时问题)
struct ScheduleInputSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var legalCase: LegalCase
    var event: Hearing?
    
    // 数据查询：自定义标签
    @Query(sort: \EventTypeTag.order) private var allTypeTags: [EventTypeTag]
    
    // 表单字段
    @State private var typeEnum: EventType = .hearing
    @State private var selectedTypeName: String = "开庭"
    @State private var selectedTypeIcon: String = "hammer.fill"
    
    @State private var name: String = ""
    @State private var date: Date = Date()
    @State private var location: String = ""
    @State private var summary: String = ""
    @State private var result: HearingResult? = nil
    @State private var isPinned: Bool = true
    @State private var shouldSync: Bool = true
    
    // 自定义类型 Sheet 状态
    @State private var showAddTypeSheet = false
    @State private var newTypeName = ""
    @State private var newTypeIcon = "star.fill"
    
    // OCR 相关状态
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
                typeSelectionSection
                smartParseSection
                basicInfoSection
                detailInfoSection
                settingsSection
            }
            .navigationTitle(event == nil ? "新建日程" : "编辑日程")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                seedTagsIfEmpty()
                loadData()
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
            .onChange(of: selectedPhotoItem) { _, newItem in if let item = newItem { processPhoto(item) } }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first { processFile(url) }
            }
            .sheet(isPresented: $showAddTypeSheet) {
                addTypeSheetContent
            }
        }
    }
    
    // MARK: - Subviews (拆分以优化编译性能)
    
    private var typeSelectionSection: some View {
        Section {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 12) {
                ForEach(allTypeTags) { tag in
                    TypeSelectionCell(
                        name: tag.name,
                        icon: tag.icon,
                        isSelected: selectedTypeName == tag.name
                    )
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
                    .contextMenu {
                        if !tag.isSystem {
                            Button(role: .destructive) {
                                modelContext.delete(tag)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
                
                Button {
                    showAddTypeSheet = true
                } label: {
                    VStack(spacing: 6) {
                        Circle()
                            .fill(Color(uiColor: .systemGroupedBackground))
                            .frame(width: 44, height: 44)
                            .overlay(Image(systemName: "plus").foregroundStyle(.blue))
                        Text("自定义")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 8)
        } header: {
            Text("日程类型")
        }
    }
    
    @ViewBuilder
    private var smartParseSection: some View {
        if selectedTypeName.contains("开庭") || selectedTypeName.contains("传票") {
            Section {
                if isParsing {
                    HStack { ProgressView(); Text(" 正在识别传票内容...").font(.caption) }
                } else {
                    HStack(spacing: 20) {
                        Button { showPhotoPicker = true } label: {
                            Label("图片识别", systemImage: "camera.viewfinder").frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered)
                        
                        Button { showFileImporter = true } label: {
                            Label("PDF 识别", systemImage: "doc.text.viewfinder").frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered)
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
    }
    
    private var basicInfoSection: some View {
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
                Text("发生时间").font(.caption).foregroundStyle(.secondary)
                DatePicker("", selection: $date).labelsHidden()
            }
            .padding(.vertical, 4)
            
            VStack(alignment: .leading, spacing: 6) {
                Text("地点 / 方式").font(.caption).foregroundStyle(.secondary)
                TextField("选填，例如：第五法庭", text: $location)
            }
            .padding(.vertical, 4)
        } header: { Text("核心信息") }
    }
    
    private var detailInfoSection: some View {
        Section {
            if selectedTypeName.contains("开庭") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("开庭结果").font(.caption).foregroundStyle(.secondary)
                    Picker("", selection: $result) {
                        Text("进行中 / 待定").tag(nil as HearingResult?)
                        ForEach(HearingResult.allCases, id: \.self) { r in Text(r.rawValue).tag(r as HearingResult?) }
                    }
                    .pickerStyle(.menu).labelsHidden()
                }
                .padding(.vertical, 4)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text("事项备注").font(.caption).foregroundStyle(.secondary)
                TextField("选填...", text: $summary, axis: .vertical).lineLimit(3...6)
            }
            .padding(.vertical, 4)
        } header: { Text("详细记录") }
    }
    
    private var settingsSection: some View {
        Section {
            Toggle("同步至 iPhone 日历", isOn: $shouldSync)
            Toggle("在首页置顶显示", isOn: $isPinned)
        } header: { Text("提醒设置") }
    }
    
    private var addTypeSheetContent: some View {
        NavigationStack {
            Form {
                TextField("类型名称 (如：谈话)", text: $newTypeName)
                Section(header: Text("选择图标")) {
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
                // ✅ 修复：必须包裹在 Button 中，不能直接写赋值语句
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showAddTypeSheet = false }
                }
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
    
    // MARK: - 辅助组件与逻辑
    
    struct TypeSelectionCell: View {
        let name: String
        let icon: String
        let isSelected: Bool
        
        var body: some View {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(isSelected ? Color.blue : Color(uiColor: .systemGroupedBackground))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: icon)
                        .font(.system(size: 20))
                        .foregroundStyle(isSelected ? .white : .primary)
                }
                Text(name)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .blue : .secondary)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
    }
    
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
    
    func loadData() {
        if let e = event {
            selectedTypeName = e.displayType
            selectedTypeIcon = e.displayIcon
            typeEnum = e.type
            name = e.name
            date = e.date
            location = e.location
            summary = e.summary ?? ""
            result = e.result
            isPinned = e.isPinned
            shouldSync = (e.systemEventId != nil)
            tempAttachment = e.attachment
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
                await MainActor.run { fillFromOCR(res); isParsing = false; selectedPhotoItem = nil }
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
        fillFromOCR(res)
        isParsing = false
    }

    func fillFromOCR(_ data: ParsedSummonsData?) {
        guard let d = data else { return }
        if let t = d.courtTime { self.date = t }
        if let l = d.location { self.location = l }
        if self.name.isEmpty { self.name = "\(legalCase.name)开庭" }
    }
    
    func save() {
        let finalName = name
        
        let hearing: Hearing
        if let e = event {
            e.name = finalName
            e.date = date
            e.location = location
            e.summary = summary
            e.result = result
            e.isPinned = isPinned
            e.type = typeEnum
            e.storedTypeName = selectedTypeName
            e.storedTypeIcon = selectedTypeIcon
            hearing = e
        } else {
            let new = Hearing(
                name: finalName,
                date: date,
                location: location,
                stage: .other,
                type: typeEnum,
                summary: summary,
                result: result,
                isPinned: isPinned,
                systemEventId: nil,
                customTypeName: selectedTypeName,
                customIconName: selectedTypeIcon
            )
            legalCase.hearings.append(new)
            hearing = new
        }
        
        if let att = tempAttachment {
            if att.legalCase == nil {
                att.legalCase = legalCase
                att.folder = legalCase.rootFolders.first(where: { $0.name == "传票资料" }) ?? AttachmentFolder(name: "传票资料", legalCase: legalCase)
                if !legalCase.rootFolders.contains(att.folder!) { legalCase.rootFolders.append(att.folder!) }
                legalCase.attachments.append(att)
            }
            hearing.attachment = att
        }
        
        Task {
            if shouldSync {
                let sysId = await CalendarManager.shared.syncEvent(
                    title: finalName,
                    startDate: date,
                    location: location,
                    notes: summary,
                    savedEventId: hearing.systemEventId
                )
                await MainActor.run {
                    if let id = sysId { hearing.systemEventId = id }
                    try? modelContext.save(); dismiss()
                }
            } else {
                if let oldId = hearing.systemEventId {
                    CalendarManager.shared.removeEvent(identifier: oldId)
                    hearing.systemEventId = nil
                }
                await MainActor.run { try? modelContext.save(); dismiss() }
            }
        }
    }
}
