import Cocoa
import WebKit

// K-MOOC 자동재생
// lms.kmooc.kr 강의 영상이 끝나면 다음 영상으로 넘어가 재생하는 전용 창이다.
// 영상을 건너뛰거나 진도를 바꾸지 않는다. 사이트가 띄우는 "다음 영상보기" 버튼을 대신 누를 뿐이다.

enum Const {
    static let appTitle = "K-MOOC 자동재생"
    static let home = URL(string: "https://lms.kmooc.kr/")!
    static let handlerName = "autonext"
    static let viewerPath = "/mod/vod/"
    static let countdownSeconds = 5
    static let resumeAutoAcceptSeconds = 10
}

// MARK: - 기록 파일

enum Log {
    private static let queue = DispatchQueue(label: "kmooc.autonext.log")
    static let fileURL: URL = {
        let dir = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("KMOOCAutoNext.log")
    }()

    static func start() {
        queue.async {
            let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
            if let size = attrs?[.size] as? Int, size > 1_000_000 {
                try? FileManager.default.removeItem(at: fileURL)
            }
        }
    }

    /// 아직 쓰지 못한 기록을 다 쓸 때까지 기다린다.
    static func flush() { queue.sync {} }

    static func write(_ text: String) {
        let stamp = Date()
        queue.async {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd HH:mm:ss"
            guard let data = (f.string(from: stamp) + " " + text + "\n").data(using: .utf8) else { return }
            if let h = try? FileHandle(forWritingTo: fileURL) {
                defer { try? h.close() }
                _ = try? h.seekToEnd()
                try? h.write(contentsOf: data)
            } else {
                try? data.write(to: fileURL)
            }
        }
    }
}

/// 기록에 남길 짧은 주소. 쿼리는 숫자 id만 남긴다.
func brief(_ url: URL?) -> String {
    guard let url = url else { return "-" }
    var s = (url.host ?? "") + (url.port.map { ":\($0)" } ?? "") + url.path
    if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
       let id = items.first(where: { $0.name == "id" })?.value,
       !id.isEmpty, id.allSatisfy({ $0.isNumber }) {
        s += "?id=\(id)"
    }
    return s
}

// MARK: - 설정

enum Settings {
    /// 시험할 때는 따로 둔 저장소로 바꿔서 실제 설정을 건드리지 않는다.
    static var d = UserDefaults.standard

    static var autoNext: Bool {
        get { d.object(forKey: "autoNext") == nil ? true : d.bool(forKey: "autoNext") }
        set { d.set(newValue, forKey: "autoNext") }
    }

    static var lastURL: URL? {
        get { d.string(forKey: "lastURL").flatMap { URL(string: $0) } }
        set { d.set(newValue?.absoluteString, forKey: "lastURL") }
    }
}

func isKmoocHost(_ host: String?) -> Bool {
    guard let h = host?.lowercased() else { return false }
    return h == "kmooc.kr" || h.hasSuffix(".kmooc.kr")
}

// MARK: - 창 하나

