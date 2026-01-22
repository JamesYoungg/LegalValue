import SwiftUI
import SwiftData
import PhotosUI
import PDFKit

// MARK: - 庭审列表组件
struct HearingListSection: View {
    @Bindable var legalCase: LegalCase
    @Environment(\.modelContext) private var modelContext
    
    // UI 状态
    @State private var showAddSheet = false
    @State private var editingHearing: Hearing?
    
    // 传票识别相关状态
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isParsing = false
    
    // 传递给 InputSheet 的数据
    @State private var parsedDataForSheet: ParsedSummonsData?
    @State private var tempAttachment: CaseAttachment? // 用于取消时回滚
    
    var sortedHearings: [Hearing] {
        legalCase.hearings.sorted { $0.date > $1.date }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("庭审记录", systemImage: "gavel.fill")
                    .font(.headline)
                Spacer()
                
                // [核心功能] 扫描/上传传票入口
                Menu {
                    Button { showPhotoPicker = true } label: { Label("拍照/相册识别", systemImage: "camera") }
                    Button { showFileImporter = true } label: { Label("上传 PDF 传票", systemImage: "doc.text") }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.viewfinder")
                        Text("识别传票").font(.caption).bold()
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(Color.blue.opacity(0.1))
                    .foregroundStyle(.blue)
                    .clipShape(Capsule())
                }
                
                // 手动添加按钮
                Button {
                    parsedDataForSheet = nil
                    tempAttachment = nil
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
                }
            }
            .padding(.horizontal)
            
            if isParsing {
                HStack {
                    ProgressView()
                    Text("正在智能识别传票信息...").font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal)
            }
            
            if sortedHearings.isEmpty {
                if let legacyDate = legalCase.courtDate {
                    // 旧数据兼容显示
                    HStack {
                        VStack(alignment: .leading) {
                            Text("检测到旧版开庭信息").font(.caption).bold()
                            Text(legacyDate.formatted(date: .numeric, time: .shortened)).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("转为一审") { convertLegacyToHearing(date: legacyDate) }
                            .font(.caption).buttonStyle(.borderedProminent).tint(.black)
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                    .padding(.horizontal)
                } else {
                    Text("暂无庭审安排，请上传传票或手动添加").font(.caption).foregroundStyle(.secondary).padding(.horizontal)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(sortedHearings) { hearing in
                            HearingCard(hearing: hearing)
                                .onTapGesture { editingHearing = hearing }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
        .padding(.vertical, 8)
        
        // 弹窗逻辑
        .sheet(isPresented: $showAddSheet) {
            HearingInputSheet(legalCase: legalCase, hearing: nil, parsedData: parsedDataForSheet) {
                // 如果用户保存了，tempAttachment 保留；否则在 onDismiss 里可能需要清理（这里简化处理）
                parsedDataForSheet = nil
                tempAttachment = nil
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $editingHearing) { hearing in
            HearingInputSheet(legalCase: legalCase, hearing: hearing)
                .presentationDetents([.medium, .large])
        }
        
        // 照片选择器
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in
            if let item = newItem { handlePhotoSelection(item) }
        }
        // 文件选择器
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first { handleFileImport(url: url) }
        }
    }
    
    // MARK: - 逻辑处理
    
    func convertLegacyToHearing(date: Date) {
        let h = Hearing(date: date, location: legalCase.courtLocation, stage: .firstInstance)
        legalCase.hearings.append(h)
        legalCase.courtDate = date
    }
    
    func handlePhotoSelection(_ item: PhotosPickerItem) {
        isParsing = true
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                // 1. 生成缩略图并保存附件
                let thumb = SummonsParser.shared.makeThumbnail(from: data)
                let att = CaseAttachment(name: "传票照片_\(Date().formatted(date: .numeric, time: .omitted))", type: .summons, data: data, thumbnail: thumb)
                
                await MainActor.run {
                    legalCase.attachments.append(att)
                    tempAttachment = att
                }
                
                // 2. 识别
                let result = await SummonsParser.shared.parseImage(data: data)
                
                await MainActor.run {
                    isParsing = false
                    parsedDataForSheet = result
                    showAddSheet = true // 弹出带数据的表单
                    selectedPhotoItem = nil
                }
            } else {
                await MainActor.run { isParsing = false }
            }
        }
    }
    
    func handleFileImport(url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        let data = (try? Data(contentsOf: url)) ?? Data()
        url.stopAccessingSecurityScopedResource()
        
        isParsing = true
        
        // 1. 保存附件
        let thumb = SummonsParser.shared.makeThumbnail(from: data)
        let att = CaseAttachment(name: url.lastPathComponent, type: .summons, data: data, thumbnail: thumb)
        legalCase.attachments.append(att)
        tempAttachment = att
        
        // 2. 识别
        let result = SummonsParser.shared.parsePDF(data: data)
        
        parsedDataForSheet = result
        isParsing = false
        showAddSheet = true
    }
}

// MARK: - 庭审单卡片
struct HearingCard: View {
    let hearing: Hearing
    var statusColor: Color {
        if let res = hearing.result { return Color(res.colorName) }
        return hearing.isPast ? .gray : .blue
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(hearing.stage.rawValue)
                    .font(.caption).bold()
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.black.opacity(0.05)).cornerRadius(4)
                Spacer()
                if let res = hearing.result {
                    Text(res.rawValue).font(.caption).bold().foregroundStyle(statusColor)
                } else if hearing.isPast {
                    Text("待复盘").font(.caption).foregroundStyle(.orange)
                } else {
                    Text("待开庭").font(.caption).foregroundStyle(.blue)
                }
            }
            Text(hearing.date.formatted(date: .numeric, time: .shortened))
                .font(.system(.subheadline, design: .monospaced)).fontWeight(.medium)
            Text(hearing.summary ?? hearing.location).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
        }
        .frame(width: 140, height: 90)
        .padding(12)
        .background(Color.white)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(statusColor.opacity(0.3), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.03), radius: 3, x: 0, y: 2)
    }
}

