import Foundation
import PDFKit

// 顶级结构体定义，确保 AttachmentListView 可见
struct ParsedSummonsData {
    var caseNumber: String?
    var courtTime: Date?
    var location: String?
}

class SummonsParser {
    static let shared = SummonsParser()
    
    func parse(pdfData: Data) -> ParsedSummonsData {
        guard let document = PDFDocument(data: pdfData), let fullText = document.string else { return ParsedSummonsData() }
        let cleanText = fullText.replacingOccurrences(of: " ", with: "")
        
        return ParsedSummonsData(
            caseNumber: extractCaseNumber(from: cleanText),
            courtTime: extractDate(from: cleanText),
            location: extractLocation(from: cleanText)
        )
    }

    private func extractCaseNumber(from text: String) -> String? {
        let pattern = "[(（]\\d{4}[)）][\\u4e00-\\u9fa5a-zA-Z0-9]+号"
        return text.matches(for: pattern).first
    }

    private func extractDate(from text: String) -> Date? {
        let pattern = "\\d{4}年\\d{1,2}月\\d{1,2}日([上下午]+)?\\d{1,2}时\\d{1,2}分"
        guard let dateString = text.matches(for: pattern).first else { return nil }
        
        let isAfternoon = dateString.contains("下午")
        let cleanDate = dateString.replacingOccurrences(of: "上午", with: "").replacingOccurrences(of: "下午", with: "")
        
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy年M月d日H时m分"
        
        if var date = formatter.date(from: cleanDate) {
            if isAfternoon { date = Calendar.current.date(byAdding: .hour, value: 12, to: date) ?? date }
            return date
        }
        return nil
    }

    private func extractLocation(from text: String) -> String? {
        let pattern = "应到处所[\\s:：\\n]*([^\\n备注意事项二〇]+)"
        if let match = text.firstMatch(for: pattern) {
            return match.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }
}

// MARK: - 正则助手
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
