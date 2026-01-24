import SwiftUI
import UIKit
import PDFKit

// MARK: - 1. 通用分享组件
struct UniversalShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - 2. PDF 预览组件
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

// MARK: - 3. 可缩放图片组件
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
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { hostingController?.view }
    }
}

// MARK: - 4. 文件管理/预览页 (放在这里作为通用组件)
struct FileManageSheet: View {
    let attachment: CaseAttachment
    var onDelete: () -> Void
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            VStack {
                if attachment.type == .summons || attachment.name.lowercased().hasSuffix("pdf") {
                    PDFKitRepresentedView(data: attachment.data)
                } else {
                    if let img = UIImage(data: attachment.data) {
                        ZoomableScrollView {
                            Image(uiImage: img).resizable().aspectRatio(contentMode: .fit)
                        }
                    } else {
                        ContentUnavailableView("无法预览", systemImage: "doc.question")
                    }
                }
            }
            .navigationTitle(attachment.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(role: .destructive) {
                            onDelete()
                            dismiss()
                        } label: {
                            Label("解除关联并删除", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
    }
}
