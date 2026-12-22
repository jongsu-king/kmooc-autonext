import UIKit
import WebKit

// K-MOOC 자동재생 (iPhone, iPad)
// lms.kmooc.kr 강의 영상이 끝나면 다음 영상으로 넘어가 재생하는 전용 앱이다.
// 영상을 건너뛰거나 진도를 바꾸지 않는다. 사이트가 띄우는 "다음 영상보기" 버튼을 대신 누를 뿐이다.
// 자동 넘김 스크립트는 Mac 앱과 같은 파일(mac-app/Resources/autonext.js)을 쓴다.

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
    static let fileURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("KMOOCAutoNext.log")

    static func start() {
        queue.async {
            let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
            if let size = attrs?[.size] as? Int, size > 1_000_000 {
                try? FileManager.default.removeItem(at: fileURL)
            }
        }
    }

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

    static func read() -> String {
        queue.sync { (try? String(contentsOf: fileURL, encoding: .utf8)) ?? "" }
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

func isKmoocHost(_ host: String?) -> Bool {
    guard let h = host?.lowercased() else { return false }
    return h == "kmooc.kr" || h.hasSuffix(".kmooc.kr")
}

// MARK: - 설정

enum Settings {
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

// MARK: - 앱 전체가 함께 쓰는 것

@MainActor
final class Hub: NSObject, WKScriptMessageHandlerWithReply {
    static let shared = Hub()

    let world = WKContentWorld.world(name: "kmoocAutoNext")
    private(set) var testMode = false
    private var allowedHosts: Set<String> = ["lms.kmooc.kr"]
    private var browsers: [BrowserController] = []
    private var pumpTimer: Timer?
    private var lastPlayingAt = Date.distantPast

    func start() -> BrowserController {
        Log.start()
        Log.write("앱 시작")
        let main = BrowserController(configuration: makeConfiguration(), isMain: true)
        let t = Timer(timeInterval: 1.0, repeats: true) { _ in
            MainActor.assumeIsolated { Hub.shared.pump() }
        }
        RunLoop.main.add(t, forMode: .common)
        pumpTimer = t
        return main
    }

    private func makeConfiguration() -> WKWebViewConfiguration {
        let cfg = WKWebViewConfiguration()
        #if DEBUG
        // 시험할 때만 쓴다(디버그 빌드에만 들어간다). 흉내 서버 주소를 허용하고, 로그인 정보가 남지 않는 저장소를 쓴다.
        if let host = ProcessInfo.processInfo.environment["KMOOC_AUTONEXT_TEST_HOST"], !host.isEmpty {
            testMode = true
            allowedHosts.insert(host)
            cfg.websiteDataStore = .nonPersistent()
            let suite = "kmooc.autonext.test"
            if let testDefaults = UserDefaults(suiteName: suite) {
                testDefaults.removePersistentDomain(forName: suite)
                Settings.d = testDefaults
            }
        }
        #endif
        cfg.allowsInlineMediaPlayback = true                       // 영상을 페이지 안에서 재생
        cfg.mediaTypesRequiringUserActionForPlayback = []          // 누르지 않아도 재생 허용
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = true
        cfg.preferences.isElementFullscreenEnabled = true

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
            "enabled": Settings.autoNext,
            "touch": true,
            "inline": true
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: config),
              let json = String(data: data, encoding: .utf8) else { return nil }
        return "var __KMOOC_AUTONEXT_CONFIG__ = \(json);\n" + body
    }

    func startURL() -> URL {
        if testMode, let s = ProcessInfo.processInfo.environment["KMOOC_AUTONEXT_START"],
           let u = URL(string: s) { return u }
        if let u = Settings.lastURL, isKmoocHost(u.host), u.scheme == "https" { return u }
        return Const.home
    }

    func isSite(_ url: URL?) -> Bool {
        guard let url = url, let host = url.host else { return false }
        return allowedHosts.contains(url.port.map { "\(host):\($0)" } ?? host)
    }

    // MARK: 열린 화면 목록

    func add(_ b: BrowserController) { browsers.append(b) }
    func remove(_ b: BrowserController) { browsers.removeAll { $0 === b } }

    // MARK: 자동 넘김

    private func pump() {
        for b in browsers where b.isViewer {
            b.webView.evaluateJavaScript("window.__kmoocAutoNextPump?window.__kmoocAutoNextPump():0",
                                         in: nil, in: world) { result in
                if case .success(let value) = result, (value as? Int) == 2 { Hub.shared.lastPlayingAt = Date() }
            }
        }
        // 재생 중이거나 방금(1분 안에) 재생이 끝났으면 화면이 저절로 꺼지지 않게 한다.
        // 화면이 꺼지면 앱이 멈춰서 다음 영상으로 넘어가지 못한다.
        let keepAwake = browsers.contains { $0.isViewer } && Date().timeIntervalSince(lastPlayingAt) < 60
        if UIApplication.shared.isIdleTimerDisabled != keepAwake {
            UIApplication.shared.isIdleTimerDisabled = keepAwake
        }
    }

    func setAutoNext(_ on: Bool) {
        Settings.autoNext = on
        for b in browsers {
            b.refreshMenu()
            b.webView.evaluateJavaScript(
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
        let browser = browsers.first { $0.webView === message.webView }
        switch type {
        case "getEnabled":
            replyHandler(Settings.autoNext, nil)
        case "setEnabled":
            setAutoNext((body["value"] as? Bool) ?? true)
            replyHandler(true, nil)
        case "arrived":
            browser?.autoArrivedAt = Date()
            replyHandler(true, nil)
        case "windowFullscreen":
            browser?.setImmersive(true)
            replyHandler(true, nil)
        case "theaterOff":
            browser?.setImmersive(false)
            replyHandler(true, nil)
        case "log":
            if let text = body["text"] as? String {
                Log.write("[영상 \(brief(message.frameInfo.request.url))] " + String(text.prefix(300)))
            }
            replyHandler(true, nil)
        default:
            replyHandler(nil, nil)
        }
    }
}

// MARK: - 화면 하나 (강의실, 또는 사이트가 새로 연 창)

@MainActor
final class BrowserController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    let webView: WKWebView
    let isMain: Bool

    /// 자동으로 넘어온 영상 페이지가 열린 시각. 이어 보기 확인 창을 대신 누를지 정할 때 쓴다.
    var autoArrivedAt: Date?

    private var observations: [NSKeyValueObservation] = []
    private var immersive = false
    private var closing = false
    private var downloadTargets: [ObjectIdentifier: URL] = [:]
    private var backItem: UIBarButtonItem?
    private var forwardItem: UIBarButtonItem?
    private let progress = UIProgressView(progressViewStyle: .bar)
    private var bottomToSafe: NSLayoutConstraint?
    private var bottomToEdge: NSLayoutConstraint?

    init(configuration: WKWebViewConfiguration, isMain: Bool) {
        self.isMain = isMain
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init(nibName: nil, bundle: nil)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        Hub.shared.add(self)
    }

    required init?(coder: NSCoder) { fatalError("쓰지 않음") }

    var isViewer: Bool {
        guard let url = webView.url else { return false }
        return Hub.shared.isSite(url) && url.path.hasPrefix(Const.viewerPath)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        for v in [webView, progress] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
        }
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: safe.topAnchor),
            webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            progress.topAnchor.constraint(equalTo: safe.topAnchor),
            progress.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progress.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        // 평소에는 아래쪽 홈 막대 위까지만, 큰 화면에서는 화면 끝까지 쓴다.
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        bottomToSafe = webView.bottomAnchor.constraint(equalTo: safe.bottomAnchor)
        bottomToEdge = webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        bottomToSafe?.isActive = true

        title = Const.appTitle
        let back = barButton("chevron.left", "뒤로") { [weak self] in self?.webView.goBack() }
        let forward = barButton("chevron.right", "앞으로") { [weak self] in self?.webView.goForward() }
        backItem = back
        forwardItem = forward
        if isMain {
            let reload = barButton("arrow.clockwise", "새로 고침") { [weak self] in self?.reloadOrStart() }
            let home = barButton("house", "강의실 홈") { [weak self] in
                self?.webView.load(URLRequest(url: Const.home))
            }
            let gap = { UIBarButtonItem(systemItem: .flexibleSpace) }
            toolbarItems = [back, gap(), forward, gap(), reload, gap(), home]
            navigationController?.isToolbarHidden = false
        } else {
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                title: "닫기", primaryAction: UIAction { [weak self] _ in self?.requestClose() })
        }
        refreshMenu()

        observations = [
            webView.observe(\.title) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateTitle() }
            },
            webView.observe(\.canGoBack) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateNavButtons() }
            },
            webView.observe(\.canGoForward) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateNavButtons() }
            },
            webView.observe(\.estimatedProgress) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateProgress() }
            }
        ]
        updateNavButtons()
        if isMain { webView.load(URLRequest(url: Hub.shared.startURL())) }
    }

    private func barButton(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> UIBarButtonItem {
        let item = UIBarButtonItem(image: UIImage(systemName: symbol), primaryAction: UIAction { _ in action() })
        item.image = UIImage(systemName: symbol)
        item.accessibilityLabel = label
        return item
    }

    private func reloadOrStart() {
        if webView.url == nil { webView.load(URLRequest(url: Hub.shared.startURL())) } else { webView.reload() }
    }

    private func updateTitle() {
        let t = webView.title ?? ""
        title = t.isEmpty ? Const.appTitle : t
    }

    private func updateNavButtons() {
        backItem?.isEnabled = webView.canGoBack
        forwardItem?.isEnabled = webView.canGoForward
    }

    private func updateProgress() {
        progress.progress = Float(webView.estimatedProgress)
        progress.isHidden = webView.estimatedProgress >= 1
    }

    /// 오른쪽 위 메뉴: 자동 넘김 켬/끔, 새로 고침, 기록 보기.
    func refreshMenu() {
        let on = Settings.autoNext
        let auto = UIAction(title: "영상이 끝나면 다음 영상 재생", image: UIImage(systemName: "forward.end"),
                            state: on ? .on : .off) { _ in Hub.shared.setAutoNext(!on) }
        let reload = UIAction(title: "새로 고침", image: UIImage(systemName: "arrow.clockwise")) { [weak self] _ in
            self?.reloadOrStart()
        }
        let log = UIAction(title: "기록 보기", image: UIImage(systemName: "doc.text")) { [weak self] _ in
            self?.showLog()
        }
        let item = UIBarButtonItem(image: UIImage(systemName: on ? "forward.end.circle.fill" : "forward.end.circle"),
                                   menu: UIMenu(children: [auto, reload, log]))
        item.accessibilityLabel = on ? "자동 넘김 켜짐" : "자동 넘김 꺼짐"
        navigationItem.rightBarButtonItem = item
    }

    private func showLog() {
        let page = UIViewController()
        page.title = "기록"
        let text = UITextView()
        text.isEditable = false
        text.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        text.text = Log.read()
        page.view = text
        page.navigationItem.rightBarButtonItem = UIBarButtonItem(
            systemItem: .action, primaryAction: UIAction { [weak page] _ in
                guard let page = page else { return }
                let share = UIActivityViewController(activityItems: [Log.fileURL], applicationActivities: nil)
                share.popoverPresentationController?.barButtonItem = page.navigationItem.rightBarButtonItem
                page.present(share, animated: true)
            })
        page.navigationItem.leftBarButtonItem = UIBarButtonItem(
            systemItem: .done, primaryAction: UIAction { [weak page] _ in page?.dismiss(animated: true) })
        present(UINavigationController(rootViewController: page), animated: true)
    }

    // MARK: 큰 화면

    /// 전체 화면으로 보던 중 넘어왔을 때: 위쪽 막대를 숨기고 웹 화면이 화면을 다 쓰게 한다.
    func setImmersive(_ on: Bool) {
        guard immersive != on else { return }
        immersive = on
        updateBars()
    }

    private func updateBars() {
        // 영상 창은 가로로 눕히면 위쪽 막대를 숨긴다.
        let hide = !isMain && (immersive || traitCollection.verticalSizeClass == .compact)
        navigationController?.setNavigationBarHidden(hide, animated: false)
        view.backgroundColor = hide ? .black : .systemBackground
        (hide ? bottomToSafe : bottomToEdge)?.isActive = false
        (hide ? bottomToEdge : bottomToSafe)?.isActive = true
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    override var prefersStatusBarHidden: Bool { navigationController?.isNavigationBarHidden ?? false }
    override var prefersHomeIndicatorAutoHidden: Bool { navigationController?.isNavigationBarHidden ?? false }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        updateBars()
    }

    // MARK: 새 창과 닫기

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let child = BrowserController(configuration: configuration, isMain: false)
        let nav = UINavigationController(rootViewController: child)
        nav.modalPresentationStyle = .fullScreen
        Log.write("새 창: \(brief(navigationAction.request.url))")
        topPresenter().present(nav, animated: true)
        return child.webView
    }

    private func topPresenter() -> UIViewController {
        var top: UIViewController = navigationController ?? self
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }

    /// 영상 창은 사이트의 닫기 버튼을 거쳐 닫는다(일시정지 기록이 남게).
    private func requestClose() {
        guard isViewer, !closing else { dismissSelf(); return }
        closing = true
        webView.evaluateJavaScript("""
        (function(){var b=document.querySelector('#viewer .vod-header .btn-close');if(b){b.click();}})()
        """) { _, _ in }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.dismissSelf() }
    }

    func webViewDidClose(_ webView: WKWebView) { dismissSelf() }

    private var dismissed = false
    private func dismissSelf() {
        guard !isMain, !dismissed else { return }
        dismissed = true
        Log.write("창 닫힘: \(brief(webView.url))")
        let wasViewer = isViewer
        let opener = (navigationController?.presentingViewController as? UINavigationController)?
            .viewControllers.first as? BrowserController
        webView.stopLoading()
        webView.pauseAllMediaPlayback(completionHandler: nil)
        Hub.shared.remove(self)
        observations.removeAll()
        navigationController?.dismiss(animated: true) {
            // 컴퓨터의 브라우저에서는 영상 창을 닫을 때 사이트가 강의실 화면을 새로 고친다.
            // iOS에는 그 신호(beforeunload)가 없어서 앱이 대신 새로 고친다. 진도 표시가 바로 바뀐다.
            if wasViewer, let opener = opener, Hub.shared.isSite(opener.webView.url), !opener.isViewer {
                opener.webView.reload()
            }
        }
    }

    // MARK: 이동

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "blob", "data", "javascript"].contains(scheme) {
            // 카카오톡 앱으로 로그인하기 같은 주소는 그 앱에 넘긴다.
            if navigationAction.targetFrame?.isMainFrame ?? true { UIApplication.shared.open(url) }
            decisionHandler(.cancel)
            return
        }
        decisionHandler(navigationAction.shouldPerformDownload ? .download : .allow)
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
        let failing = (e.userInfo[NSURLErrorFailingURLStringErrorKey] as? String).flatMap { URL(string: $0) }
        let alert = UIAlertController(title: "페이지를 열지 못했습니다", message: e.localizedDescription, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "닫기", style: .cancel))
        if let failing = failing {
            alert.addAction(UIAlertAction(title: "다시 시도", style: .default) { [weak self] _ in
                self?.webView.load(URLRequest(url: failing))
            })
        }
        show(alert, orElse: {})
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Log.write("페이지 프로세스가 끝나서 다시 불러옴")
        webView.reload()
    }

    // MARK: 내려받기 (받은 뒤 공유 창을 띄워 파일 앱 등에 저장하게 한다)

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let clean = (suggestedFilename as NSString).lastPathComponent
        let url = dir.appendingPathComponent(clean.isEmpty ? "download" : clean)
        downloadTargets[ObjectIdentifier(download)] = url
        completionHandler(url)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let url = downloadTargets.removeValue(forKey: ObjectIdentifier(download)) else { return }
        Log.write("내려받음")
        let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        share.popoverPresentationController?.sourceView = view
        share.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        topPresenter().present(share, animated: true)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadTargets.removeValue(forKey: ObjectIdentifier(download))
        Log.write("내려받기 실패: \(error.localizedDescription)")
    }

    // MARK: 페이지가 띄우는 창 (alert, confirm, prompt)

    /// 화면에 올라와 있을 때만 띄운다. 새 창이 막 올라오는 중이면 잠깐 기다린다.
    private func show(_ alert: UIAlertController, attempt: Int = 0, orElse giveUp: @escaping () -> Void) {
        if viewIfLoaded?.window != nil, presentedViewController == nil, !(navigationController?.isBeingPresented ?? false) {
            present(alert, animated: true)
        } else if attempt < 30, !dismissed {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                guard let self = self else { giveUp(); return }
                self.show(alert, attempt: attempt + 1, orElse: giveUp)
            }
        } else {
            giveUp()
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "확인", style: .default) { _ in completionHandler() })
        show(alert, orElse: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        // 자동으로 넘어온 영상에서 "이어서 보시겠습니까?"가 뜨면, 자리에 없어도 멈추지 않게
        // 잠시 기다렸다가 "확인"을 대신 누른다. 직접 연 영상에서는 대신 누르지 않는다.
        let autoAccept = Settings.autoNext && isViewer
            && (autoArrivedAt.map { Date().timeIntervalSince($0) < 60 } ?? false)
        autoArrivedAt = nil

        var left = Const.resumeAutoAcceptSeconds
        let note = { (n: Int) in message + "\n\n\(n)초 뒤 자동으로 \"확인\"을 누릅니다." }
        let alert = UIAlertController(title: nil, message: autoAccept ? note(left) : message, preferredStyle: .alert)
        var timer: Timer?
        var answered = false
        let answer = { (ok: Bool) in
            if answered { return }
            answered = true
            timer?.invalidate()
            completionHandler(ok)
        }
        alert.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in answer(false) })
        alert.addAction(UIAlertAction(title: "확인", style: .default) { _ in answer(true) })
        show(alert, orElse: { answer(false) })

        if autoAccept {
            let t = Timer(timeInterval: 1.0, repeats: true) { t in
                left -= 1
                if left <= 0 { t.invalidate() }
                MainActor.assumeIsolated {
                    if left > 0 { alert.message = note(left); return }
                    Log.write("이어 보기 확인 창: 자동으로 확인")
                    alert.dismiss(animated: true) { answer(true) }
                }
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "확인", style: .default) { [weak alert] _ in
            completionHandler(alert?.textFields?.first?.text ?? "")
        })
        show(alert, orElse: { completionHandler(nil) })
    }
}

// MARK: - 시작

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: scene)
        w.rootViewController = UINavigationController(rootViewController: Hub.shared.start())
        w.makeKeyAndVisible()
        window = w
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
}
