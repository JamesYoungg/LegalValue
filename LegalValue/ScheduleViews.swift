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
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isParsing = false
    
    @State private var parsedDataForSheet: ParsedSummonsData?
    @State private var tempAttachment: CaseAttachment?
    
    // 长按删除状态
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
            // 头部：标题与识别按钮
            HStack {
                Label("日程提醒", systemImage: "calendar.badge.clock")
                    .font(.headline)
                Spacer()
                
                // 传票识别入口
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
                
                // 普通新增入口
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
                HStack {
                    ProgressView()
                    Text("正在智能提取传票信息...").font(.caption).foregroundStyle(.secondary)
                }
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
                // 布局：通栏大卡片布局，填满屏幕
                VStack(spacing: 12) {
                    ForEach(sortedEvents) { event in
                        ScheduleCard(event: event)
                            .onTapGesture {
                                // 点击只选中，触发父视图的 .sheet
                                selectedEvent = event
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    hearingToDelete = event
                                    showDeleteScheduleAlert = true
                                } label: {
                                    Label("删除该日程", systemImage: "trash")
                                }
                            }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 12)
        // 删除确认弹窗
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
            ScheduleInputSheet(
                legalCase: legalCase,
                event: nil,
                parsedData: parsedDataForSheet,
                tempAttachment: tempAttachment
            ) {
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
    
    func handlePhotoSelection(_ item: PhotosPickerItem) {
        isParsing = true
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                let thumb = SummonsParser.shared.makeThumbnail(from: data)
                let att = CaseAttachment(name: "传票_\(Date().formatted(date: .numeric, time: .omitted))", type: .summons, data: data, thumbnail: thumb)
                await MainActor.run { tempAttachment = att }
                let result = await SummonsParser.shared.parseImage(data: data)
                await MainActor.run {
                    isParsing = false
                    parsedDataForSheet = result
                    showAddSheet = true // 触发弹窗
                    selectedPhotoItem = nil
                }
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

// MARK: - 2. 日程卡片组件
struct ScheduleCard: View {
    let event: Hearing
    
    // 计算紧急程度颜色
    var urgencyColor: Color {
        if event.isPast { return .gray }
        let diff = event.date.timeIntervalSinceNow
        if diff < 86400 * 2 { return .red } // 2天内
        if diff < 86400 * 7 { return .orange } // 7天内
        return .blue
    }
    
    var body: some View {
        HStack(spacing: 0) {
            // 左侧色条
            Rectangle().fill(urgencyColor).frame(width: 5)
            
            VStack(alignment: .leading, spacing: 10) {
                // 第一行：类型标签 + 时间
                HStack {
                    // 类型 Badge
                    Text(event.type.rawValue)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(urgencyColor.opacity(0.8)).cornerRadius(4)
                    
                    Spacer()
                    
                    // 时间显示 (日期 + 时间)
                    Text(event.date.formatted(.dateTime.month().day().hour().minute()))
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(urgencyColor)
                }
                
                // 第二行：标题名称 (核心重点)
                Text(event.name.isEmpty ? event.type.rawValue : event.name)
                    .font(.system(size: 17, weight: .bold)) // 加大字号
                    .lineLimit(2) // 支持换行
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                
                Divider()
                
                // 第三行：地点 + 结果
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.and.ellipse")
                        Text(event.location.isEmpty ? "未定地点" : event.location)
                    }
                    .font(.caption).foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    // 仅当有结果时才显示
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
        .background(Color.white)
        .cornerRadius(12)
        // 阴影与边框优化
        .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
}

// MARK: - 3. 详情预览页 (ScheduleDetailView)
struct ScheduleDetailView: View {
    @Bindable var hearing: Hearing
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // 控制弹窗
    @State private var showFilePreview = false
    @State private var showEditSheet = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    
                    // 1. 头部信息：标题与类型
                    VStack(spacing: 16) {
                        Image(systemName: hearing.type.icon)
                            .font(.system(size: 50))
                            .foregroundStyle(Color.blue)
                            .padding()
                            .background(Color.blue.opacity(0.1))
                            .clipShape(Circle())
                        
                        VStack(spacing: 8) {
                            Text(hearing.name.isEmpty ? hearing.type.rawValue : hearing.name)
                                .font(.title2).bold()
                                .multilineTextAlignment(.center)
                            
                            Text(hearing.date.formatted(date: .complete, time: .shortened))
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 20)
                    .frame(maxWidth: .infinity)
                    
                    // 2. 通用关联附件卡片
                    if let attachment = hearing.attachment {
                        Button {
                            showFilePreview = true
                        } label: {
                            HStack(spacing: 16) {
                                Image(systemName: attachmentTypeIcon(attachment))
                                    .font(.title)
                                    .foregroundStyle(.orange)
                                    .frame(width: 50, height: 50)
                                    .background(Color.orange.opacity(0.1))
                                    .cornerRadius(12)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(attachment.type == .summons ? "关联传票" : "关联附件")
                                        .font(.caption).bold().foregroundStyle(.secondary)
                                    
                                    Text(attachment.name)
                                        .font(.subheadline).bold()
                                        .lineLimit(1)
                                        .foregroundStyle(.primary)
                                    
                                    Text("点击预览或管理")
                                        .font(.caption2)
                                        .foregroundStyle(.blue)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            .padding(16)
                            .background(Color.white)
                            .cornerRadius(16)
                            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    // 3. 地点
                    if !hearing.location.isEmpty {
                        HStack(spacing: 16) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.title2).foregroundStyle(.gray)
                            Text(hearing.location)
                                .font(.body)
                            Spacer()
                        }
                        .padding()
                        .background(Color.white)
                        .cornerRadius(16)
                    }
                    
                    // 4. 备注
                    if let summary = hearing.summary, !summary.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("备注与复盘记录").font(.caption).foregroundStyle(.secondary)
                            Text(summary)
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.gray.opacity(0.05))
                                .cornerRadius(12)
                        }
                        .padding()
                        .background(Color.white)
                        .cornerRadius(16)
                    }
                    
                    // 5. 案件状态
                    HStack {
                        Text("所属案件:")
                        Text(hearing.legalCase?.name ?? "未关联")
                            .foregroundStyle(.blue)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top)
                    
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.gray.opacity(0.6))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("编辑") { showEditSheet = true }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            // 使用 SharedComponents 里的 FileManageSheet
            .sheet(isPresented: $showFilePreview) {
                if let att = hearing.attachment {
                    FileManageSheet(attachment: att) {
                        hearing.attachment = nil
                        modelContext.delete(att)
                    }
                }
            }
            .sheet(isPresented: $showEditSheet) {
                ScheduleInputSheet(legalCase: hearing.legalCase!, event: hearing, parsedData: nil, tempAttachment: nil, onSave: nil)
            }
        }
    }
    
    func attachmentTypeIcon(_ att: CaseAttachment) -> String {
        if att.type == .summons { return "scroll" }
        if att.name.lowercased().hasSuffix("pdf") { return "doc.text.fill" }
        return "doc.fill"
    }
}

// MARK: - 4. 录入表单组件 (ScheduleInputSheet)
struct ScheduleInputSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var legalCase: LegalCase
    var event: Hearing?
    var parsedData: ParsedSummonsData?
    var tempAttachment: CaseAttachment?
    var onSave: (() -> Void)?
    
    // 表单状态
    @State private var type: EventType = .hearing
    @State private var title: String = "" // 日程标题
    @State private var date: Date = Date()
    @State private var location: String = ""
    @State private var summary: String = ""
    @State private var result: HearingResult? = nil
    @State private var isPinned: Bool = true
    @State private var shouldSync: Bool = true
    
    var body: some View {
        NavigationStack {
            Form {
                if parsedData != nil {
                    Section {
                        Label("已自动填充传票关键信息", systemImage: "wand.and.stars")
                            .foregroundStyle(.purple)
                    }
                }
                
                // 1. 类型选择与标题 (置顶)
                Section("事项类型与名称") {
                    Picker("类型", selection: $type) {
                        ForEach(EventType.allCases, id: \.self) { t in
                            Label(t.rawValue, systemImage: t.icon).tag(t)
                        }
                    }
                    .pickerStyle(.menu)
                    
                    TextField("日程名称 (如：一审开庭)", text: $title)
                        .font(.headline)
                }
                
                // 2. 核心信息
                Section("时间与地点") {
                    DatePicker("发生时间", selection: $date)
                    TextField("具体地点/线上链接", text: $location)
                }
                
                // 3. 动态内容 (仅开庭显示结果，其他显示备注)
                Section("详细记录") {
                    if type == .hearing {
                        Picker("开庭结果 (可选)", selection: $result) {
                            Text("进行中/待定").tag(nil as HearingResult?)
                            ForEach(HearingResult.allCases, id: \.self) { r in
                                Text(r.rawValue).tag(r as HearingResult?)
                            }
                        }
                    }
                    
                    TextField("备注信息...", text: $summary, axis: .vertical)
                        .lineLimit(3...8)
                }
                
                // 4. 配置
                Section("提醒与配置") {
                    Toggle("同步至 iPhone 系统日历", isOn: $shouldSync)
                    Toggle("在首页及详情页置顶", isOn: $isPinned)
                }
            }
            .navigationTitle(event != nil ? "编辑日程" : "新增日程")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() } }
            }
            .onAppear { loadData() }
            .onChange(of: type) { _, newType in
                // 切换类型时：
                // 1. 清理开庭结果
                if newType != .hearing { result = nil }
                // 2. 如果标题是空的，或者标题是上一个类型的默认标题，则尝试智能填充
                if title.isEmpty || (EventType.allCases.map { "\(legalCase.name)\($0.rawValue)" }.contains(title)) {
                    title = "\(legalCase.name)\(newType.rawValue)"
                }
            }
        }
    }
    
    func loadData() {
        if let e = event {
            // 编辑模式
            type = e.type
            title = e.name // 加载标题
            date = e.date
            location = e.location
            summary = e.summary ?? ""
            result = e.result
            isPinned = e.isPinned
            shouldSync = (e.systemEventId != nil)
        } else if let p = parsedData {
            // 传票识别模式：强制设为开庭
            type = .hearing
            title = "\(legalCase.name)开庭" // 传票默认标题
            if let d = p.courtTime { date = d }
            if let l = p.location { location = l }
            shouldSync = true
        } else {
            // 普通新增模式：自动填入默认标题
            title = "\(legalCase.name)开庭" // 默认是开庭
        }
    }
    
    func save() {
        // 如果标题还是空，强制用类型填充
        let finalTitle = title.isEmpty ? type.rawValue : title
        let cleanSum = summary.isEmpty ? nil : summary
        
        let hearing: Hearing
        
        if let e = event {
            e.type = type; e.name = finalTitle; e.date = date; e.location = location; e.summary = cleanSum; e.result = result; e.isPinned = isPinned; hearing = e
        } else {
            let new = Hearing(name: finalTitle, date: date, location: location, type: type, summary: cleanSum, result: result, isPinned: isPinned)
            legalCase.hearings.append(new); hearing = new
        }
        
        // 如果有附件关联
        if let att = tempAttachment {
            hearing.attachment = att
            let targetFolder = legalCase.rootFolders.first(where: { $0.name == "传票资料" }) ?? AttachmentFolder(name: "传票资料", legalCase: legalCase)
            if !legalCase.rootFolders.contains(targetFolder) { legalCase.rootFolders.append(targetFolder) }
            att.legalCase = legalCase; att.folder = targetFolder
            if !legalCase.attachments.contains(att) { legalCase.attachments.append(att) }
        }
        
        // 处理日历同步
        Task {
            if shouldSync {
                // 系统日历也使用具体的 Title
                let sysId = await CalendarManager.shared.syncEvent(title: finalTitle, startDate: date, location: location, notes: cleanSum ?? "无", savedEventId: hearing.systemEventId)
                await MainActor.run {
                    if let id = sysId { hearing.systemEventId = id }
                    try? modelContext.save()
                    onSave?()
                    dismiss()
                }
            } else {
                if let oldId = hearing.systemEventId {
                    CalendarManager.shared.removeEvent(identifier: oldId)
                    hearing.systemEventId = nil
                }
                await MainActor.run {
                    try? modelContext.save()
                    onSave?()
                    dismiss()
                }
            }
        }
    }
}
