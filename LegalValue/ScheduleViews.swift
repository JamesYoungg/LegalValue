import SwiftUI
import SwiftData
import PhotosUI
import PDFKit

// MARK: - 安全颜色映射
func safeColor(name: String) -> Color {
    switch name {
    case "green": return .green
    case "red": return .red
    case "orange": return .orange
    case "blue": return .blue
    case "purple": return .purple
    default: return .gray
    }
}

// MARK: - 日程列表组件
struct ScheduleListSection: View {
    @Bindable var legalCase: LegalCase
    @Binding var selectedEvent: Hearing?
    @Environment(\.modelContext) private var modelContext
    
    @State private var showAddSheet = false
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isParsing = false
    
    @State private var parsedDataForSheet: ParsedSummonsData?
    @State private var tempAttachment: CaseAttachment?
    
    var sortedEvents: [Hearing] {
        legalCase.hearings.sorted { $0.date > $1.date }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 头部
            HStack {
                Label("日程提醒", systemImage: "calendar.badge.clock")
                    .font(.headline)
                Spacer()
                
                Menu {
                    Button { showPhotoPicker = true } label: { Label("拍照/相册识别", systemImage: "camera") }
                    Button { showFileImporter = true } label: { Label("上传 PDF 传票", systemImage: "doc.text") }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.viewfinder")
                        Text("识别传票").font(.caption).bold()
                    }
                    .padding(.vertical, 6).padding(.horizontal, 10)
                    .background(Color.blue.opacity(0.1)).foregroundStyle(.blue).clipShape(Capsule())
                }
                
                Button {
                    parsedDataForSheet = nil; tempAttachment = nil
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3).foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                }
            }
            .padding(.horizontal)
            
            if isParsing {
                HStack { ProgressView(); Text("正在分析...").font(.caption).foregroundStyle(.secondary) }
                    .padding(.horizontal)
            }
            
            if sortedEvents.isEmpty {
                 ContentUnavailableView {
                     Label("暂无日程", systemImage: "calendar")
                 } description: {
                     Text("点击“+”添加开庭、会见或期限提醒")
                 }
                 .frame(height: 140)
                 .background(Color.gray.opacity(0.05)).cornerRadius(12).padding(.horizontal)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(sortedEvents) { event in
                            ScheduleCard(event: event)
                                .onTapGesture {
                                    withAnimation(.spring()) { selectedEvent = event }
                                }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
        .padding(.vertical, 8)
        .sheet(isPresented: $showAddSheet) {
            ScheduleInputSheet(
                legalCase: legalCase,
                event: nil,
                parsedData: parsedDataForSheet,
                tempAttachment: tempAttachment
            ) {
                // 保存回调：归档逻辑已在 save() 中处理，这里只需清理
                tempAttachment = nil
                parsedDataForSheet = nil
            }
            .presentationDetents([.medium, .large])
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in if let item = newItem { handlePhotoSelection(item) } }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first { handleFileImport(url: url) }
        }
    }
    
    // MARK: - 归档与文件处理
    func autoArchiveSummons(_ attachment: CaseAttachment) {
        let folderName = "传票资料"
        let targetFolder: AttachmentFolder
        
        if let existingFolder = legalCase.rootFolders.first(where: { $0.name == folderName }) {
            targetFolder = existingFolder
        } else {
            targetFolder = AttachmentFolder(name: folderName, legalCase: legalCase)
            // 确保新文件夹被添加到案件中
            if !legalCase.rootFolders.contains(where: { $0.id == targetFolder.id }) {
                legalCase.rootFolders.append(targetFolder)
            }
        }
        
        // 建立关联
        attachment.legalCase = legalCase
        attachment.folder = targetFolder
        
        // [修复] 使用 contains(where:) 通过 ID 判断，避免 Equatable 报错
        if !legalCase.attachments.contains(where: { $0.id == attachment.id }) {
            legalCase.attachments.append(attachment)
        }
        if !targetFolder.files.contains(where: { $0.id == attachment.id }) {
            targetFolder.files.append(attachment)
        }
        
        try? modelContext.save()
    }
    
    func handlePhotoSelection(_ item: PhotosPickerItem) {
        isParsing = true
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                let thumb = SummonsParser.shared.makeThumbnail(from: data)
                let att = CaseAttachment(name: "传票_\(Date().formatted(date: .numeric, time: .omitted))", type: .summons, data: data, thumbnail: thumb)
                
                await MainActor.run { tempAttachment = att }
                
                let result = await SummonsParser.shared.parseImage(data: data)
                await MainActor.run { isParsing = false; parsedDataForSheet = result; showAddSheet = true; selectedPhotoItem = nil }
            } else { await MainActor.run { isParsing = false } }
        }
    }
    
    func handleFileImport(url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        let data = (try? Data(contentsOf: url)) ?? Data()
        url.stopAccessingSecurityScopedResource()
        isParsing = true
        
        let thumb = SummonsParser.shared.makeThumbnail(from: data)
        let att = CaseAttachment(name: url.lastPathComponent, type: .summons, data: data, thumbnail: thumb)
        
        tempAttachment = att
        let result = SummonsParser.shared.parsePDF(data: data)
        parsedDataForSheet = result; isParsing = false; showAddSheet = true
    }
}

