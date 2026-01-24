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

// MARK: - 2. 日程卡片组件
struct ScheduleCard: View {
    let event: Hearing
    var grayIntensity: Double {
        let diff = abs(event.date.timeIntervalSinceNow)
        let day: Double = 86400
        if diff < day { return 0.22 }
        if diff < day * 3 { return 0.15 }
        return 0.08
    }
    
    var urgencyColor: Color {
        let diff = event.date.timeIntervalSinceNow
        if diff < 86400 && diff > 0 { return .red }
        if diff < 86400 * 3 && diff > 0 { return .orange }
        return .blue.opacity(0.4)
    }
    
    var body: some View {
        HStack(spacing: 0) {
            // 左侧色条
            Rectangle().fill(urgencyColor).frame(width: 6)
            
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: event.type.icon)
                        Text(event.type.rawValue)
                    }
                    .font(.system(size: 14, weight: .black))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.white).cornerRadius(6)
                    
                    Spacer()
                    
                    if !event.isPast {
                        let diff = event.date.timeIntervalSinceNow
                        if diff < 86400 && diff > 0 {
                            Text("即将开始").font(.system(size: 12, weight: .heavy))
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(Color.red).foregroundStyle(.white).cornerRadius(6)
                        } else if event.isPinned {
                            Image(systemName: "pin.fill").font(.system(size: 14)).foregroundStyle(.red).rotationEffect(.degrees(45))
                        }
                    }
                }
                
                // 巨幕日期字体
                Text(event.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).month().day().hour().minute()))
                    .font(.system(size: 18, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.primary)
                
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "mappin.and.ellipse")
                        Text(event.location.isEmpty ? "未定地点" : event.location).font(.system(size: 14, weight: .medium))
                    }
                    if let sum = event.summary, !sum.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "doc.text.fill")
                            Text(sum).font(.system(size: 14)).lineLimit(2)
                        }
                    }
                    if let res = event.result {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.seal.fill")
                            Text(res.rawValue).bold()
                        }.font(.system(size: 14)).foregroundStyle(safeColor(name: res.colorName))
                    }
                }
                .foregroundStyle(.secondary)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(
            LinearGradient(
                colors: [Color.gray.opacity(grayIntensity + 0.05), Color.gray.opacity(grayIntensity)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.gray.opacity(0.1), lineWidth: 1))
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
                    
                    // 1. 头部信息
                    VStack(spacing: 16) {
                        Image(systemName: hearing.type.icon)
                            .font(.system(size: 60))
                            .foregroundStyle(Color.blue)
                            .padding()
                            .background(Color.blue.opacity(0.1))
                            .clipShape(Circle())
                        
                        VStack(spacing: 8) {
                            Text(hearing.type == .hearing ? hearing.stage.rawValue : hearing.type.rawValue)
                                .font(.title2).bold()
                            
                            Text(hearing.date.formatted(date: .complete, time: .shortened))
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 20)
                    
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
                        Text("案件状态:")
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
            // ✅ 使用 SharedComponents 里的 FileManageSheet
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
        if att.type == .summons { return "gavel.fill" }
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
    
    @State private var type: EventType = .hearing
    @State private var date: Date = Date()
    @State private var location: String = ""
    @State private var summary: String = ""
    @State private var result: HearingResult? = nil
    @State private var isPinned: Bool = true
    @State private var shouldSync: Bool = true
    
    @State private var customTypeTitle: String = ""
    
    var body: some View {
        NavigationStack {
            Form {
                if parsedData != nil { Section { Label("已自动填充传票关键信息", systemImage: "wand.and.stars").foregroundStyle(.purple) } }
                
                Section("事项基本详情") {
                    Picker("事项类型", selection: $type) {
                        ForEach(EventType.allCases, id: \.self) { t in Label(t.rawValue, systemImage: t.icon).tag(t) }
                    }
                    
                    if type == .other {
                        TextField("具体事项名称 (如：谈话、取证、截止日期)", text: $customTypeTitle)
                    }
                    
                    DatePicker("发生时间", selection: $date)
                    TextField("具体地点/线上链接", text: $location)
                }
                
                Section("管理与结果") {
                    if type == .hearing {
                        Picker("处理结果", selection: $result) {
                            Text("进行中/待定").tag(nil as HearingResult?)
                            ForEach(HearingResult.allCases, id: \.self) { r in Text(r.rawValue).tag(r as HearingResult?) }
                        }
                    }
                    TextField("详细记录处理过程或自定义结果...", text: $summary, axis: .vertical).lineLimit(3...8)
                }
                
                Section("提醒配置") {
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
        }
    }
    
    func loadData() {
        if let e = event {
            type = e.type; date = e.date; location = e.location; summary = e.summary ?? ""; result = e.result; isPinned = e.isPinned; shouldSync = (e.systemEventId != nil)
            if e.type == .other { customTypeTitle = e.summary?.components(separatedBy: "\n").first ?? "" }
        } else if let p = parsedData {
            type = .hearing; if let d = p.courtTime { date = d }; if let l = p.location { location = l }; shouldSync = true
        }
    }
    
    func save() {
        let hearing: Hearing
        let finalSummary = (type == .other && !customTypeTitle.isEmpty) ? customTypeTitle + "\n" + summary : summary
        let cleanSum = finalSummary.isEmpty ? nil : finalSummary
        
        if let e = event {
            e.type = type; e.date = date; e.location = location; e.summary = cleanSum; e.result = result; e.isPinned = isPinned; hearing = e
        } else {
            let new = Hearing(date: date, location: location, type: type, summary: cleanSum, result: result, isPinned: isPinned)
            legalCase.hearings.append(new); hearing = new
        }
        
        if let att = tempAttachment {
            hearing.attachment = att
            let targetFolder = legalCase.rootFolders.first(where: { $0.name == "传票资料" }) ?? AttachmentFolder(name: "传票资料", legalCase: legalCase)
            if !legalCase.rootFolders.contains(targetFolder) { legalCase.rootFolders.append(targetFolder) }
            att.legalCase = legalCase; att.folder = targetFolder
            if !legalCase.attachments.contains(att) { legalCase.attachments.append(att) }
        }
        
        Task {
            if shouldSync {
                let displayTitle = (type == .other && !customTypeTitle.isEmpty) ? customTypeTitle : type.rawValue
                let sysId = await CalendarManager.shared.syncEvent(title: "【\(displayTitle)】\(legalCase.name)", startDate: date, location: location, notes: cleanSum ?? "无", savedEventId: hearing.systemEventId)
                await MainActor.run { if let id = sysId { hearing.systemEventId = id }; try? modelContext.save(); onSave?(); dismiss() }
            } else {
                if let oldId = hearing.systemEventId { CalendarManager.shared.removeEvent(identifier: oldId); hearing.systemEventId = nil }
                await MainActor.run { try? modelContext.save(); onSave?(); dismiss() }
            }
        }
    }
}
