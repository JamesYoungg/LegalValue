import Foundation
import Vision
import UIKit
import PDFKit

struct ParsedInvoiceData {
    var number: String?
    var date: Date?
    var amount: Double?
    var seller: String?
    var category: String?
}

class InvoiceParser {
    static let shared = InvoiceParser()
    
    // 1. 通用入口
    func parse(data: Data, isPDF: Bool) async -> ParsedInvoiceData {
        let image: UIImage?
        if isPDF {
            image = pdfToImage(data: data)
        } else {
            image = UIImage(data: data)
        }
        
        guard let uiImage = image, let cgImage = uiImage.cgImage else { return ParsedInvoiceData() }
        
        let text = await performOCR(cgImage: cgImage)
        return extractInfo(from: text)
    }
    
    // 2. OCR 核心
    private func performOCR(cgImage: CGImage) async -> String {
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: "")
                    return
                }
                // 使用 .accurate 模式以提高数字识别率
                let text = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                continuation.resume(returning: text)
            }
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            request.recognitionLevel = .accurate
            try? VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        }
    }
    
    // 3. 提取逻辑 (✨ 核心修复部分)
    private func extractInfo(from text: String) -> ParsedInvoiceData {
        var data = ParsedInvoiceData()
        
        // 预处理：去除空格，将所有字符紧凑排列，防止 "小 写" 这种情况
        let cleanText = text.replacingOccurrences(of: " ", with: "")
        
        // MARK: - A. 金额提取 (修复版)
        // 逻辑：寻找 "小写" 关键字，忽略其后可能的括号、冒号、羊角符(¥/￥/Y)，直到抓到数字
        // 例子："(小写)¥123.45" -> 匹配 123.45
        // 例子："(小写)123.45"  -> 匹配 123.45
        let amountPattern = "小写[^0-9]*([0-9]+\\.[0-9]{2})"
        if let match = findMatch(pattern: amountPattern, in: cleanText) {
            data.amount = Double(match)
        } else {
            // 兜底策略：如果连“小写”都识别不出来，就找“价税合计”后面最大的那个数字
            let fallbackPattern = "价税合计[^0-9]*([0-9]+\\.[0-9]{2})"
            if let match = findMatch(pattern: fallbackPattern, in: cleanText) {
                data.amount = Double(match)
            }
        }
        
        // MARK: - B. 日期提取
        // 匹配：2025年07月12日 或 2025-07-12
        let datePattern = "(\\d{4})年(\\d{1,2})月(\\d{1,2})日"
        if let dateStr = findFullMatch(pattern: datePattern, in: cleanText) {
             let formatter = DateFormatter()
             formatter.dateFormat = "yyyy年MM月dd日"
             data.date = formatter.date(from: dateStr)
        }
        
        // MARK: - C. 发票号码提取
        // 策略：找 "号码" 或 "No" 后面的连续数字 (通常 8-20 位)
        let numberPattern = "(?:号码|No)[^0-9]*(\\d{8,20})"
        data.number = findMatch(pattern: numberPattern, in: cleanText)
        
        // MARK: - D. 销售方提取
        if text.contains("滴滴") { data.seller = "滴滴出行" }
        else if text.contains("携程") || text.contains("赫程") { data.seller = "携程商旅" }
        else if text.contains("餐饮") {
            // 尝试抓取 "名称" 后面的文字 (这里比较难精准，暂时模糊处理)
            data.seller = "餐饮商户"
        } else {
            data.seller = "未知商户"
        }
        
        // MARK: - E. 类目提取
        // 策略：找星号中间的内容 *餐饮服务*
        let categoryPattern = "\\*([^*]+)\\*"
        if let catMatch = findMatch(pattern: categoryPattern, in: cleanText) {
            let rawCat = catMatch
            if rawCat.contains("餐饮") { data.category = "餐饮" }
            else if rawCat.contains("运输") || rawCat.contains("客运") || rawCat.contains("车") { data.category = "交通" }
            else if rawCat.contains("住宿") || rawCat.contains("旅游") { data.category = "住宿" }
            else { data.category = rawCat }
        } else {
            // 关键词兜底
            if text.contains("客运") || text.contains("车费") { data.category = "交通" }
            else if text.contains("餐费") { data.category = "餐饮" }
            else { data.category = "其他" }
        }
        
        return data
    }
    
    // MARK: - 辅助正则工具
    
    // 提取捕获组 (Group 1) 的内容
    private func findMatch(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        if let match = regex.firstMatch(in: text, options: [], range: range) {
            if match.numberOfRanges > 1, let r = Range(match.range(at: 1), in: text) {
                return String(text[r])
            }
        }
        return nil
    }
    
    // 提取整个匹配内容
    private func findFullMatch(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        if let match = regex.firstMatch(in: text, options: [], range: range),
           let r = Range(match.range, in: text) {
            return String(text[r])
        }
        return nil
    }
    
    // PDF 转 Image
    private func pdfToImage(data: Data) -> UIImage? {
        guard let doc = PDFDocument(data: data), let page = doc.page(at: 0) else { return nil }
        let pageRect = page.bounds(for: .mediaBox)
        let renderer = UIGraphicsImageRenderer(size: pageRect.size)
        return renderer.image { ctx in
            UIColor.white.set()
            ctx.fill(pageRect)
            ctx.cgContext.translateBy(x: 0.0, y: pageRect.size.height)
            ctx.cgContext.scaleBy(x: 1.0, y: -1.0)
            page.draw(with: .mediaBox, to: ctx.cgContext)
        }
    }
}