// MARK: - 卡片组件 (优先显示地点)
struct ScheduleCard: View {
    let event: Hearing
    var statusColor: Color {
        if let res = event.result { return safeColor(name: res.colorName) }
        return event.isPast ? .gray : (event.type == .hearing ? .blue : .orange)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 4) {
                    Image(systemName: event.type.icon)
                        .foregroundStyle(event.type == .hearing ? .red : (event.isPast ? .gray : .blue))
                    Text(event.type.rawValue)
                }
                .font(.caption).bold()
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color.black.opacity(0.05)).cornerRadius(4)
                
                Spacer()
                
                if event.isPinned {
                    Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.red).rotationEffect(.degrees(45))
                }
                
                if let res = event.result {
                    Text(res.rawValue).font(.caption).bold().foregroundStyle(statusColor)
                } else if event.isPast {
                    Text("待复盘").font(.caption).foregroundStyle(.orange)
                }
            }
            
            // 中文日期
            Text(event.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).month().day().hour().minute()))
                .font(.system(.subheadline, design: .monospaced))
                .fontWeight(.medium)
            
            // 优先显示地点，没有才显示备注
            if !event.location.isEmpty {
                HStack(spacing: 2) {
                    Image(systemName: "mappin.and.ellipse").font(.caption2)
                    Text(event.location)
                }
                .font(.caption2).foregroundStyle(.primary).lineLimit(1)
            } else if let summary = event.summary, !summary.isEmpty {
                Text(summary)
                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            } else {
                Text(event.type == .hearing ? "待定地点" : "无备注")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .frame(width: 150, height: 100)
        .padding(12)
        .background(Color.white)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(statusColor.opacity(0.3), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.03), radius: 3, x: 0, y: 2)
    }
}

