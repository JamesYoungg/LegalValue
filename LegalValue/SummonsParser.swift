import Foundation
import PDFKit

// 顶级结构体
struct ParsedSummonsData {
    var caseNumber: String?
    var courtTime: Date?
    var location: String?
}

class SummonsParser {
    static let shared = SummonsParser()
    
    func parse(pdfData: Data) -> ParsedSummonsData {
        guard let document = PDFDocument(data: pdfData), let fullText = document.string else { return ParsedSummonsData() }
        
        // 预处理：保留换行符用于结构分析，但去除行内干扰空格
        let lines = fullText.components(separatedBy: .newlines)
        let cleanText = lines.map { $0.replacingOccurrences(of: " ", with: "") }.joined(separator: "\n")
        
        return ParsedSummonsData(
            caseNumber: extractCaseNumber(from: cleanText),
            courtTime: extractDate(from: cleanText),
            location: extractLocation(from: cleanText)
        )
    }

    private func extractCaseNumber(from text: String) -> String? {
        // 匹配：(2025)苏0114民初17572号
        let pattern = "[(（]\\d{4}[)）][\\u4e00-\\u9fa50-9]+号"
        return text.matches(for: pattern).first
    }

    private func extractDate(from text: String) -> Date? {
        // 匹配样式：2026年04月17日14:30
        let pattern = "\\d{4}年\\d{1,2}月\\d{1,2}日\\s*([上下午]+)?\\s*\\d{1,2}[:时]\\d{1,2}分?"
        guard let dateString = text.matches(for: pattern).first else { return nil }
        
        let isAfternoon = dateString.contains("下午")
        // 标准化：将冒号转为“时”，统一格式
        var normalized = dateString.replacingOccurrences(of: "上午", with: "")
            .replacingOccurrences(of: "下午", with: "")
            .replacingOccurrences(of: ":", with: "时")
        
        if !normalized.contains("分") { normalized += "分" }
        
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy年M月d日H时m分"
        
        if var date = formatter.date(from: normalized) {
            let hour = Calendar.current.component(.hour, from: date)
            if isAfternoon && hour < 12 {
                date = Calendar.current.date(byAdding: .hour, value: 12, to: date) ?? date
            }
            return date
        }
        return nil
    }

    private func extractLocation(from text: String) -> String? {
        // 匹配“应到场所”之后的内容
        let pattern = "应到[场处]所[\\s:：\\n]*([^\\n注意事项二〇]+)"
        if let match = text.firstMatch(for: pattern) {
            return match.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
        }
        return nil
    }
}

extension String {
    func matches(for regex: String) -> [String] {
        do {
            let regex = try NSRegularExpression(pattern: regex)
            let results = regex.matches(in: self, range: NSRange(self.startIndex..., in: self))
            return results.map { String(self[Range($0.range, in: self)!]) }
        } catch { return [] }
    }
    func firstMatch(for regex: String) -> String? {
        do {
            let regex = try NSRegularExpression(pattern: regex)
            let nsString = self as NSString
            let result = regex.firstMatch(in: self, range: NSRange(location: 0, length: nsString.length))
            if let r = result {
                if r.numberOfRanges > 1 { return nsString.substring(with: r.range(at: 1)) }
                return nsString.substring(with: r.range)
            }
        } catch { }
        return nil
    }
}
