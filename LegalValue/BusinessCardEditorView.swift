import SwiftUI
import SwiftData

struct BusinessCardEditorView: View {
    @Query var profiles: [UserProfile]
    @State private var selectedCard: BusinessCard = BusinessCard(type: .classicHorizontal)
    @State private var isShowingBack = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                CardFrontView(card: selectedCard, profile: profiles.first ?? UserProfile(name: "张律师"))
                    .rotation3DEffect(Angle.degrees(isShowingBack ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                    .onTapGesture { withAnimation { isShowingBack.toggle() } }
                
                Text("点击卡片翻转预览正反面").font(.caption).foregroundColor(.secondary)
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(CardTemplateType.allCases, id: \.self) { type in
                            Button(action: { selectedCard.templateType = type }) {
                                Text(type.rawValue)
                                    .padding(.horizontal, 16).padding(.vertical, 8)
                                    .background(selectedCard.templateType == type ? Color.blue : Color.gray.opacity(0.2))
                                    .foregroundColor(selectedCard.templateType == type ? .white : .primary)
                                    .cornerRadius(20)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                
                List {
                    Section("导出与分享") {
                        Button("保存为高清静态图片") { }
                        if selectedCard.templateType == .gildedDynamic {
                            Button("保存为 Live Photo (动态)") { }
                        }
                        Button("生成正反面组合图 (用于打印)") { }
                    }
                }
            }
            .navigationTitle("名片助手")
            .background(Color(uiColor: .systemGroupedBackground))
        }
    }
}