// MARK: - 详情浮窗
struct EventDetailPopup: View {
    @Bindable var event: Hearing
    var onClose: () -> Void
    @Environment(\.modelContext) private var modelContext
    @State private var isEditing = false
    @State private var showDeleteAlert = false
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { event.isPinned.toggle() } label: {
                    Image(systemName: event.isPinned ? "pin.fill" : "pin")
                        .foregroundStyle(event.isPinned ? .red : .gray)
                        .padding(8).background(Color.gray.opacity(0.1)).clipShape(Circle())
                }
                Spacer()
                Text("日程详情").font(.headline)
                Spacer()
                Button { onClose() } label: {
                    Image(systemName: "xmark").foregroundStyle(.gray)
                        .padding(8).background(Color.gray.opacity(0.1)).clipShape(Circle())
                }
            }
            .padding()
            Divider()
            
            VStack(alignment: .leading, spacing: 16) {
                // 1. 类型与时间
                HStack(alignment: .top) {
                    Image(systemName: event.type.icon).font(.title).foregroundStyle(.blue).frame(width: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(event.type.rawValue).font(.title3).bold()
                        Text(event.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day().weekday().hour().minute()))
                            .font(.system(.body, design: .monospaced))
                    }
                }
                
                // 2. 附件预览
                if let att = event.attachment {
                    HStack(spacing: 12) {
                        if let data = att.thumbnailData, let uiImage = UIImage(data: data) {
                            Image(uiImage: uiImage)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: 50, height: 60).cornerRadius(4).clipped()
                        } else {
                            Image(systemName: att.type == .summons ? "doc.text.fill" : "doc.fill")
                                .font(.largeTitle).foregroundStyle(.orange).frame(width: 50)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("关联传票").font(.caption).foregroundStyle(.secondary)
                            Text(att.name).font(.subheadline).lineLimit(1)
                            Text("已归档").font(.caption2).foregroundStyle(.green)
                        }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.05))
                    .cornerRadius(12)
                }
                
                // 3. 地点
                HStack(alignment: .top) {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(.gray).frame(width: 40)
                    Text(event.location.isEmpty ? "未填写地点" : event.location).font(.headline)
                }
                
                // 4. 阶段
                if event.type == .hearing {
                    HStack {
                        Image(systemName: "list.bullet.rectangle").foregroundStyle(.gray).frame(width: 40)
                        Text(event.stage.rawValue).padding(.horizontal, 8).padding(.vertical, 2).background(Color.blue.opacity(0.1)).cornerRadius(4)
                    }
                }
                
                // 5. 备注
                if let sum = event.summary, !sum.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("备注/复盘").font(.caption).foregroundStyle(.secondary)
                        Text(sum).padding().frame(maxWidth: .infinity, alignment: .leading).background(Color.orange.opacity(0.05)).cornerRadius(8)
                    }
                }
                
                // 6. 结果
                if event.type == .hearing, let res = event.result {
                    HStack { Text("结果:").foregroundStyle(.secondary); Text(res.rawValue).bold().foregroundStyle(safeColor(name: res.colorName)) }
                }
            }
            .padding(24)
            
            Spacer()
            
            HStack(spacing: 12) {
                Button(role: .destructive) { showDeleteAlert = true } label: {
                    Text("删除").frame(maxWidth: .infinity).padding().background(Color.red.opacity(0.1)).foregroundStyle(.red).cornerRadius(10)
                }
                Button { isEditing = true } label: {
                    Text("编辑").frame(maxWidth: .infinity).padding().background(Color.black).foregroundStyle(.white).cornerRadius(10)
                }
            }
            .padding(20)
        }
        .frame(width: 320, height: 600)
        .background(Color.white).cornerRadius(24).shadow(radius: 20)
        .sheet(isPresented: $isEditing) {
            ScheduleInputSheet(legalCase: event.legalCase!, event: event, parsedData: nil, tempAttachment: nil, onSave: nil)
        }
        .alert("确认删除？", isPresented: $showDeleteAlert) {
            Button("删除", role: .destructive) {
                // [Sync] 1. 从日历移除
                if let sysId = event.systemEventId {
                    CalendarManager.shared.removeEvent(identifier: sysId)
                }
                // 2. 从数据库删除
                modelContext.delete(event)
                onClose()
            }
            Button("取消", role: .cancel) {}
        }
    }
}

