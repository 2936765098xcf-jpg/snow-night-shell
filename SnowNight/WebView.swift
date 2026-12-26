import SwiftUI
import WebKit
import UIKit
import PhotosUI
import UniformTypeIdentifiers

struct WebView: UIViewRepresentable {
    static let home = URL(string: "https://xinchao-vps.tail613195.ts.net:8443/")!

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.websiteDataStore = .default()
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.backgroundColor = UIColor(red: 0.13, green: 0.13, blue: 0.14, alpha: 1)
        wv.isOpaque = true
        context.coordinator.attach(to: wv)
        context.coordinator.load()
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
        private weak var webView: WKWebView?
        private let retryPanel = UIView()
        private let message = UILabel()
        private var watchdog: DispatchWorkItem?
        private var waiting = false
        private var openPanelCompletion: (([URL]?) -> Void)?

        func attach(to wv: WKWebView) {
            webView = wv
            retryPanel.backgroundColor = UIColor(red: 0.13, green: 0.13, blue: 0.14, alpha: 1)
            retryPanel.translatesAutoresizingMaskIntoConstraints = false
            retryPanel.isHidden = true
            wv.addSubview(retryPanel)
            NSLayoutConstraint.activate([
                retryPanel.leadingAnchor.constraint(equalTo: wv.leadingAnchor),
                retryPanel.trailingAnchor.constraint(equalTo: wv.trailingAnchor),
                retryPanel.topAnchor.constraint(equalTo: wv.topAnchor),
                retryPanel.bottomAnchor.constraint(equalTo: wv.bottomAnchor),
            ])
            message.text = "雪夜刚才没连上\n\n检查一下网络，点下面重新连接。\n你的记录还在服务器上，不会丢。"
            message.textColor = UIColor(white: 0.9, alpha: 1)
            message.font = .systemFont(ofSize: 16, weight: .regular)
            message.numberOfLines = 0
            message.textAlignment = .center
            message.translatesAutoresizingMaskIntoConstraints = false
            let button = UIButton(type: .system)
            button.setTitle("重新连接", for: .normal)
            button.setTitleColor(UIColor(red: 0.94, green: 0.79, blue: 0.55, alpha: 1), for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 17, weight: .medium)
            button.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
            let stack = UIStackView(arrangedSubviews: [message, button])
            stack.axis = .vertical
            stack.alignment = .center
            stack.spacing = 22
            stack.translatesAutoresizingMaskIntoConstraints = false
            retryPanel.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.centerYAnchor.constraint(equalTo: retryPanel.centerYAnchor),
                stack.leadingAnchor.constraint(equalTo: retryPanel.leadingAnchor, constant: 28),
                stack.trailingAnchor.constraint(equalTo: retryPanel.trailingAnchor, constant: -28),
                button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
                button.widthAnchor.constraint(greaterThanOrEqualToConstant: 160),
            ])
        }

        func load() {
            guard let wv = webView else { return }
            retryPanel.isHidden = true
            waiting = true
            armWatchdog()
            wv.load(URLRequest(url: WebView.home, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 25))
        }

        private func armWatchdog() {
            watchdog?.cancel()
            let item = DispatchWorkItem { [weak self] in
                guard let self, self.waiting else { return }
                self.show("页面加载太久了\n\n可能是网络卡住了，点下面重新连接。\n你的记录还在服务器上，不会丢。")
            }
            watchdog = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 25, execute: item)
        }

        private func show(_ text: String) {
            waiting = false
            watchdog?.cancel()
            message.text = text
            retryPanel.isHidden = false
            retryPanel.superview?.bringSubviewToFront(retryPanel)
        }

        private func failed(_ error: Error) {
            if (error as NSError).code == NSURLErrorCancelled { return }
            show("雪夜刚才没连上\n\n检查一下网络，点下面重新连接。\n你的记录还在服务器上，不会丢。")
        }

        @objc private func retryTapped() {
            webView?.stopLoading()
            load()
        }

        // WKWebView 默认不会替网页的 <input type="file"> 打开选择器：头像、聊天图片、
        // 文件和相册上传都走这里。让系统相册或文件 App 选好副本，再把本地 URL 交回网页。
        func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
            openPanelCompletion?(nil)
            openPanelCompletion = completionHandler
            guard let presenter = topController() else { finishOpenPanel(nil); return }
            let choice = UIAlertController(title: "选择要上传的内容", message: "从相册选一张照片，或从文件里选照片、文件。", preferredStyle: .actionSheet)
            choice.addAction(UIAlertAction(title: "从相册选照片", style: .default) { [weak self, weak presenter] _ in
                self?.presentPhotoPicker(from: presenter, allowsMultiple: parameters.allowsMultipleSelection)
            })
            choice.addAction(UIAlertAction(title: "从文件里选", style: .default) { [weak self, weak presenter] _ in
                self?.presentDocumentPicker(from: presenter, allowsMultiple: parameters.allowsMultipleSelection)
            })
            choice.addAction(UIAlertAction(title: "取消", style: .cancel) { [weak self] _ in
                self?.finishOpenPanel(nil)
            })
            if let pop = choice.popoverPresentationController {
                pop.sourceView = presenter.view
                pop.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.maxY, width: 1, height: 1)
                pop.permittedArrowDirections = []
            }
            presenter.present(choice, animated: true)
        }

        private func topController() -> UIViewController? {
            var top = webView?.window?.rootViewController
            while let next = top?.presentedViewController { top = next }
            return top
        }

        private func finishOpenPanel(_ urls: [URL]?) {
            let callback = openPanelCompletion
            openPanelCompletion = nil
            callback?(urls)
        }

        private func presentPhotoPicker(from presenter: UIViewController, allowsMultiple: Bool) {
            var configuration = PHPickerConfiguration(photoLibrary: .shared())
            configuration.filter = .images
            configuration.selectionLimit = allowsMultiple ? 0 : 1
            let picker = PHPickerViewController(configuration: configuration)
            picker.delegate = self
            presenter.present(picker, animated: true)
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true) { [weak self] in
                guard !results.isEmpty else { self?.finishOpenPanel(nil); return }
                self?.loadPhoto(at: 0, providers: results.map { $0.itemProvider }, urls: [])
            }
        }

        private func loadPhoto(at index: Int, providers: [NSItemProvider], urls: [URL]) {
            guard index < providers.count else { finishOpenPanel(urls.isEmpty ? nil : urls); return }
            let provider = providers[index]
            guard provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else {
                loadPhoto(at: index + 1, providers: providers, urls: urls); return
            }
            provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] url, _ in
                var next = urls
                if let url,
                   let folder = try? FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: url, create: true),
                   let copied = try? FileManager.default.copyItem(at: url, to: folder.appendingPathComponent(url.lastPathComponent)) {
                    next.append(copied)
                }
                DispatchQueue.main.async { self?.loadPhoto(at: index + 1, providers: providers, urls: next) }
            }
        }

        private func presentDocumentPicker(from presenter: UIViewController, allowsMultiple: Bool) {
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
            picker.delegate = self
            picker.allowsMultipleSelection = allowsMultiple
            presenter.present(picker, animated: true)
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            finishOpenPanel(urls.isEmpty ? nil : urls)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            finishOpenPanel(nil)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            waiting = true
            retryPanel.isHidden = true
            armWatchdog()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            waiting = false
            watchdog?.cancel()
            // 如果只是超过 25 秒才慢慢加载成功，页面已经回来了，就把覆盖层收起来。
            retryPanel.isHidden = true
            // 壳能连上但页面脚本没起来时，也不把空白页永远留给用户；给明确提示和重连按钮。
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self, weak webView] in
                guard let self, let webView, self.retryPanel.isHidden else { return }
                webView.evaluateJavaScript("(function(){var a=document.getElementById('app');return !!(a&&a.children.length>0)})()") { result, _ in
                    if let ok = result as? NSNumber, !ok.boolValue {
                        self.show("页面没有正常显示出来\n\n点下面重新加载；如果还是在转，关掉雪夜再打开一次。")
                    }
                }
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            failed(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            failed(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            // iOS 内存紧张回收 WebKit 进程时原生壳原来只剩白屏；现在自动重载。
            webView.reload()
            waiting = true
            armWatchdog()
        }
    }
}
