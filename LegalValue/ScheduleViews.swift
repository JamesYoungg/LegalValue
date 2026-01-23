import SwiftUI
import SwiftData
import PhotosUI
import PDFKit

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
    
    // 按距离当前时间的近远排序（绝对值），近的在前
    var sortedEvents: [Hearing] {
        legalCase.hearings.sorted {
            abs($0.date.timeIntervalSinceNow) < abs($1.date.timeIntervalSinceNow)
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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
                // 1行2个网格布局
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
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
        .padding(.vertical, 8)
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
    
    // MARK: - 传票 OCR 处理逻辑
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

// MARK: - 日程卡片组件 (深灰渐变 + 显式内容)
struct ScheduleCard: View {
    let event: Hearing
    
    // 渐变灰度深度计算
    var grayIntensity: Double {
        let diff = abs(event.date.timeIntervalSinceNow)
        let day: Double = 86400
        if diff < day { return 0.22 }      // 24小时内：最深灰
        if diff < day * 3 { return 0.15 }  // 3天内：中灰
        if diff < day * 7 { return 0.10 }  // 一周内：浅灰
        return 0.05                       // 较远：极浅灰
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(spacing: 3) {
                    Image(systemName: event.type.icon)
                    Text(event.type.rawValue)
                }
                .font(.system(size: 10, weight: .bold))
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(Color.white).cornerRadius(4)
                
                Spacer()
                
                // 当日紧急程度角标：红底白字，显示剩余小时
                if !event.isPast {
                    let diff = event.date.timeIntervalSinceNow
                    if diff < 86400 && diff > 0 { // 24小时内且未过时
                        let hours = Int(diff / 3600)
                        Text(hours == 0 ? "1h内" : "剩\(hours)h")
                            .font(.system(size: 8, weight: .black))
                            .padding(.horizontal, 4).padding(.vertical, 2)
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .cornerRadius(3)
                    } else if event.isPinned {
                        Image(systemName: "pin.fill").font(.system(size: 8)).foregroundStyle(.red).rotationEffect(.degrees(45))
                    }
                }
            }
            
            // 年份补全显示
            Text(event.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day().hour().minute()))
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .lineLimit(1).minimumScaleFactor(0.8)
            
            // 备注与结果 (小图标 + 文字)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 3) {
                    Image(systemName: "mappin.and.ellipse")
                    Text(event.location.isEmpty ? "未定地点" : event.location).lineLimit(1)
                }
                
                if let res = event.result {
                    HStack(spacing: 3) {
                        Image(systemName: "checkmark.seal.fill")
                        Text(res.rawValue).lineLimit(1)
                    }.foregroundStyle(safeColor(name: res.colorName))
                }
                
                if let sum = event.summary, !sum.isEmpty {
                    HStack(spacing: 3) {
                        Image(systemName: "doc.text.fill")
                        Text(sum).lineLimit(1)
                    }
                }
            }
            .font(.system(size: 9)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 110)
        .padding(10)
        .background(
            LinearGradient(
                colors: [Color.gray.opacity(grayIntensity + 0.05), Color.gray.opacity(grayIntensity)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.gray.opacity(0.1), lineWidth: 0.5)
        )
    }
}

// MARK: - 详情浮窗组件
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
                HStack(alignment: .top) {
                    Image(systemName: event.type.icon).font(.title).foregroundStyle(.blue).frame(width: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(event.type.rawValue).font(.title3).bold()
                        Text(event.date.formatted(.dateTime.locale(Locale(identifier: "zh_CN")).year().month().day().weekday().hour().minute()))
                            .font(.system(.body, design: .monospaced))
                    }
                }
                
                if let att = event.attachment {
                    HStack(spacing: 12) {
                        if let data = att.thumbnailData, let uiImage = UIImage(data: data) {
                            Image(uiImage: uiImage)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: 50, height: 60).cornerRadius(4).clipped()
                        } else {
                            Image(systemName: "doc.text.fill").font(.largeTitle).foregroundStyle(.orange).frame(width: 50)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("关联传票").font(.caption).foregroundStyle(.secondary)
                            Text(att.name).font(.subheadline).lineLimit(1)
                            Text("已同步至工作资料").font(.caption2).foregroundStyle(.green)
                        }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.05))
                    .cornerRadius(12)
                }
                
                HStack(alignment: .top) {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(.gray).frame(width: 40)
                    Text(event.location.isEmpty ? "未填写具体地点" : event.location).font(.headline)
                }
                
                if let sum = event.summary, !sum.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("备注记录").font(.caption).foregroundStyle(.secondary)
                        Text(sum).padding().frame(maxWidth: .infinity, alignment: .leading).background(Color.orange.opacity(0.05)).cornerRadius(8)
                    }
                }
                
                if let res = event.result {
                    HStack {
                        Text("结果:").foregroundStyle(.secondary)
                        Text(res.rawValue).bold().foregroundStyle(safeColor(name: res.colorName))
                    }
                }
            }
            .padding(24)
            
            Spacer()
            
            HStack(spacing: 12) {
                Button(role: .destructive) { showDeleteAlert = true } label: {
                    Text("彻底删除").frame(maxWidth: .infinity).padding().background(Color.red.opacity(0.1)).foregroundStyle(.red).cornerRadius(10)
                }
                Button { isEditing = true } label: {
                    Text("编辑修改").frame(maxWidth: .infinity).padding().background(Color.black).foregroundStyle(.white).cornerRadius(10)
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
                if let sysId = event.systemEventId {
                    CalendarManager.shared.removeEvent(identifier: sysId)
                }
                modelContext.delete(event)
                onClose()
            }
            Button("取消", role: .cancel) {}
        }
    }
}