// MARK: - 录入表单
struct ScheduleInputSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    var legalCase: LegalCase
    var event: Hearing?
    var parsedData: ParsedSummonsData?
    var tempAttachment: CaseAttachment?
    var onSave: (() -> Void)?
    
    @State private var type: EventType = .hearing
    @State private var stage: HearingStage = .firstInstance
    @State private var date: Date = Date()
    @State private var location: String = ""
    @State private var summary: String = ""
    @State private var result: HearingResult? = nil
    @State private var isPinned: Bool = true
    
    // [新增] 显式的同步开关，默认开启
    @State private var shouldSync: Bool = true
    
    var isEditing: Bool { event != nil }
    
    var body: some View {
        NavigationStack {
            Form {
                if parsedData != nil {
                    Section { Label("已自动识别传票信息", systemImage: "wand.and.stars").foregroundStyle(.purple) }
                }
                
                if let att = tempAttachment {
                    Section("关联文件") {
                        HStack {
                            Image(systemName: "doc.text.fill").foregroundStyle(.orange)
                            Text(att.name).lineLimit(1)
                            Spacer()
                            Text("将自动归档").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                
                Section("基本信息") {
                    Picker("类型", selection: $type) { ForEach(EventType.allCases, id: \.self) { t in Label(t.rawValue, systemImage: t.icon).tag(t) } }
                    if type == .hearing {
                        Picker("审理阶段", selection: $stage) { ForEach(HearingStage.allCases, id: \.self) { s in Text(s.rawValue).tag(s) } }
                    }
                    DatePicker("时间", selection: $date)
                    TextField("地点/方式", text: $location)
                }
                
                // [位置] 这里就是你要找的开关
                Section("提醒与管理") {
                    Toggle(isOn: $shouldSync) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("同步到系统日历")
                            Text("将写入iPhone自带日历以获取提醒").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    
                    Toggle(isOn: $isPinned) {
                        Label("显示在首页卡片", systemImage: "pin.fill").foregroundStyle(.orange)
                    }
                }
                
                Section("记录") {
                    if type == .hearing {
                        Picker("结果", selection: $result) { Text("未出结果").tag(nil as HearingResult?); ForEach(HearingResult.allCases, id: \.self) { r in Text(r.rawValue).tag(r as HearingResult?) } }
                    }
                    TextField("备注/总结", text: $summary, axis: .vertical).lineLimit(3...5)
                }
            }
            .navigationTitle(isEditing ? "编辑日程" : "新增日程")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() } }
            }
            .onAppear { loadData() }
        }
    }
    
    func loadData() {
        if let e = event {
            type = e.type
            stage = e.stage
            date = e.date
            location = e.location
            summary = e.summary ?? ""
            result = e.result
            isPinned = e.isPinned
            // 如果已有系统ID，说明之前同步过，开关自动打开
            shouldSync = (e.systemEventId != nil)
        } else if let p = parsedData {
            type = .hearing
            if let d = p.courtTime { date = d }
            if let l = p.location { location = l }
            // 新识别的传票默认开启同步
            shouldSync = true
        }
    }
    
    func save() {
        // 1. 构造/更新对象
        let hearingToSave: Hearing
        let cleanSummary = summary.isEmpty ? nil : summary
        
        if let e = event {
            e.type = type; e.stage = stage; e.date = date; e.location = location; e.summary = cleanSummary; e.result = result; e.isPinned = isPinned
            hearingToSave = e
        } else {
            let new = Hearing(date: date, location: location, stage: stage, type: type, summary: cleanSummary, result: result, isPinned: isPinned)
            legalCase.hearings.append(new)
            hearingToSave = new
        }
        
        // 2. 处理附件
        if let att = tempAttachment {
            hearingToSave.attachment = att
            let folderName = "传票资料"
            let targetFolder: AttachmentFolder
            if let existing = legalCase.rootFolders.first(where: { $0.name == folderName }) {
                targetFolder = existing
            } else {
                targetFolder = AttachmentFolder(name: folderName, legalCase: legalCase)
                if !legalCase.rootFolders.contains(where: { $0.id == targetFolder.id }) {
                    legalCase.rootFolders.append(targetFolder)
                }
            }
            att.legalCase = legalCase
            att.folder = targetFolder
            if !legalCase.attachments.contains(where: { $0.id == att.id }) {
                legalCase.attachments.append(att)
            }
            if !targetFolder.files.contains(where: { $0.id == att.id }) {
                targetFolder.files.append(att)
            }
        }
        
        // 3. [Sync] 根据开关决定是否同步
        Task {
            if shouldSync {
                let calTitle = "【\(type.rawValue)】\(legalCase.name)"
                let calNotes = "阶段：\(stage.rawValue)\n备注：\(cleanSummary ?? "无")"
                
                let sysId = await CalendarManager.shared.syncEvent(
                    title: calTitle,
                    startDate: date,
                    location: location,
                    notes: calNotes,
                    savedEventId: hearingToSave.systemEventId
                )
                
                await MainActor.run {
                    if let id = sysId { hearingToSave.systemEventId = id }
                    finishSave()
                }
            } else {
                // 如果用户关闭了开关，且之前已经同步过，应该删除系统日历事件
                if let oldId = hearingToSave.systemEventId {
                    CalendarManager.shared.removeEvent(identifier: oldId)
                    await MainActor.run {
                        hearingToSave.systemEventId = nil
                        finishSave()
                    }
                } else {
                    await MainActor.run { finishSave() }
                }
            }
        }
    }
    
    func finishSave() {
        try? modelContext.save()
        onSave?()
        dismiss()
    }
}
