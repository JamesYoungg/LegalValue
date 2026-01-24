import SwiftUI
import PDFKit

struct InvoiceDetailView: View {
    let invoice: InvoiceItem
    @State private var isFullScreen = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // 1. 票面预览区 (点击可全屏)
                if let data = invoice.imageData {
                    Group {
                        if invoice.isPDF {
                            PDFKitRepresentedView(data: data)
                                .frame(height: 300)
                        } else if let img = UIImage(data: data) {
                            Image(uiImage: img)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxHeight: 400)
                        }
                    }
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(12)
                    .onTapGesture { isFullScreen = true }
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .padding(8)
                            .background(.ultraThinMaterial)
                            .cornerRadius(8)
                            .padding(8)
                    }
                } else {
                    ContentUnavailableView("无原始凭证", systemImage: "doc.text.slash")
                        .frame(height: 200)
                }
                
                // 2. 信息详情区
                VStack(spacing: 0) {
                    DetailRow(label: "销售方", value: invoice.sellerName)
                    Divider()
                    DetailRow(label: "金额", value: "¥\(String(format: "%.2f", invoice.amount))")
                    Divider()
                    DetailRow(label: "发票号码", value: invoice.invoiceNumber)
                    Divider()
                    DetailRow(label: "开票日期", value: invoice.issueDate.formatted(date: .long, time: .omitted))
                    Divider()
                    DetailRow(label: "类目", value: invoice.category)
                    Divider()
                    DetailRow(label: "当前状态", value: invoice.status.rawValue)
                        .foregroundStyle(invoice.status.color)
                }
                .background(Color.white)
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
            }
            .padding()
        }
        .navigationTitle("发票详情")
        .background(Color(uiColor: .systemGroupedBackground))
        .fullScreenCover(isPresented: $isFullScreen) {
            FullScreenImageView(data: invoice.imageData, isPDF: invoice.isPDF)
        }
    }
}

// 简单的全屏查看器
struct FullScreenImageView: View {
    let data: Data?
    let isPDF: Bool
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            if let d = data {
                if isPDF {
                    PDFKitRepresentedView(data: d)
                } else if let img = UIImage(data: d) {
                    ZoomableScrollView {
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    }
                }
            }
            
            VStack {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.white)
                            .padding()
                    }
                }
                Spacer()
            }
        }
    }
}

// 辅助组件
struct DetailRow: View {
    let label: String; let value: String
    var body: some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).bold()
        }
        .padding()
    }
}

// 简单的 PDF 预览 Wrapper
struct PDFKitRepresentedView: UIViewRepresentable {
    let data: Data
    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        return pdfView
    }
    func updateUIView(_ uiView: PDFView, context: Context) {
        uiView.document = PDFDocument(data: data)
    }
}

// 支持缩放的 Image Wrapper
struct ZoomableScrollView<Content: View>: UIViewRepresentable {
    private var content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.delegate = context.coordinator
        scrollView.maximumZoomScale = 3.0
        scrollView.minimumZoomScale = 1.0
        let hostedView = UIHostingController(rootView: content)
        hostedView.view.translatesAutoresizingMaskIntoConstraints = true
        hostedView.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        hostedView.view.frame = scrollView.bounds
        scrollView.addSubview(hostedView.view)
        context.coordinator.hostingController = hostedView
        return scrollView
    }
    func updateUIView(_ uiView: UIScrollView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    class Coordinator: NSObject, UIScrollViewDelegate {
        var parent: ZoomableScrollView
        var hostingController: UIHostingController<Content>?
        init(_ parent: ZoomableScrollView) { self.parent = parent }
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { return hostingController?.view }
    }
}
