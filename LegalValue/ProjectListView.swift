import SwiftUI
import SwiftData

// MARK: - 基础枚举与配置
enum SortOption {
    case dateDesc, moneyDesc
}

enum NavigationTarget: Hashable {
    case archived
}

struct ProjectListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<LegalCase> { !$0.isArchived }, sort: \LegalCase.createDate, order: .reverse) private var activeCases: [LegalCase]
    
    // [检查限制逻辑]
    @AppStorage("isVIPUser") private var isVIPUser = false
    @Query private var totalCases: [LegalCase]
    
    // 控制周刊卡片
    @AppStorage("showWeeklyNews") private var showWeeklyNews = true
    
    @State private var navigationPath = NavigationPath()
    @State private var showAddSheet = false
    @State private var searchText = ""
    @State private var sortOption: SortOption = .dateDesc
    @State private var showDeleteAlert = false
    @State private var caseToDelete: LegalCase?
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                Color(red: 0.95, green: 0.95, blue: 0.97).ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 16) {
                        
                        // MARK: - 1. 每日律言 (雷打不动，永远显示)
                        if searchText.isEmpty {
                            DailyWisdomView()
                                .padding(.horizontal)
                                .padding(.top, 10)
                        }
                        
                        // MARK: - 2. 核心内容区域
                        if filteredCases.isEmpty {
                            // --- 空状态引导 ---
                            if searchText.isEmpty {
                                VStack(spacing: 24) {
                                    ContentUnavailableView(
                                        "暂无进行中工作",
                                        systemImage: "briefcase",
                                        description: Text("点击右上角 + 开始你的第一个案件")
                                    )
                                    .frame(height: 200)
                                    
                                    // 即使没数据，也展示额度条
                                    if !isVIPUser {
                                        limitProgressBar
                                            .opacity(0.8)
                                    }
                                }
                                .padding(.top, 20)
                            } else {
                                ContentUnavailableView.search(text: searchText)
                            }
                        } else {
                            // --- 有数据状态 ---
                            if searchText.isEmpty {
                                // 概览组件
                                MiniStatView(cases: activeCases, title: "进行中概览")
                                    .padding(.horizontal)
                                
                                // 免费限额进度条
                                if !isVIPUser {
                                    limitProgressBar
                                }
                            }
                            
                            // 列表头
                            listHeader
                            
                            // 案件列表
                            caseList
                        }
                    }
                    .padding(.bottom, 80)
                }
            }
            .navigationTitle("工作台")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索项目名称...")
            .navigationDestination(for: LegalCase.self) { c in ReceiptView(legalCase: c) }
            .navigationDestination(for: NavigationTarget.self) { target in
                if target == .archived { ArchivedListView() }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    // 仅保留注入数据的闪光按钮
                    Button { injectRealisticData() } label: { Image(systemName: "sparkles").foregroundStyle(.purple) }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(.black) }
                }
            }
            .sheet(isPresented: $showAddSheet) { AddWorkSheet() }
            .alert("彻底删除案件？", isPresented: $showDeleteAlert) {
                Button("删除", role: .destructive) { if let c = caseToDelete { modelContext.delete(c) } }
                Button("取消", role: .cancel) {}
            } message: { Text("警告：此操作将永久抹除案件及所有关联流水。") }
            .environment(\.locale, .init(identifier: "zh-Hans"))
        }
    }
    
    // MARK: - 拆分的视图组件
    
    var limitProgressBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("免费体验额度", systemImage: "info.circle").font(.caption2).bold().foregroundStyle(.secondary)
                Spacer()
                Text("\(totalCases.count) / 5").font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
            }
            ProgressView(value: Double(totalCases.count), total: 5)
                .tint(totalCases.count >= 4 ? .orange : .blue)
                .scaleEffect(x: 1, y: 0.8)
            Text("升级 Pro 专业版可解锁无限案件录入").font(.system(size: 9)).foregroundStyle(.gray.opacity(0.8))
        }
        .padding(12).background(Color.white).cornerRadius(12).padding(.horizontal)
    }
    
    var listHeader: some View {
        HStack {
            Text("项目明细列表").font(.headline).foregroundStyle(.secondary)
            Spacer()
            Menu {
                Picker("排序", selection: $sortOption) {
                    Label("按创建时间", systemImage: "calendar").tag(SortOption.dateDesc)
                    Label("按标的金额", systemImage: "yensign.circle").tag(SortOption.moneyDesc)
                }
            } label: { Image(systemName: "arrow.up.arrow.down.circle").foregroundStyle(.black) }
            
            Button {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                navigationPath.append(NavigationTarget.archived)
            } label: { Image(systemName: "archivebox").foregroundStyle(.black) }
        }.padding(.horizontal)
    }
    
    var caseList: some View {
        LazyVStack(spacing: 12) {
            ForEach(filteredCases) { c in
                NavigationLink(value: c) {
                    ProjectCardView(legalCase: c)
                }
                .contextMenu {
                    Button { navigationPath.append(c) } label: { Label("详情", systemImage: "doc.text") }
                    Button(role: .destructive) {
                        caseToDelete = c; showDeleteAlert = true
                    } label: { Label("删除案件", systemImage: "trash") }
                }
            }
        }
        .padding(.horizontal)
        .buttonStyle(.plain)
    }
    
    var filteredCases: [LegalCase] {
        let list = searchText.isEmpty ? activeCases : activeCases.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        return list.sorted { sortOption == .dateDesc ? $0.createDate > $1.createDate : $0.revenueCap > $1.revenueCap }
    }
    
    // MARK: - 真实数据注入 (江苏青年律师·生存奋斗版)
        private func injectRealisticData() {
            // 1. 彻底清洗旧数据
            try? modelContext.delete(model: LegalCase.self)
            try? modelContext.delete(model: FlowItem.self)
            try? modelContext.delete(model: Hearing.self)
            try? modelContext.save()

            let calendar = Calendar.current
            let now = Date()
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy-MM-dd HH:mm"
            
            // --- 辅助函数 ---
            func addFlow(to legalCase: LegalCase, offset: Int, name: String, type: ItemType, value: Double, note: String = "") {
                guard let d = calendar.date(byAdding: .day, value: offset, to: now) else { return }
                let item = FlowItem(date: d, name: name, type: type, value: value, note: note)
                item.legalCase = legalCase
                modelContext.insert(item)
            }
            
            func addHearing(to legalCase: LegalCase, offset: Int, hour: Int, loc: String, type: EventType, summary: String, result: HearingResult? = nil) {
                guard let dDay = calendar.date(byAdding: .day, value: offset, to: now),
                      let dFinal = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dDay) else { return }
                
                let h = Hearing(
                    date: dFinal,
                    location: loc,
                    type: type,
                    summary: summary,
                    result: result,
                    isPinned: offset > 0 && offset < 7 // 一周内的置顶
                )
                h.legalCase = legalCase
                modelContext.insert(h)
            }

            // ==========================================
            // CASE 1: 劳动争议 (年轻律师的“口粮”案)
            // 状态：进行中 | 坐标：南京建邺 | 收费：8,000元
            // 特点：跑腿多，文书繁琐，利润薄
            // ==========================================
            let case1 = LegalCase(
                name: "张某诉某科技公司违法辞退仲裁",
                createDate: calendar.date(byAdding: .month, value: -2, to: now)!,
                caseType: "仲裁",
                revenueCap: 8000,
                costLimit: 1000 // 成本控制极严
            )
            case1.caseNumber = "宁建劳人仲案(2026) 102号"
            modelContext.insert(case1)
            
            // 收入
            addFlow(to: case1, offset: -55, name: "律师费(全额)", type: .income, value: 8000, note: "亲友介绍，优惠价")
            
            // 支出 (>5项)
            addFlow(to: case1, offset: -55, name: "地铁通勤", type: .cost, value: 4, note: "往返律所")
            addFlow(to: case1, offset: -50, name: "打印费", type: .cost, value: 45, note: "证据材料一式三份")
            addFlow(to: case1, offset: -48, name: "EMS快递", type: .cost, value: 12, note: "寄送立案材料")
            addFlow(to: case1, offset: -30, name: "工商调档", type: .cost, value: 50, note: "去雨花区市监局调内档")
            addFlow(to: case1, offset: -30, name: "打车费", type: .cost, value: 38, note: "赶时间去调档")
            addFlow(to: case1, offset: -10, name: "快餐", type: .cost, value: 25, note: "加班外卖")
            
            // 工时 (>10项)
            addFlow(to: case1, offset: -60, name: "案情咨询", type: .time, value: 1.5, note: "电话沟通，安抚情绪")
            addFlow(to: case1, offset: -58, name: "当面会谈", type: .time, value: 2.0, note: "签署委托手续，收集证据原件")
            addFlow(to: case1, offset: -55, name: "证据梳理", type: .time, value: 3.5, note: "整理微信聊天记录和考勤表")
            addFlow(to: case1, offset: -52, name: "撰写仲裁申请书", type: .time, value: 2.5, note: "计算赔偿金数额")
            addFlow(to: case1, offset: -48, name: "网上立案", type: .time, value: 1.0, note: "江苏政务服务网填报")
            addFlow(to: case1, offset: -40, name: "补充证据", type: .time, value: 1.5, note: "指导当事人录音")
            addFlow(to: case1, offset: -30, name: "调查取证", type: .time, value: 3.0, note: "调取工商信息")
            addFlow(to: case1, offset: -20, name: "阅卷", type: .time, value: 2.0, note: "查阅对方答辩状及证据")
            addFlow(to: case1, offset: -10, name: "庭前辅导", type: .time, value: 2.0, note: "模拟庭审问答")
            addFlow(to: case1, offset: -5, name: "法律检索", type: .time, value: 1.5, note: "检索本地区类似判例")
            addFlow(to: case1, offset: -1, name: "代理词大纲", type: .time, value: 1.0, note: "准备庭审提纲")
            
            // 日程 (过去 & 未来)
            addHearing(to: case1, offset: -30, hour: 14, loc: "雨花台区市监局", type: .other, summary: "调取对方公司工商内档", result: .other)
            addHearing(to: case1, offset: 2, hour: 9, loc: "建邺区劳动仲裁委 第二仲裁庭", type: .hearing, summary: "正式开庭：重点质证考勤记录真实性") // 未来急办

            // ==========================================
            // CASE 2: 交通事故 (典型的“跑量”案)
            // 状态：进行中 | 坐标：苏州吴中 | 收费：1.5万 (风险代理预收少)
            // 特点：周期长，鉴定烦
            // ==========================================
            let case2 = LegalCase(
                name: "刘某机动车交通事故责任纠纷",
                createDate: calendar.date(byAdding: .month, value: -3, to: now)!,
                caseType: "民事",
                revenueCap: 15000,
                costLimit: 2000
            )
            case2.caseNumber = "(2025) 苏0506 民初 211号"
            modelContext.insert(case2)

            addFlow(to: case2, offset: -80, name: "前期启动费", type: .income, value: 3000, note: "剩余款项执行回款后支付")

            // 支出
            addFlow(to: case2, offset: -70, name: "高铁二等座", type: .cost, value: 110, note: "往返苏州")
            addFlow(to: case2, offset: -70, name: "市内交通", type: .cost, value: 40, note: "地铁转公交")
            addFlow(to: case2, offset: -60, name: "鉴定费垫付", type: .cost, value: 2500, note: "代客户垫付，后期追偿")
            addFlow(to: case2, offset: -50, name: "病历复印费", type: .cost, value: 80, note: "医院复印全套病历")
            addFlow(to: case2, offset: -20, name: "邮寄立案", type: .cost, value: 15, note: "寄给吴中法院")
            addFlow(to: case2, offset: -5, name: "文印费", type: .cost, value: 35, note: "彩印伤残照片")

            // 工时
            addFlow(to: case2, offset: -85, name: "接案面谈", type: .time, value: 2.0, note: "查看事故认定书")
            addFlow(to: case2, offset: -80, name: "前往交警队", type: .time, value: 3.0, note: "复印驾驶证行驶证保单")
            addFlow(to: case2, offset: -75, name: "前往医院", type: .time, value: 4.0, note: "调取住院病历、片子")
            addFlow(to: case2, offset: -70, name: "鉴定陪同", type: .time, value: 5.0, note: "陪同客户去司法鉴定所")
            addFlow(to: case2, offset: -50, name: "计算赔偿清单", type: .time, value: 2.0, note: "包含误工费、护理费、营养费")
            addFlow(to: case2, offset: -45, name: "与保险公司沟通", type: .time, value: 1.0, note: "尝试庭前调解")
            addFlow(to: case2, offset: -40, name: "起诉状撰写", type: .time, value: 2.5, note: "列明三被告")
            addFlow(to: case2, offset: -30, name: "网上立案", type: .time, value: 1.0, note: "微法院提交")
            addFlow(to: case2, offset: -15, name: "法院谈话", type: .time, value: 2.0, note: "核对原件，确认送达地址")
            addFlow(to: case2, offset: -5, name: "证据目录制作", type: .time, value: 2.5, note: "分类整理医疗费票据")
            addFlow(to: case2, offset: -1, name: "庭前准备", type: .time, value: 1.0, note: "检查原件是否齐全")

            // 日程
            addHearing(to: case2, offset: -70, hour: 10, loc: "苏州大学司法鉴定中心", type: .other, summary: "伤残等级鉴定", result: .other)
            addHearing(to: case2, offset: 7, hour: 14, loc: "苏州市吴中区人民法院 第四法庭", type: .hearing, summary: "第一次开庭，保险公司大概率申请重新鉴定")

            // ==========================================
            // CASE 3: 轻微刑事辩护 (年轻律师练手案)
            // 状态：进行中 | 坐标：南京玄武 | 收费：1.2万
            // 特点：流程快，会见多
            // ==========================================
            let case3 = LegalCase(
                name: "王某危险驾驶罪一审辩护",
                createDate: calendar.date(byAdding: .day, value: -20, to: now)!,
                caseType: "刑事",
                revenueCap: 12000,
                costLimit: 800
            )
            case3.caseNumber = "宁玄刑初(2026) 45号"
            modelContext.insert(case3)
            
            addFlow(to: case3, offset: -18, name: "律师费", type: .income, value: 12000, note: "一次性付清")
            
            // 支出
            addFlow(to: case3, offset: -15, name: "打车去看守所", type: .cost, value: 60, note: "江宁看守所较远")
            addFlow(to: case3, offset: -15, name: "回程拼车", type: .cost, value: 30, note: "省钱拼车")
            addFlow(to: case3, offset: -10, name: "阅卷光盘费", type: .cost, value: 10, note: "检察院收取")
            addFlow(to: case3, offset: -10, name: "停车费", type: .cost, value: 15, note: "检察院门口")
            addFlow(to: case3, offset: -5, name: "印制辩护词", type: .cost, value: 20, note: "一式三份")
            addFlow(to: case3, offset: -2, name: "给家属寄文件", type: .cost, value: 12, note: "寄送取保通知书")

            // 工时
            addFlow(to: case3, offset: -19, name: "家属接待", type: .time, value: 2.0, note: "了解抓捕经过")
            addFlow(to: case3, offset: -15, name: "首次会见", type: .time, value: 4.0, note: "包含排队时间，核实口供")
            addFlow(to: case3, offset: -12, name: "联系承办检察官", type: .time, value: 0.5, note: "电话询问进度")
            addFlow(to: case3, offset: -10, name: "阅卷", type: .time, value: 3.0, note: "查阅执法记录仪视频")
            addFlow(to: case3, offset: -8, name: "提交法律意见书", type: .time, value: 2.0, note: "建议量刑建议书调整")
            addFlow(to: case3, offset: -7, name: "再次会见", type: .time, value: 3.5, note: "签署认罪认罚具结书")
            addFlow(to: case3, offset: -6, name: "家属沟通", type: .time, value: 1.0, note: "反馈案件进展")
            addFlow(to: case3, offset: -5, name: "起草辩护词", type: .time, value: 2.5, note: "主张坦白、初犯")
            addFlow(to: case3, offset: -3, name: "案例检索", type: .time, value: 1.5, note: "检索缓刑案例")
            addFlow(to: case3, offset: -2, name: "庭前准备", type: .time, value: 1.0, note: "整理着装、证件")
            addFlow(to: case3, offset: -1, name: "送达起诉书副本", type: .time, value: 2.0, note: "去法院领取")

            // 日程
            addHearing(to: case3, offset: -15, hour: 14, loc: "南京市第三看守所", type: .meeting, summary: "首次会见，核实是否饮酒", result: .other)
            addHearing(to: case3, offset: -7, hour: 10, loc: "玄武区检察院", type: .meeting, summary: "见证签署认罪认罚具结书", result: .other)
            addHearing(to: case3, offset: 3, hour: 9, loc: "玄武区法院 第三法庭", type: .hearing, summary: "速裁程序开庭，争取缓刑")

            // ==========================================
            // CASE 4: 离婚纠纷 (已归档 - 历史业绩)
            // 状态：已归档 | 坐标：无锡 | 收费：2.5万
            // 特点：情感消耗大，最终调解结案
            // ==========================================
            let case4 = LegalCase(
                name: "陈某诉李某离婚纠纷",
                createDate: calendar.date(byAdding: .month, value: -6, to: now)!,
                caseType: "民事",
                revenueCap: 25000,
                costLimit: 3000,
                isArchived: true // 设定为归档
            )
            case4.caseNumber = "(2025) 苏0213 民初 88号"
            modelContext.insert(case4)

            addFlow(to: case4, offset: -180, name: "首期律师费", type: .income, value: 15000, note: "合同签定")
            addFlow(to: case4, offset: -30, name: "尾款律师费", type: .income, value: 10000, note: "调解结案后支付")

            // 支出
            addFlow(to: case4, offset: -170, name: "高铁费", type: .cost, value: 90, note: "去无锡调查")
            addFlow(to: case4, offset: -170, name: "不动产查档", type: .cost, value: 50, note: "查询房产登记信息")
            addFlow(to: case4, offset: -150, name: "咖啡厅消费", type: .cost, value: 120, note: "与当事人长时间面谈")
            addFlow(to: case4, offset: -120, name: "打印费", type: .cost, value: 80, note: "大量聊天记录打印")
            addFlow(to: case4, offset: -90, name: "快递费", type: .cost, value: 15, note: "寄法院")
            addFlow(to: case4, offset: -60, name: "停车费", type: .cost, value: 20, note: "法院停车")

            // 工时
            addFlow(to: case4, offset: -179, name: "情感疏导", type: .time, value: 3.0, note: "客户情绪激动")
            addFlow(to: case4, offset: -175, name: "起草离婚协议", type: .time, value: 2.5, note: "第一版草案")
            addFlow(to: case4, offset: -170, name: "财产线索调查", type: .time, value: 4.0, note: "跑银行、不动产中心")
            addFlow(to: case4, offset: -160, name: "起诉状撰写", type: .time, value: 2.0, note: "协议不成转诉讼")
            addFlow(to: case4, offset: -150, name: "网上立案", type: .time, value: 1.0, note: "审核通过")
            addFlow(to: case4, offset: -120, name: "庭前证据交换", type: .time, value: 2.0, note: "核对债务真实性")
            addFlow(to: case4, offset: -90, name: "第一次开庭", type: .time, value: 3.0, note: "争议焦点在抚养权")
            addFlow(to: case4, offset: -80, name: "庭后调解", type: .time, value: 4.0, note: "法官组织背对背调解")
            addFlow(to: case4, offset: -70, name: "修改调解协议", type: .time, value: 1.5, note: "细化探视权条款")
            addFlow(to: case4, offset: -60, name: "签署调解书", type: .time, value: 2.0, note: "法院领取")
            addFlow(to: case4, offset: -30, name: "协助执行", type: .time, value: 3.0, note: "配合办理房产过户")

            // 历史日程 (归档案件只有过去的日程)
            addHearing(to: case4, offset: -120, hour: 9, loc: "梁溪区法院 第五谈话室", type: .other, summary: "庭前证据交换", result: .other)
            addHearing(to: case4, offset: -90, hour: 14, loc: "梁溪区法院 家事法庭", type: .hearing, summary: "第一次开庭，双方情绪激动", result: .other)
            addHearing(to: case4, offset: -60, hour: 10, loc: "梁溪区法院 调解室", type: .hearing, summary: "签署调解协议", result: .settlement)

            // ==========================================
            // CASE 5: 常年法律顾问 (已归档 - 去年项目)
            // 状态：已归档 | 坐标：南京 | 收费：2万/年
            // 特点：细水长流，琐碎咨询
            // ==========================================
            let case5 = LegalCase(
                name: "某文化传媒公司2025年度常法",
                createDate: calendar.date(byAdding: .year, value: -1, to: now)!,
                caseType: "顾问",
                revenueCap: 20000,
                costLimit: 500,
                isArchived: true
            )
            modelContext.insert(case5)
            
            addFlow(to: case5, offset: -360, name: "顾问费(上半年)", type: .income, value: 10000)
            addFlow(to: case5, offset: -180, name: "顾问费(下半年)", type: .income, value: 10000)

            // 支出
            addFlow(to: case5, offset: -350, name: "铜牌制作", type: .cost, value: 200, note: "顾问单位铜牌")
            addFlow(to: case5, offset: -300, name: "快递合同", type: .cost, value: 12, note: "审核后寄回")
            addFlow(to: case5, offset: -200, name: "打车去公司", type: .cost, value: 45, note: "紧急会议")
            addFlow(to: case5, offset: -100, name: "打印培训资料", type: .cost, value: 80, note: "员工普法材料")
            addFlow(to: case5, offset: -50, name: "节日伴手礼", type: .cost, value: 150, note: "维护客户关系")
            addFlow(to: case5, offset: -10, name: "档案装订", type: .cost, value: 30, note: "年度工作报告")

            // 工时 (日常琐碎)
            addFlow(to: case5, offset: -350, name: "劳动合同审核", type: .time, value: 2.0, note: "修改竞业限制条款")
            addFlow(to: case5, offset: -340, name: "日常咨询", type: .time, value: 0.5, note: "微信回复考勤问题")
            addFlow(to: case5, offset: -320, name: "租赁合同审查", type: .time, value: 1.5, note: "新办公室租赁")
            addFlow(to: case5, offset: -300, name: "发律师函", type: .time, value: 1.0, note: "催收广告费")
            addFlow(to: case5, offset: -280, name: "版权咨询", type: .time, value: 1.0, note: "图片侵权应对")
            addFlow(to: case5, offset: -250, name: "合作协议起草", type: .time, value: 2.5, note: "与MCN机构合作")
            addFlow(to: case5, offset: -200, name: "上门值班", type: .time, value: 4.0, note: "协助HR处理辞退")
            addFlow(to: case5, offset: -150, name: "投资协议审查", type: .time, value: 3.0, note: "天使轮融资意向")
            addFlow(to: case5, offset: -100, name: "法律培训", type: .time, value: 2.0, note: "广告法合规讲座")
            addFlow(to: case5, offset: -50, name: "年度总结", type: .time, value: 1.5, note: "整理年度服务记录")
            addFlow(to: case5, offset: -20, name: "续约谈判", type: .time, value: 1.0, note: "沟通明年报价")

            // 历史日程
            addHearing(to: case5, offset: -100, hour: 14, loc: "客户公司会议室", type: .other, summary: "全员《广告法》合规培训", result: .other)

            try? modelContext.save()
        }}

