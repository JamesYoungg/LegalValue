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
                    Text(event.type.rawValue)
                        .font(.system(size: 10, weight: .bold))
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
                        Image(systemName: hearing.type.icon)
                            .font(.system(size: 50)).foregroundStyle(Color.blue)
                            .padding().background(Color.blue.opacity(0.1)).clipShape(Circle())
                        
                        VStack(spacing: 8) {
                            Text(hearing.name.isEmpty ? hearing.type.rawValue : hearing.name)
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

// MARK: - 4. 录入表单组件 (已全重构)
struct ScheduleInputSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var legalCase: LegalCase
    var event: Hearing?
    
    // 表单字段
    @State private var type: EventType = .hearing
    @State private var name: String = ""
    @State private var date: Date = Date()
    @State private var location: String = ""
    @State private var summary: String = ""
    @State private var result: HearingResult? = nil
    @State private var isPinned: Bool = true
    @State private var shouldSync: Bool = true
    
    // OCR 相关状态
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isParsing = false
    @State private var tempAttachment: CaseAttachment?
    
    var body: some View {
        NavigationStack {
            Form {
                // MARK: 1. 类型选择
                Section {
                    Picker("日程类型", selection: $type) {
                        ForEach(EventType.allCases, id: \.self) { t in
                            Label(t.rawValue, systemImage: t.icon).tag(t)
                        }
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("类型选择")
                }
                
                // MARK: 2. 智能识别 (仅开庭显示)
                if type == .hearing {
                    Section {
                        if isParsing {
                            HStack { ProgressView(); Text(" 正在识别传票内容...").font(.caption) }
                        } else {
                            HStack(spacing: 20) {
                                Button {
                                    showPhotoPicker = true
                                } label: {
                                    Label("图片识别", systemImage: "camera.viewfinder")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                
                                Button {
                                    showFileImporter = true
                                } label: {
                                    Label("PDF 传票识别", systemImage: "doc.text.viewfinder")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                            }
                            .listRowInsets(EdgeInsets()) // 移除默认边距让按钮更好看
                            .padding(.vertical, 8)
                            .background(Color.clear)
                        }
                        
                        if let att = tempAttachment {
                            HStack {
                                Image(systemName: "paperclip").foregroundStyle(.blue)
                                Text("已提取附件: \(att.name)").font(.caption).lineLimit(1)
                                Spacer()
                                Button("清除") { tempAttachment = nil }.font(.caption).foregroundStyle(.red)
                            }
                        }
                    } header: {
                        Text("智能填单 (支持图片与PDF)")
                    }
                }
                
                // MARK: 3. 基础信息
                Section {
                    // 名称
                    VStack(alignment: .leading, spacing: 6) {
                        Text("日程名称").font(.caption).foregroundStyle(.secondary)
                        TextField("必填，例如：\(legalCase.name)一审开庭", text: $name)
                    }
                    .padding(.vertical, 4)
                    
                    // 时间
                    VStack(alignment: .leading, spacing: 6) {
                        Text("发生时间").font(.caption).foregroundStyle(.secondary)
                        DatePicker("", selection: $date).labelsHidden()
                    }
                    .padding(.vertical, 4)
                    
                    // 地点
                    VStack(alignment: .leading, spacing: 6) {
                        Text("地点 / 方式").font(.caption).foregroundStyle(.secondary)
                        TextField("选填，例如：第五法庭 / 腾讯会议", text: $location)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("核心信息")
                }
                
                // MARK: 4. 详细记录
                Section {
                    if type == .hearing {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("开庭结果 (可选)").font(.caption).foregroundStyle(.secondary)
                            Picker("", selection: $result) {
                                Text("进行中 / 待定").tag(nil as HearingResult?)
                                ForEach(HearingResult.allCases, id: \.self) { r in
                                    Text(r.rawValue).tag(r as HearingResult?)
                                }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                        }
                        .padding(.vertical, 4)
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("事项备注").font(.caption).foregroundStyle(.secondary)
                        TextField("选填，记录需注意的事项...", text: $summary, axis: .vertical)
                            .lineLimit(3...6)
                    }
                    .padding(.vertical, 4)
                    
                } header: {
                    Text("详细记录")
                }
                
                // MARK: 5. 配置
                Section {
                    Toggle("同步至 iPhone 系统日历", isOn: $shouldSync)
                    Toggle("在首页置顶显示", isOn: $isPinned)
                } header: {
                    Text("提醒设置")
                }
            }
            .navigationTitle(event == nil ? "新建日程" : "编辑日程")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() } }
            }
            .onAppear { loadData() }
            // 图片选择器
            .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
            .onChange(of: selectedPhotoItem) { _, newItem in
                if let item = newItem { processPhoto(item) }
            }
            // 文件选择器
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first { processFile(url) }
            }
        }
    }
    
    // MARK: - 逻辑处理
    
    func loadData() {
        if let e = event {
            type = e.type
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
                // 1. 生成附件
                let thumb = SummonsParser.shared.makeThumbnail(from: data)
                let att = CaseAttachment(name: "传票照片_\(Date().formatted(date: .numeric, time: .omitted))", type: .summons, data: data, thumbnail: thumb)
                await MainActor.run { self.tempAttachment = att }
                
                // 2. 识别内容
                let res = await SummonsParser.shared.parseImage(data: data)
                await MainActor.run {
                    fillFromOCR(res)
                    isParsing = false
                    selectedPhotoItem = nil
                }
            } else { await MainActor.run { isParsing = false } }
        }
    }
    
    func processFile(_ url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        let data = (try? Data(contentsOf: url)) ?? Data()
        
        isParsing = true
        // 1. 生成附件
        let thumb = SummonsParser.shared.makeThumbnail(from: data)
        let att = CaseAttachment(name: url.lastPathComponent, type: .summons, data: data, thumbnail: thumb)
        self.tempAttachment = att
        
        // 2. 识别内容
        let res = SummonsParser.shared.parsePDF(data: data)
        fillFromOCR(res)
        isParsing = false
    }
    
    func fillFromOCR(_ data: ParsedSummonsData?) {
        guard let d = data else { return }
        if let t = d.courtTime { self.date = t }
        if let l = d.location { self.location = l }
        // 注意：不强制覆盖标题，仅当标题为空时，给一个默认提示
        if self.name.isEmpty {
            self.name = "\(legalCase.name)开庭"
        }
    }
    
    func save() {
        // 最终名称兜底：如果用户还没填，就用类型
        let finalName = name.isEmpty ? type.rawValue : name
        
        let hearing: Hearing
        if let e = event {
            e.type = type; e.name = finalName; e.date = date; e.location = location; e.summary = summary; e.result = result; e.isPinned = isPinned; hearing = e
        } else {
            let new = Hearing(name: finalName, date: date, location: location, type: type, summary: summary, result: result, isPinned: isPinned)
            legalCase.hearings.append(new); hearing = new
        }
        
        // 保存附件
        if let att = tempAttachment {
            if att.legalCase == nil { // 是新加的
                att.legalCase = legalCase
                att.folder = legalCase.rootFolders.first(where: { $0.name == "传票资料" }) ?? AttachmentFolder(name: "传票资料", legalCase: legalCase)
                if !legalCase.rootFolders.contains(att.folder!) { legalCase.rootFolders.append(att.folder!) }
                legalCase.attachments.append(att)
            }
            hearing.attachment = att
        }
        
        // 系统日历同步逻辑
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
