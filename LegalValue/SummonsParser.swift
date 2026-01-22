import Foundation
import PDFKit
import Vision
import UIKit

// 顶级结构体
struct ParsedSummonsData {
    var caseNumber: String?
    var courtTime: Date?
    var location: String?
}

class SummonsParser {
    static let shared = SummonsParser()
    
    // 路径 A: 原生 PDF 处理 (直接读取文字)
    func parsePDF(data: Data) -> ParsedSummonsData {
        guard let document = PDFDocument(data: data), let fullText = document.string else {
            return ParsedSummonsData()
        }
        
        let cleanText = cleanTextForParsing(fullText)
        return extractAll(from: cleanText)
    }
    
    // 路径 B: 图片 OCR 处理 (Vision 识别)
    func parseImage(data: Data) async -> ParsedSummonsData {
        guard let image = UIImage(data: data), let cgImage = image.cgImage else {
            return ParsedSummonsData()
        }
        
        let fullText = await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                let observations = request.results as? [VNRecognizedTextObservation]
                let recognizedStrings = observations?.compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: recognizedStrings?.joined(separator: "\n") ?? "")
            }
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            request.recognitionLevel = .accurate
            try? VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        }
        
        let cleanText = cleanTextForParsing(fullText)
        return extractAll(from: cleanText)
    }

    private func cleanTextForParsing(_ text: String) -> String {
        return text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: "\n")
    }
    
    private func extractAll(from text: String) -> ParsedSummonsData {
        // 预处理：去除行内空格，有利于正则跨字符匹配
        let compactText = text.replacingOccurrences(of: " ", with: "")
        
        return ParsedSummonsData(
            caseNumber: extractCaseNumber(from: compactText),
            courtTime: extractDate(from: compactText),
            location: extractLocation(from: compactText)
        )
    }

    private func extractCaseNumber(from text: String) -> String? {
        // 模式：覆盖 () （） [] 【】 及各类案号标识
        let pattern = "[(（\\[【<]\\d{4}[)）\\]】>][\\u4e00-\\u9fa50-9]+号"
        return text.lvMatches(for: pattern).first
    }

    private func extractDate(from text: String) -> Date? {
        // 模式 1: 传统汉字格式 (2026年1月30日上午10时30分)
        // 模式 2: 数字连接符格式 (2026-01-30 10:30)
        let datePatterns = [
            "\\d{4}年\\d{1,2}月\\d{1,2}日\\s*([上下午中]+)?\\s*\\d{1,2}[:：时]\\d{1,2}分?",
            "\\d{4}[\\-\\.年]\\d{1,2}[\\-\\.月]\\d{1,2}日?\\s*([上下午中]+)?\\s*\\d{1,2}[:：时]\\d{1,2}"
        ]
        
        for pattern in datePatterns {
            guard let dateString = text.lvMatches(for: pattern).first else { continue }
            
            let isAfternoon = dateString.contains("下午") || dateString.contains("PM")
            
            // 提取所有数字 [年, 月, 日, 时, 分]
            let numbers = dateString.compactMap { $0.isNumber ? String($0) : "|" }
                .joined()
                .components(separatedBy: "|")
                .filter { !$0.isEmpty }
            
            if numbers.count >= 5 {
                var components = DateComponents()
                components.year = Int(numbers[0])
                components.month = Int(numbers[1])
                components.day = Int(numbers[2])
                let hour = Int(numbers[3]) ?? 0
                components.hour = hour + (isAfternoon && hour < 12 ? 12 : 0)
                components.minute = Int(numbers[4])
                components.calendar = Calendar.current
                components.timeZone = TimeZone(identifier: "Asia/Shanghai")
                
                if let date = components.date { return date }
            }
        }
        return nil
    }

    private func extractLocation(from text: String) -> String? {
        // 覆盖“应到场所”、“应到处所”、“开庭地点”等
        let patterns = [
            "应到[场处]所[：:]?\\s*([^\\n注意事项二〇]+)",
            "(?:开庭地点|地点)[：:]?\\s*([^\\n注意事项二〇]+)"
        ]
        
        for pattern in patterns {
            if let match = text.lvFirstMatch(for: pattern) {
                // 清洗识别结果，去除多余换行
                return match.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
                    .replacingOccurrences(of: "\n", with: "")
            }
        }
        return nil
    }
}

// MARK: - 辅助扩展 (修复编译错误并改名避免冲突)
extension String {
    func lvMatches(for regex: String) -> [String] {
        do {
            let regex = try NSRegularExpression(pattern: regex)
            let nsString = self as NSString
            let results = regex.matches(in: self, range: NSRange(location: 0, length: nsString.length))
            return results.map { nsString.substring(with: $0.range) }
        } catch { return [] }
    }
    
    func lvFirstMatch(for regex: String) -> String? {
        do {
            let regex = try NSRegularExpression(pattern: regex)
            let nsString = self as NSString
            let result = regex.firstMatch(in: self, range: NSRange(location: 0, length: nsString.length))
            if let r = result {
                // 如果有捕获组则返回第一个捕获组内容，否则返回全文
                if r.numberOfRanges > 1 {
                    return nsString.substring(with: r.range(at: 1))
                }
                return nsString.substring(with: r.range)
            }
        } catch { }
        return nil
    }
}