// MARK: - 录入/编辑表单
struct HearingInputSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    var legalCase: LegalCase
    var hearing: Hearing?
    var parsedData: ParsedSummonsData? // 识别出的数据
    var onSave: (() -> Void)?
    
    @State private var stage: HearingStage = .firstInstance
    @State private var date: Date = Date()
    @State private var location: String = ""
    @State private var summary: String = ""
    @State private var result: HearingResult? = nil
    @State private var syncToCalendar: Bool = false
    
    var isEditing: Bool { hearing != nil }
    
    var body: some View {
        NavigationStack {
            Form {
                if parsedData != nil {
                    Section {
                        Label("已根据传票自动填写信息", systemImage: "wand.and.stars")
                            .font(.caption).foregroundStyle(.purple)
                        if let cn = parsedData?.caseNumber {
                            HStack {
                                Text("识别案号").foregroundStyle(.secondary)
                                Spacer()
                                Text(cn).bold()
                            }
                        }
                    }
                }
                
                Section("开庭信息") {
                    Picker("阶段", selection: $stage) {
                        ForEach(HearingStage.allCases, id: \.self) { s in Text(s.rawValue).tag(s) }
                    }
                    DatePicker("时间", selection: $date)
                    TextField("地点 (如: 第三法庭)", text: $location)
                }
                
                Section("庭后复盘") {
                    if date > Date() {
                        Text("尚未到达开庭时间，暂无法录入结果。").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Picker("庭审结果", selection: $result) {
                            Text("未出结果").tag(nil as HearingResult?)
                            ForEach(HearingResult.allCases, id: \.self) { r in Text(r.rawValue).tag(r as HearingResult?) }
                        }
                        TextField("一句话总结", text: $summary, axis: .vertical).lineLimit(3...5)
                    }
                }
                
                if !isEditing {
                    Section {
                        Toggle("同步至系统日历", isOn: $syncToCalendar)
                    } header: { Text("自动化") }
                }
            }
            .navigationTitle(isEditing ? "编辑庭审" : "新增庭审")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() } }
            }
            .onAppear { loadInitialData() }
        }
    }
    
    func loadInitialData() {
        if let h = hearing {
            stage = h.stage; date = h.date; location = h.location
            summary = h.summary ?? ""; result = h.result
        } else if let p = parsedData {
            // 使用识别数据
            if let d = p.courtTime { date = d }
            if let l = p.location { location = l }
            // 尝试更新案号
            if let cn = p.caseNumber, !cn.isEmpty { legalCase.caseNumber = cn }
            smartPredictStage()
        } else {
            smartPredictStage()
            if let d = legalCase.courtDate { date = d }
            location = legalCase.courtLocation
        }
    }
    
    func smartPredictStage() {
        if let last = legalCase.hearings.max(by: { $0.date < $1.date }) {
            switch last.stage {
            case .firstInstance: stage = .secondInstance
            case .secondInstance: stage = .execution
            case .preTrial: stage = .firstInstance
            default: break
            }
            if location.isEmpty { location = last.location }
        }
    }
    
    func save() {
        if let h = hearing {
            h.stage = stage; h.date = date; h.location = location
            h.summary = summary; h.result = result
        } else {
            let newHearing = Hearing(date: date, location: location, stage: stage, summary: summary, result: result)
            legalCase.hearings.append(newHearing)
        }
        
        // 更新主页卡片时间
        if let latest = legalCase.hearings.sorted(by: { $0.date > $1.date }).first {
            legalCase.courtDate = latest.date
            legalCase.courtLocation = latest.location
        }
        
        try? modelContext.save()
        onSave?()
        dismiss()
    }
}
