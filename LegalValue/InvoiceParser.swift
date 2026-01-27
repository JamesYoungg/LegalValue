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
    
    // 1. 通用入口 (保持异步)
    func parse(data: Data, isPDF: Bool) async -> ParsedInvoiceData {
        let text = await Task.detached(priority: .userInitiated) { () -> String in
            let image: UIImage?
            if isPDF {
                image = self.pdfToImage(data: data)
            } else {
                image = UIImage(data: data)
            }
            guard let uiImage = image, let cgImage = uiImage.cgImage else { return "" }
            return await self.performOCR(cgImage: cgImage)
        }.value
        
        return extractInfo(from: text)
    }
    
    // 2. OCR 核心
    nonisolated private func performOCR(cgImage: CGImage) async -> String {
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: "")
                    return
                }
                // 使用 .accurate 模式
                let text = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                continuation.resume(returning: text)
            }
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            request.recognitionLevel = .accurate
            try? VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        }
    }
    
    // 3. 提取逻辑 (针对 滴滴/金额 专项修复版)
    private func extractInfo(from text: String) -> ParsedInvoiceData {
        var data = ParsedInvoiceData()
        // 预处理：移除空格，方便正则匹配 (注意：换行符 \n 依然保留)
        let cleanText = text.replacingOccurrences(of: " ", with: "")
        
        // MARK: - A. 销售方名称 (逻辑：排除"项目名称"，取第二个有效名称)
        data.seller = extractFixedSeller(from: cleanText)
        
        // MARK: - B. 类目 (逻辑：只认 *XXX*)
        if let categoryMatch = findMatch(pattern: "\\*([^*]+)\\*", in: cleanText) {
            data.category = categoryMatch
        } else {
            // 兜底策略
            if text.contains("客运") || text.contains("车") { data.category = "交通运输" }
            else if text.contains("餐") { data.category = "餐饮服务" }
            else { data.category = "其他服务" }
        }
        
        // MARK: - C. 开票日期 (标准字段)
        let datePattern = "开票日期[:：]?(\\d{4}年\\d{1,2}月\\d{1,2}日)"
        if let dateStr = findMatch(pattern: datePattern, in: cleanText) {
             let formatter = DateFormatter()
             formatter.dateFormat = "yyyy年MM月dd日"
             data.date = formatter.date(from: dateStr)
        }
        
        // MARK: - D. 金额 (修复重点：暴力穿透查找)
        // 策略 1: 找 "(小写)" 后面紧跟的数字
        // 兼容：(小写)¥164.97 或 (小写)164.97
        let smallAmountPattern = "\\(小写\\)[:：¥￥]?\\s*(\\d+\\.\\d{2})"
        if let match = findMatch(pattern: smallAmountPattern, in: cleanText) {
            data.amount = Double(match)
        } else {
            // 策略 2: 找 "价税合计" 后面即使隔着千山万水也要找到最后的数字
            // (?s) 让点号匹配换行符
            let totalPattern = "(?s)价税合计.*?[:：¥￥]?\\s*(\\d+\\.\\d{2})"
            // 这里的正则可能会匹配到前面的大写数字干扰，所以我们找最后一个匹配到的数字
            if let match = findLastMatch(pattern: totalPattern, in: cleanText) {
                data.amount = Double(match)
            }
        }
        
        // MARK: - E. 发票号码
        let numberPattern = "(?:号码|No)[:：]?(\\d{8,20})"
        data.number = findMatch(pattern: numberPattern, in: cleanText)
        
        return data
    }
    
    // ✨ 核心：精确提取销售方
    private func extractFixedSeller(from cleanText: String) -> String {
        // 1. 提取所有 "名称: XXX"
        // 关键修复：(?<!项目|银行|开户) -> 反向预查，坚决不匹配 "项目名称"、"银行名称"
        let pattern = "(?<!项目|银行|开户)(?:名称|名\\s*称)[:：]?\\W*([\\u4e00-\\u9fa5()（）A-Za-z0-9]+)"
        
        let allMatches = findAllMatches(pattern: pattern, in: cleanText)
        
        // 2. 双重过滤 (防止正则漏网)
        let validNames = allMatches.filter { name in
            !name.contains("银行") &&
            !name.contains("分行") &&
            !name.contains("支行") &&
            !name.contains("纳税人") &&
            !name.contains("项目") &&  // 再次确保"项目名称"的内容不会进来
            !name.contains("运输服务") && // 防止把类目当成名字
            !name.contains("餐饮服务")
        }
        
        // 3. 顺序定胜负
        // 标准电子发票结构：
        // 第1个有效名称 = 购买方
        // 第2个有效名称 = 销售方
        if validNames.count >= 2 {
            return validNames[1]
        }
        
        // 4. 兜底逻辑
        // 如果只识别到一个名称，且这个名称明显是销售方特征（比如XX店、XX公司且不像律所），就返回它
        if let first = validNames.first {
            if first.contains("店") || first.contains("饮") || first.contains("旅") {
                return first
            }
            // 否则返回第一个（哪怕可能是购买方，也比空着强，用户可改）
            return first
        }
        
        // 5. 最后的文本检测兜底
        if cleanText.contains("滴滴") { return "滴滴出行科技有限公司" }
        if cleanText.contains("携程") || cleanText.contains("赫程") { return "上海赫程国际旅行社有限公司" }
        if cleanText.contains("京东") { return "京东世纪信息技术有限公司" }
        if cleanText.contains("餐饮") { return "餐饮商户" }
        
        return "未知商户"
    }
    
    // MARK: - 辅助正则工具
    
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
    
    // 查找最后一个匹配项（针对金额提取优化）
    private func findLastMatch(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, options: [], range: range)
        if let lastMatch = matches.last, lastMatch.numberOfRanges > 1, let r = Range(lastMatch.range(at: 1), in: text) {
            return String(text[r])
        }
        return nil
    }
    
    private func findAllMatches(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, options: [], range: range)
        return matches.compactMap { match -> String? in
            if match.numberOfRanges > 1, let r = Range(match.range(at: 1), in: text) {
                return String(text[r])
            }
            return nil
        }
    }
    
    nonisolated private func pdfToImage(data: Data) -> UIImage? {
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