@MainActor
final class BrowserWindowController: NSObject, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    let window: NSWindow
    let webView: WKWebView
    let isMain: Bool
    let hasBar: Bool
    unowned let app: AppDelegate

    /// 자동으로 넘어온 영상 페이지가 열린 시각. 이어 보기 확인 창을 대신 누를지 정할 때 쓴다.
    var autoArrivedAt: Date?
    var autoCheckbox: NSButton?

    private var backButton: NSButton?
    private var forwardButton: NSButton?
    private var observations: [NSKeyValueObservation] = []
    private var closing = false
    private var downloadTargets: [ObjectIdentifier: URL] = [:]

    init(configuration: WKWebViewConfiguration, size: NSSize, isMain: Bool, hasBar: Bool, app: AppDelegate) {
        self.isMain = isMain
        self.hasBar = hasBar
        self.app = app
        let rect = NSRect(origin: .zero, size: size)
        webView = WKWebView(frame: rect, configuration: configuration)
        window = NSWindow(contentRect: rect,
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        super.init()

        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.fullScreenPrimary]
        window.minSize = NSSize(width: 520, height: 360)
        window.title = Const.appTitle
        window.delegate = self

        let content = NSView(frame: rect)
        webView.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(webView)
        var top = content.topAnchor
        if hasBar {
            let bar = makeBar()
            content.addSubview(bar)
            NSLayoutConstraint.activate([
                bar.topAnchor.constraint(equalTo: content.topAnchor),
                bar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
                bar.trailingAnchor.constraint(equalTo: content.trailingAnchor),
                bar.heightAnchor.constraint(equalToConstant: 40)
            ])
            top = bar.bottomAnchor
        }
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: top),
            webView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        window.contentView = content

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true

        observations.append(webView.observe(\.title, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.updateTitle() }
        })
        observations.append(webView.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.updateNavButtons() }
        })
        observations.append(webView.observe(\.canGoForward, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.updateNavButtons() }
        })
        updateNavButtons()
    }

    var isViewer: Bool {
        guard let url = webView.url else { return false }
        return url.path.contains(Const.viewerPath)
    }

    // MARK: 위쪽 막대 (영상 팝업 창에는 없음)

    private func symbolButton(_ symbol: String, _ label: String, _ action: Selector) -> NSButton {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label) ?? NSImage()
        let b = NSButton(image: image, target: self, action: action)
        b.bezelStyle = .texturedRounded
        b.toolTip = label
        return b
    }

    private func makeBar() -> NSView {
        let back = symbolButton("chevron.left", "뒤로", #selector(goBack))
        let forward = symbolButton("chevron.right", "앞으로", #selector(goForward))
        let reload = symbolButton("arrow.clockwise", "새로 고침", #selector(reloadPage))
        let home = NSButton(title: "강의실 홈", target: self, action: #selector(goHome))
        home.bezelStyle = .texturedRounded
        backButton = back
        forwardButton = forward

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let check = NSButton(checkboxWithTitle: "영상이 끝나면 자동으로 다음 영상 재생",
                             target: self, action: #selector(toggleAuto(_:)))
        check.state = Settings.autoNext ? .on : .off
        autoCheckbox = check

        let stack = NSStackView(views: [back, forward, reload, home, spacer, check])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 10, bottom: 0, right: 14)
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }

    private func updateTitle() {
        let t = webView.title ?? ""
        if t.isEmpty {
            window.title = Const.appTitle
        } else {
            window.title = hasBar ? "\(t) — \(Const.appTitle)" : t
        }
    }

    private func updateNavButtons() {
        backButton?.isEnabled = webView.canGoBack
        forwardButton?.isEnabled = webView.canGoForward
    }

    @objc func goBack() { webView.goBack() }
    @objc func goForward() { webView.goForward() }
    @objc func reloadPage() { webView.reload() }
    @objc func goHome() { webView.load(URLRequest(url: Const.home)) }
    @objc func toggleAuto(_ sender: NSButton) { app.setAutoNext(sender.state == .on) }

    func zoom(by factor: CGFloat?) {
        if let f = factor {
            webView.pageZoom = min(3.0, max(0.5, webView.pageZoom * f))
        } else {
            webView.pageZoom = 1.0
        }
    }

    /// 큰 화면을 이어 가라는 요청. 플레이어 전체 화면이 풀리는 중이면 끝난 뒤에 창을 전체 화면으로 바꾼다.
    func enterFullscreen(attempt: Int = 0) {
        guard window.isVisible, !window.styleMask.contains(.fullScreen) else { return }
        if webView.fullscreenState != .notInFullscreen && attempt < 8 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.enterFullscreen(attempt: attempt + 1)
            }
            return
        }
        window.toggleFullScreen(nil)
    }

    // MARK: 창 닫기

    /// 영상 창은 사이트의 닫기 버튼을 거쳐 닫는다(일시정지와 종료 기록이 남게).
    func requestPageClose() {
        let js = """
        (function(){var b=document.querySelector('#viewer .vod-header .btn-close');\
        if(b){b.click();return 'button';}window.close();return 'close';})()
        """
        webView.evaluateJavaScript(js) { _, _ in }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if closing || !isViewer { return true }
        closing = true
        requestPageClose()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self = self, self.window.isVisible else { return }
            self.window.close()
        }
        return false
    }

    func windowWillClose(_ notification: Notification) {
        observations.removeAll()
        Log.write("창 닫힘: \(brief(webView.url))")
        app.windowClosed(self)
    }

    func webViewDidClose(_ webView: WKWebView) {
        closing = true
        window.close()
    }

    // MARK: 새 창

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let screen = (window.screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        // 크기를 정해서 여는 창(영상 뷰어 같은 팝업)은 막대 없이, 새 탭으로 열리는 링크는 막대를 붙여 연다.
        let isPopup = windowFeatures.width != nil || windowFeatures.height != nil
        var w = CGFloat(windowFeatures.width?.doubleValue ?? 1280)
        var h = CGFloat(windowFeatures.height?.doubleValue ?? 860)
        w = min(max(w, 720), screen.width)
        h = min(max(h, 480), screen.height)
        let child = app.openWindow(configuration: configuration, size: NSSize(width: w, height: h),
                                   isMain: false, hasBar: !isPopup)
        Log.write("새 창: \(brief(navigationAction.request.url))")
        return child.webView
    }

    // MARK: 이동

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "blob", "data", "javascript"].contains(scheme) {
            if scheme == "mailto" || scheme == "tel" { NSWorkspace.shared.open(url) }
            decisionHandler(.cancel)
            return
        }
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if let http = navigationResponse.response as? HTTPURLResponse,
           let cd = http.value(forHTTPHeaderField: "Content-Disposition"),
           cd.lowercased().hasPrefix("attachment") {
            decisionHandler(.download)
            return
        }
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Log.write("열림: \(brief(webView.url))")
        if isMain, let url = webView.url, isKmoocHost(url.host), !url.path.lowercased().contains("login") {
            Settings.lastURL = url
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let e = error as NSError
        if e.code == NSURLErrorCancelled { return }
        if e.domain == "WebKitErrorDomain" && (e.code == 102 || e.code == 204) { return }
        Log.write("불러오기 실패: \(e.localizedDescription)")
        let failing = (e.userInfo[NSURLErrorFailingURLStringErrorKey] as? String) ?? ""
        showError(e.localizedDescription, retry: failing)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let e = error as NSError
        if e.code == NSURLErrorCancelled { return }
        Log.write("페이지 오류: \(e.localizedDescription)")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Log.write("페이지 프로세스가 끝나서 다시 불러옴")
        webView.reload()
    }

    private func escapeHTML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private func showError(_ message: String, retry: String) {
        var link = ""
        if let u = URL(string: retry), let s = u.scheme?.lowercased(), s == "http" || s == "https" {
            link = "<p><a href=\"\(escapeHTML(retry))\">다시 시도</a></p>"
        }
        let html = """
        <!doctype html><meta charset="utf-8">
        <body style="font:16px -apple-system,sans-serif;margin:64px;color:#333">
        <h2 style="font-weight:600">페이지를 열지 못했습니다</h2>
        <p>\(escapeHTML(message))</p>\(link)
        </body>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }

    // MARK: 내려받기

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let fm = FileManager.default
        guard let dir = fm.urls(for: .downloadsDirectory, in: .userDomainMask).first else {
            completionHandler(nil)
            return
        }
        let clean = (suggestedFilename as NSString).lastPathComponent
        let name = clean.isEmpty ? "download" : clean
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var url = dir.appendingPathComponent(name)
        var n = 2
        while fm.fileExists(atPath: url.path) {
            url = dir.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        downloadTargets[ObjectIdentifier(download)] = url
        completionHandler(url)
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let url = downloadTargets.removeValue(forKey: ObjectIdentifier(download)) {
            Log.write("내려받음: \(url.lastPathComponent)")
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadTargets.removeValue(forKey: ObjectIdentifier(download))
        Log.write("내려받기 실패: \(error.localizedDescription)")
    }

    // MARK: 페이지가 띄우는 창 (alert, confirm, prompt, 파일 고르기)

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        guard window.isVisible else { completionHandler(); return }
        let alert = NSAlert()
        alert.messageText = message
        alert.addButton(withTitle: "확인")
        alert.beginSheetModal(for: window) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        guard window.isVisible else { completionHandler(false); return }
        let alert = NSAlert()
        alert.messageText = message
        alert.addButton(withTitle: "확인")
        alert.addButton(withTitle: "취소")

        // 자동으로 넘어온 영상에서 "이어서 보시겠습니까?"가 뜨면, 자리에 없어도 멈추지 않게
        // 잠시 기다렸다가 "확인"을 대신 누른다.
        var timer: Timer?
        let autoAccept = Settings.autoNext && isViewer
            && (autoArrivedAt.map { Date().timeIntervalSince($0) < 60 } ?? false)
        if autoAccept {
            var left = Const.resumeAutoAcceptSeconds
            alert.informativeText = "\(left)초 뒤 자동으로 \"확인\"을 누릅니다."
            let sheetParent = window
            let t = Timer(timeInterval: 1.0, repeats: true) { timer in
                MainActor.assumeIsolated {
                    left -= 1
                    if left <= 0 {
                        timer.invalidate()
                        Log.write("이어 보기 확인 창: 자동으로 확인")
                        sheetParent.endSheet(alert.window, returnCode: .alertFirstButtonReturn)
                    } else {
                        alert.informativeText = "\(left)초 뒤 자동으로 \"확인\"을 누릅니다."
                    }
                }
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
        autoArrivedAt = nil

        alert.beginSheetModal(for: window) { response in
            timer?.invalidate()
            completionHandler(response == .alertFirstButtonReturn)
        }
    }

    // 비공개 대리자 메서드. 이것이 있어야 WKWebView가 페이지의 beforeunload 처리기를 실행한다.
    // 강의 뷰어는 여기서 창 닫힘 기록을 보내고 강의실 창을 새로 고친다(Safari와 같은 동작).
    @objc(_webView:runBeforeUnloadConfirmPanelWithMessage:initiatedByFrame:completionHandler:)
    func webView(_ webView: WKWebView, runBeforeUnloadConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        guard window.isVisible, !closing else { completionHandler(true); return }
        let alert = NSAlert()
        alert.messageText = "이 페이지에서 나가시겠습니까?"
        alert.informativeText = "입력하던 내용이 저장되지 않을 수 있습니다."
        alert.addButton(withTitle: "나가기")
        alert.addButton(withTitle: "머무르기")
        alert.beginSheetModal(for: window) { response in
            completionHandler(response == .alertFirstButtonReturn)
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        guard window.isVisible else { completionHandler(nil); return }
        let alert = NSAlert()
        alert.messageText = prompt
        alert.addButton(withTitle: "확인")
        alert.addButton(withTitle: "취소")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        field.stringValue = defaultText ?? ""
        alert.accessoryView = field
        alert.beginSheetModal(for: window) { response in
            completionHandler(response == .alertFirstButtonReturn ? field.stringValue : nil)
        }
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        guard window.isVisible else { completionHandler(nil); return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.canChooseFiles = true
        panel.beginSheetModal(for: window) { response in
            completionHandler(response == .OK ? panel.urls : nil)
        }
    }
}

// MARK: - 앱

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandlerWithReply {
    private(set) var controllers: [BrowserWindowController] = []
    private let world = WKContentWorld.world(name: "kmoocAutoNext")
    private var baseConfig: WKWebViewConfiguration!
    private var allowedHosts: Set<String> = ["lms.kmooc.kr"]
    private var testMode = false
    /// 시험할 때만: 창을 앞으로 가져오지 않고, 전체 화면 전환도 하지 않는다.
    private var quiet = false
    /// 시험할 때만: 화면 그림을 저장할 폴더.
    private var shotsDir: URL?
    private var shotCount = 0
    private var autoNextMenuItem: NSMenuItem!
    private var pumpTimer: Timer?
    private var activity: NSObjectProtocol?
    private var cascadePoint = NSPoint.zero

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        Log.start()
        Log.write("앱 시작")
        buildMenu()
        baseConfig = makeConfiguration()

        // 창이 가려져 있어도 타이머가 늦어지지 않게 한다(잠자기는 막지 않음).
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "강의 영상 자동 재생")

        openMainWindow()

        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pump() }
        }
        RunLoop.main.add(t, forMode: .common)
        pumpTimer = t

        if !quiet { NSApp.activate(ignoringOtherApps: true) }
        if shotsDir != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + (testMode ? 3 : 6)) { [weak self] in self?.snapshotMainWindowBar() }
        }
        if testMode, let spec = ProcessInfo.processInfo.environment["KMOOC_AUTONEXT_TEST_ACTIONS"] {
            // 예: "toggleOff@2,closeViewer@10,quit@13" (이름@초)
            for part in spec.split(separator: ",") {
                let kv = part.split(separator: "@")
                guard kv.count == 2, let after = Double(kv[1]) else { continue }
                let name = String(kv[0])
                DispatchQueue.main.asyncAfter(deadline: .now() + after) { [weak self] in self?.runTestAction(name) }
            }
        }
    }

    // MARK: 웹 설정

    private func safariVersion() -> String {
        if let b = Bundle(path: "/Applications/Safari.app"),
           let v = b.infoDictionary?["CFBundleShortVersionString"] as? String, !v.isEmpty {
            return v
        }
        return "18.0"
    }

    private func makeConfiguration() -> WKWebViewConfiguration {
        let cfg = WKWebViewConfiguration()
        let env = ProcessInfo.processInfo.environment
        // 아래 세 가지는 시험할 때만 쓰는 환경 변수다.
        quiet = env["KMOOC_AUTONEXT_QUIET"] == "1"
        if let dir = env["KMOOC_AUTONEXT_SHOTS"], !dir.isEmpty {
            shotsDir = URL(fileURLWithPath: dir, isDirectory: true)
        }
        if let host = env["KMOOC_AUTONEXT_TEST_HOST"], !host.isEmpty {
            // 흉내 서버 주소를 허용하고, 로그인 정보가 남지 않는 저장소를 쓴다.
            testMode = true
            allowedHosts.insert(host)
            cfg.websiteDataStore = .nonPersistent()
            let suite = "local.kmooc.autonext.test"
            if let testDefaults = UserDefaults(suiteName: suite) {
                testDefaults.removePersistentDomain(forName: suite)
                Settings.d = testDefaults
            }
        }

        cfg.mediaTypesRequiringUserActionForPlayback = []          // 누르지 않아도 재생 허용
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = true
        cfg.preferences.isElementFullscreenEnabled = true
        // 사이트가 Safari와 똑같이 대하도록 한다.
        cfg.applicationNameForUserAgent = "Version/\(safariVersion()) Safari/605.1.15"

        let ucc = cfg.userContentController
        ucc.addScriptMessageHandler(self, contentWorld: world, name: Const.handlerName)
        if let source = loadScript() {
            ucc.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart,
                                           forMainFrameOnly: true, in: world))
        } else {
            Log.write("autonext.js를 찾지 못함")
        }
        return cfg
    }

    private func loadScript() -> String? {
        guard let url = Bundle.main.url(forResource: "autonext", withExtension: "js"),
              let body = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let config: [String: Any] = [
            "hosts": Array(allowedHosts).sorted(),
            "countdown": Const.countdownSeconds,
            "enabled": Settings.autoNext
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: config),
              let json = String(data: data, encoding: .utf8) else { return nil }
        return "var __KMOOC_AUTONEXT_CONFIG__ = \(json);\n" + body
    }

    // MARK: 창 관리

    @discardableResult
    func openWindow(configuration: WKWebViewConfiguration, size: NSSize, isMain: Bool, hasBar: Bool) -> BrowserWindowController {
        let c = BrowserWindowController(configuration: configuration, size: size, isMain: isMain, hasBar: hasBar, app: self)
        controllers.append(c)
        c.window.center()
        cascadePoint = c.window.cascadeTopLeft(from: cascadePoint)
        if quiet {
            c.window.orderFront(nil)
        } else {
            c.window.makeKeyAndOrderFront(nil)
        }
        return c
    }

    private func startURL() -> URL {
        let env = ProcessInfo.processInfo.environment
        if testMode, let s = env["KMOOC_AUTONEXT_START"], let u = URL(string: s) { return u }
        if let u = Settings.lastURL, isKmoocHost(u.host), u.scheme == "https" { return u }
        return Const.home
    }

    private func openMainWindow() {
        let visible = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        let size = NSSize(width: min(1320, visible.width), height: min(900, visible.height))
        let c = openWindow(configuration: baseConfig, size: size, isMain: true, hasBar: true)
        c.webView.load(URLRequest(url: startURL()))
    }

    func windowClosed(_ controller: BrowserWindowController) {
        controllers.removeAll { $0 === controller }
    }

    private var currentController: BrowserWindowController? {
        controllers.first { $0.window.isKeyWindow }
            ?? controllers.first { $0.window.isMainWindow }
            ?? controllers.last
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !controllers.contains(where: { $0.isMain }) { openMainWindow() }
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // 열려 있는 영상 창은 사이트의 닫기 절차를 거치게 한 뒤 끝낸다.
        let viewers = controllers.filter { $0.isViewer }
        if viewers.isEmpty { return .terminateNow }
        viewers.forEach { $0.requestPageClose() }
        // 종료를 기다리는 동안에도 돌아가도록 실행 루프 타이머를 쓴다.
        let timer = Timer(timeInterval: 1.5, repeats: false) { _ in
            MainActor.assumeIsolated { NSApp.reply(toApplicationShouldTerminate: true) }
        }
        RunLoop.main.add(timer, forMode: .common)
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        Log.write("앱 종료")
        Log.flush()
    }

    // MARK: 자동 넘김

    private func pump() {
        for c in controllers where c.isViewer {
            c.webView.evaluateJavaScript("window.__kmoocAutoNextPump?window.__kmoocAutoNextPump():0",
                                         in: nil, in: world) { _ in }
        }
    }

    func setAutoNext(_ on: Bool) {
        Settings.autoNext = on
        autoNextMenuItem?.state = on ? .on : .off
        for c in controllers {
            c.autoCheckbox?.state = on ? .on : .off
            c.webView.evaluateJavaScript(
                "window.__kmoocAutoNextSetEnabled?window.__kmoocAutoNextSetEnabled(\(on ? "true" : "false")):0",
                in: nil, in: world) { _ in }
        }
        Log.write("자동 다음 영상: \(on ? "켬" : "끔")")
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        let origin = message.frameInfo.securityOrigin
        let hostPort = origin.port == 0 ? origin.host : "\(origin.host):\(origin.port)"
        guard message.frameInfo.isMainFrame, allowedHosts.contains(hostPort),
              let body = message.body as? [String: Any], let type = body["type"] as? String else {
            replyHandler(nil, nil)
            return
        }
        let controller = controllers.first { $0.webView === message.webView }
        switch type {
        case "getEnabled":
            replyHandler(Settings.autoNext, nil)
        case "setEnabled":
            setAutoNext((body["value"] as? Bool) ?? true)
            replyHandler(true, nil)
        case "arrived":
            controller?.autoArrivedAt = Date()
            replyHandler(true, nil)
        case "windowFullscreen":
            if quiet {
                Log.write("전체 화면 요청(시험 중이라 바꾸지 않음)")
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { controller?.enterFullscreen() }
            }
            replyHandler(true, nil)
        case "log":
            if let text = body["text"] as? String {
                Log.write("[영상 \(brief(message.frameInfo.request.url))] " + String(text.prefix(300)))
                if shotsDir != nil {
                    let tags = ["다음 영상 찾음": "countdown", "큰 화면 적용": "theater", "다음 영상 없음": "nonext"]
                    if let tag = tags.first(where: { text.hasPrefix($0.key) })?.value {
                        snapshot(controller, tag: tag)
                    }
                }
            }
            replyHandler(true, nil)
        default:
            replyHandler(nil, nil)
        }
    }

    // MARK: 시험용 동작

    private func runTestAction(_ name: String) {
        Log.write("시험 동작: \(name)")
        switch name {
        case "toggleOff": setAutoNext(false)
        case "toggleOn": setAutoNext(true)
        case "closeViewer": controllers.filter { !$0.isMain }.forEach { $0.window.performClose(nil) }
        case "quit": NSApp.terminate(nil)
        default: break
        }
    }

    // MARK: 시험용 화면 그림

    private func writePNG(_ rep: NSBitmapImageRep?, _ name: String) {
        guard let dir = shotsDir, let png = rep?.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: dir.appendingPathComponent(name))
    }

    private func snapshot(_ controller: BrowserWindowController?, tag: String) {
        guard shotsDir != nil, let controller = controller else { return }
        shotCount += 1
        let name = String(format: "shot-%02d-%@.png", shotCount, tag)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            controller.webView.takeSnapshot(with: nil) { image, _ in
                let rep = image?.tiffRepresentation.flatMap { NSBitmapImageRep(data: $0) }
                self?.writePNG(rep, name)
            }
        }
    }

    private func snapshotMainWindowBar() {
        guard shotsDir != nil, let view = controllers.first(where: { $0.isMain })?.window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        // 창 바탕색을 먼저 칠해 실제 창과 같은 모습으로 남긴다.
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ctx
            view.effectiveAppearance.performAsCurrentDrawingAppearance {
                NSColor.windowBackgroundColor.setFill()
                NSRect(origin: .zero, size: view.bounds.size).fill()
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        writePNG(rep, "shot-00-main-window.png")
    }

    // MARK: 메뉴

    @objc func menuReload(_ sender: Any?) { currentController?.reloadPage() }
    @objc func menuBack(_ sender: Any?) { currentController?.goBack() }
    @objc func menuForward(_ sender: Any?) { currentController?.goForward() }
    @objc func menuZoomIn(_ sender: Any?) { currentController?.zoom(by: 1.1) }
    @objc func menuZoomOut(_ sender: Any?) { currentController?.zoom(by: 1 / 1.1) }
    @objc func menuZoomReset(_ sender: Any?) { currentController?.zoom(by: nil) }
    @objc func menuToggleAuto(_ sender: Any?) { setAutoNext(!Settings.autoNext) }
    @objc func menuShowLog(_ sender: Any?) { NSWorkspace.shared.activateFileViewerSelecting([Log.fileURL]) }

    @objc func menuHome(_ sender: Any?) {
        if let main = controllers.first(where: { $0.isMain }) {
            main.goHome()
            main.window.makeKeyAndOrderFront(nil)
        } else {
            openMainWindow()
        }
    }

    private func item(_ title: String, _ action: Selector?, _ key: String = "",
                      _ modifiers: NSEvent.ModifierFlags = .command, target: AnyObject? = nil) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.keyEquivalentModifierMask = modifiers
        i.target = target
        return i
    }

    private func buildMenu() {
        let mainMenu = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(item("\(Const.appTitle)에 관하여", #selector(NSApplication.orderFrontStandardAboutPanel(_:))))
        appMenu.addItem(.separator())
        appMenu.addItem(item("\(Const.appTitle) 가리기", #selector(NSApplication.hide(_:)), "h"))
        appMenu.addItem(item("기타 가리기", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        appMenu.addItem(.separator())
        appMenu.addItem(item("\(Const.appTitle) 종료", #selector(NSApplication.terminate(_:)), "q"))
        let appItem = NSMenuItem()
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        let edit = NSMenu(title: "편집")
        edit.addItem(item("실행 취소", Selector(("undo:")), "z"))
        edit.addItem(item("실행 복귀", Selector(("redo:")), "z", [.command, .shift]))
        edit.addItem(.separator())
        edit.addItem(item("오려두기", #selector(NSText.cut(_:)), "x"))
        edit.addItem(item("복사하기", #selector(NSText.copy(_:)), "c"))
        edit.addItem(item("붙여넣기", #selector(NSText.paste(_:)), "v"))
        edit.addItem(item("전체 선택", #selector(NSText.selectAll(_:)), "a"))
        let editItem = NSMenuItem()
        editItem.submenu = edit
        mainMenu.addItem(editItem)

        let view = NSMenu(title: "보기")
        view.addItem(item("새로 고침", #selector(menuReload(_:)), "r", target: self))
        view.addItem(item("뒤로", #selector(menuBack(_:)), "[", target: self))
        view.addItem(item("앞으로", #selector(menuForward(_:)), "]", target: self))
        view.addItem(item("강의실 홈", #selector(menuHome(_:)), "h", [.command, .shift], target: self))
        view.addItem(.separator())
        view.addItem(item("확대", #selector(menuZoomIn(_:)), "+", target: self))
        view.addItem(item("축소", #selector(menuZoomOut(_:)), "-", target: self))
        view.addItem(item("실제 크기", #selector(menuZoomReset(_:)), "0", target: self))
        view.addItem(.separator())
        view.addItem(item("전체 화면", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]))
        let viewItem = NSMenuItem()
        viewItem.submenu = view
        mainMenu.addItem(viewItem)

        let auto = NSMenu(title: "자동 넘김")
        autoNextMenuItem = item("영상이 끝나면 자동으로 다음 영상 재생", #selector(menuToggleAuto(_:)), "n",
                                [.command, .shift], target: self)
        autoNextMenuItem.state = Settings.autoNext ? .on : .off
        auto.addItem(autoNextMenuItem)
        auto.addItem(.separator())
        auto.addItem(item("기록 파일 보기", #selector(menuShowLog(_:)), target: self))
        let autoItem = NSMenuItem()
        autoItem.submenu = auto
        mainMenu.addItem(autoItem)

        let windowMenu = NSMenu(title: "윈도우")
        windowMenu.addItem(item("최소화", #selector(NSWindow.performMiniaturize(_:)), "m"))
        windowMenu.addItem(item("확대/축소", #selector(NSWindow.performZoom(_:))))
        windowMenu.addItem(item("닫기", #selector(NSWindow.performClose(_:)), "w"))
        let windowItem = NSMenuItem()
        windowItem.submenu = windowMenu
        mainMenu.addItem(windowItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }
}

// MARK: - 시작

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let appDelegate = AppDelegate()
    application.delegate = appDelegate
    application.setActivationPolicy(.regular)
    application.run()
}