// MARK: - ✨ [补全] 项目卡片组件 (此前丢失的部分)
struct ProjectCardView: View {
    let legalCase: LegalCase
    let carbonBlack = Color(red: 0.11, green: 0.11, blue: 0.12)
    
    var upcomingEvents: [Hearing] {
        let now = Date()
        let oneWeekLater = Calendar.current.date(byAdding: .day, value: 7, to: now)!
        return legalCase.hearings.filter { $0.date >= now && $0.date <= oneWeekLater }.sorted { $0.date < $1.date }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(legalCase.name).font(.headline).fontWeight(.bold).lineLimit(1).foregroundStyle(.primary)
                    if !legalCase.caseNumber.isEmpty {
                        Text(legalCase.caseNumber).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    HStack(spacing: 8) {
                        TagView(text: legalCase.caseType, color: tagColor(for: legalCase.caseType))
                        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: legalCase.createDate), to: Calendar.current.startOfDay(for: Date())).day ?? 0
                        Text("已历时 \(days) 天").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("¥\(Int(legalCase.revenueCap).formatted())").font(.subheadline).bold().monospaced()
                    Text(legalCase.totalIncome > 0 ? "已收¥\(Int(legalCase.totalIncome))" : "等待回款").font(.system(size: 9)).bold().foregroundStyle(legalCase.totalIncome > 0 ? .red : .gray)
                }
            }
            
            if !upcomingEvents.isEmpty {
                VStack(spacing: 6) {
                    ForEach(upcomingEvents.prefix(2)) { event in
                        HStack {
                            Circle().fill(.red).frame(width: 4, height: 4)
                            Text(event.date.formatted(.dateTime.month().day().hour().minute())).font(.system(size: 10, weight: .bold, design: .monospaced))
                            Text(event.location).font(.system(size: 10)).lineLimit(1)
                            Spacer()
                            Text("开庭").font(.system(size: 9, weight: .black)).padding(.horizontal, 4).background(.red.opacity(0.1)).foregroundStyle(.red).cornerRadius(2)
                        }
                        .padding(8).background(Color.red.opacity(0.03)).cornerRadius(6)
                    }
                }
                .padding(.vertical, 4)
            }
            
            if !legalCase.items.isEmpty {
                Divider().opacity(0.5)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(legalCase.items.sorted { $0.date > $1.date }.prefix(2).enumerated()), id: \.element.id) { idx, item in
                        HStack {
                            Image(systemName: item.type == .time ? "clock" : (item.type == .income ? "yensign.circle" : "creditcard")).font(.system(size: 9))
                            Text(item.name).font(.system(size: 10)).lineLimit(1)
                            Spacer()
                            Text(getValueStr(item)).font(.system(size: 10, design: .monospaced)).bold()
                        }
                        .foregroundStyle(.secondary).opacity(idx == 0 ? 1 : 0.5)
                    }
                }
            }
        }
        .padding(16).background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
    
    func getValueStr(_ item: FlowItem) -> String {
        switch item.type {
        case .time: return "\(item.value)h"
        case .cost: return "-¥\(Int(item.value))"
        case .income: return "+¥\(Int(item.value))"
        }
    }
    
    func tagColor(for type: String) -> Color {
        if type.contains("民事") { return .blue }
        if type.contains("刑事") { return .orange }
        if type.contains("顾问") { return .purple }
        return .gray
    }
}

// MARK: - ✨ [补全] 标签组件
struct TagView: View {
    let text: String; let color: Color
    var body: some View {
        Text(text).font(.system(size: 9, weight: .bold)).padding(.horizontal, 6).padding(.vertical, 2).background(color.opacity(0.1)).foregroundStyle(color).cornerRadius(4)
    }
}
