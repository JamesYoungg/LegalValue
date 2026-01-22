import Foundation
import PDFKit
import Vision
import UIKit

struct ParsedSummonsData {
    var caseNumber: String?
    var courtTime: Date?
    var location: String?
}

class SummonsParser {
    static let shared = SummonsParser()
    
    // 性能优化：在导入阶段即完成缩略图制作，减少主界面内存压力
    func makeThumbnail(from data: Data, size: CGSize = CGSize(width: 150, height: 150)) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.jpegData(withCompressionQuality: 0.6) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
    
    func parsePDF(data: Data) -> ParsedSummonsData {
        guard let document = PDFDocument(data: data), let fullText = document.string else {
            return ParsedSummonsData()
        }
        let cleanText = cleanTextForParsing(fullText)
        return extractAll(from: cleanText)
    }
    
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
        let compactText = text.replacingOccurrences(of: " ", with: "")
        return ParsedSummonsData(
            caseNumber: extractCaseNumber(from: compactText),
            courtTime: extractDate(from: compactText),
            location: extractLocation(from: compactText)
        )
    }

    private func extractCaseNumber(from text: String) -> String? {
        let pattern = "[(（\\[【<]\\d{4}[)）\\]】>][\\u4e00-\\u9fa50-9]+号"
        return text.lvMatches(for: pattern).first
    }

    private func extractDate(from text: String) -> Date? {
        let datePatterns = [
            "\\d{4}年\\d{1,2}月\\d{1,2}日\\s*([上下午中]+)?\\s*\\d{1,2}[:：时]\\d{1,2}分?",
            "\\d{4}[\\-\\.年]\\d{1,2}[\\-\\.月]\\d{1,2}日?\\s*([上下午中]+)?\\s*\\d{1,2}[:：时]\\d{1,2}"
        ]
        
        for pattern in datePatterns {
            guard let dateString = text.lvMatches(for: pattern).first else { continue }
            let isAfternoon = dateString.contains("下午") || dateString.contains("PM")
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
        let patterns = [
            "应到[场处]所[：:]?\\s*([^\\n注意事项二〇]+)",
            "(?:开庭地点|地点)[：:]?\\s*([^\\n注意事项二〇]+)"
        ]
        for pattern in patterns {
            if let match = text.lvFirstMatch(for: pattern) {
                return match.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
                    .replacingOccurrences(of: "\n", with: "")
            }
        }
        return nil
    }
}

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
                if r.numberOfRanges > 1 { return nsString.substring(with: r.range(at: 1)) }
                return nsString.substring(with: r.range)
            }
        } catch { }
        return nil
    }
}
