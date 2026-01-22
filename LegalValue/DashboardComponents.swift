import SwiftUI
import Charts

// MARK: - 1. 极简指标栏 (只保留这个)
struct MiniStatView: View {
    let cases: [LegalCase]
    let title: String
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text(title).font(.headline).foregroundStyle(.secondary)
                Spacer()
                Text("\(cases.count) 个项目").font(.caption).padding(.horizontal, 8).padding(.vertical, 4).background(Color.gray.opacity(0.1)).cornerRadius(8)
            }
            HStack(spacing: 12) {
                MiniStatCard(title: "预估总额", value: "¥\(Int(totalRevenueCap).formatted())", color: .blue, icon: "doc.text.fill")
                MiniStatCard(title: "实际回款", value: "¥\(Int(totalIncome).formatted())", color: .green, icon: "yensign.circle.fill")
                MiniStatCard(title: "硬性支出", value: "¥\(Int(totalCost).formatted())", color: .red, icon: "creditcard.fill")
            }
        }
        .padding(16).background(Color.white).cornerRadius(16).shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }
    var totalRevenueCap: Double { cases.reduce(0) { $0 + $1.revenueCap } }
    var totalIncome: Double { cases.reduce(0) { $0 + $1.totalIncome } }
    var totalCost: Double { cases.reduce(0) { $0 + $1.totalCost } }
}

struct MiniStatCard: View {
    let title: String; let value: String; let color: Color; let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption2).foregroundStyle(color.opacity(0.6))
                Text(title).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Text(value).font(.system(.callout, design: .monospaced)).fontWeight(.bold).foregroundStyle(color).minimumScaleFactor(0.7).lineLimit(1)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(color.opacity(0.05)).cornerRadius(10)
    }
}