// MARK: - 录入表单组件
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
    
    var isEditing: Bool { event != nil }
    
    var body: some View {
        NavigationStack {
            Form {
                if parsedData != nil {
                    Section { Label("已智能匹配传票信息", systemImage: "wand.and.stars").foregroundStyle(.purple) }
                }
                
                if let att = tempAttachment {
                    Section("附件处理") {
                        HStack {
                            Image(systemName: "doc.text.fill").foregroundStyle(.orange)
                            Text(att.name).lineLimit(1)
                            Spacer()
                            Text("保存后自动归档").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                
                Section("基本详情") {
                    Picker("事项类型", selection: $type) {
                        ForEach(EventType.allCases, id: \.self) { t in Label(t.rawValue, systemImage: t.icon).tag(t) }
                    }
                    DatePicker("发生时间", selection: $date)
                    TextField("具体地点/线上链接", text: $location)
                }
                
                Section("管理配置") {
                    Toggle(isOn: $shouldSync) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("同步至 iPhone 系统日历")
                            Text("开启后将自动同步并设置提醒").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Toggle(isOn: $isPinned) {
                        Label("固定在首页及详情页", systemImage: "pin.fill").foregroundStyle(.orange)
                    }
                }
                
                Section("结果与备注") {
                    if type == .hearing {
                        Picker("处理结果", selection: $result) {
                            Text("进行中/未出结果").tag(nil as HearingResult?)
                            ForEach(HearingResult.allCases, id: \.self) { r in Text(r.rawValue).tag(r as HearingResult?) }
                        }
                    }
                    TextField("记录关键备注或复盘总结...", text: $summary, axis: .vertical).lineLimit(3...5)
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
            type = e.type; date = e.date; location = e.location; summary = e.summary ?? ""; result = e.result; isPinned = e.isPinned; shouldSync = (e.systemEventId != nil)
        } else if let p = parsedData {
            type = .hearing; if let d = p.courtTime { date = d }; if let l = p.location { location = l }; shouldSync = true
        }
    }
    
    func save() {
        let hearing: Hearing; let cleanSum = summary.isEmpty ? nil : summary
        if let e = event {
            e.type = type; e.date = date; e.location = location; e.summary = cleanSum; e.result = result; e.isPinned = isPinned
            hearing = e
        } else {
            let new = Hearing(date: date, location: location, type: type, summary: cleanSum, result: result, isPinned: isPinned)
            legalCase.hearings.append(new); hearing = new
        }
        
        if let att = tempAttachment {
            hearing.attachment = att
            let folderName = "传票资料"; let targetFolder: AttachmentFolder
            if let existing = legalCase.rootFolders.first(where: { $0.name == folderName }) { targetFolder = existing }
            else { targetFolder = AttachmentFolder(name: folderName, legalCase: legalCase); legalCase.rootFolders.append(targetFolder) }
            att.legalCase = legalCase; att.folder = targetFolder
            if !legalCase.attachments.contains(where: { $0.id == att.id }) { legalCase.attachments.append(att) }
            if !targetFolder.files.contains(where: { $0.id == att.id }) { targetFolder.files.append(att) }
        }
        
        Task {
            if shouldSync {
                let sysId = await CalendarManager.shared.syncEvent(title: "【\(type.rawValue)】\(legalCase.name)", startDate: date, location: location, notes: cleanSum ?? "无", savedEventId: hearing.systemEventId)
                await MainActor.run { if let id = sysId { hearing.systemEventId = id }; try? modelContext.save(); onSave?(); dismiss() }
            } else {
                if let oldId = hearing.systemEventId { CalendarManager.shared.removeEvent(identifier: oldId); hearing.systemEventId = nil }
                await MainActor.run { try? modelContext.save(); onSave?(); dismiss() }
            }
        }
    }
}
