// K-MOOC 자동재생 (Windows)
//
// lms.kmooc.kr 강의 영상이 끝나면 다음 영상으로 넘어가 재생하는 전용 창이다.
// 영상을 건너뛰거나 진도를 바꾸지 않는다. 사이트가 띄우는 "다음 영상보기" 버튼을 대신 누를 뿐이다.
//
// 화면은 WebView2(Windows에 들어 있는 Edge 엔진)로 그린다.
// 자동 넘김 스크립트는 크롬 확장 프로그램과 같은 파일(chrome-extension/content.js)을 그대로 넣어 쓴다.

using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Text;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace KmoocAutoNext
{
    // ---- 앱 전체가 함께 쓰는 것: 설정, 기록 파일, 브라우저 환경 ----
    static class App
    {
        public const string Title = "K-MOOC 자동재생";
        public const string Home = "https://lms.kmooc.kr/";
        public const string SiteHost = "lms.kmooc.kr";
        public const string ViewerPath = "/mod/vod/";
        public const int ResumeAutoAcceptSeconds = 10;

        public static readonly List<BrowserForm> Forms = new List<BrowserForm>();
        public static bool AutoNext = true;
        public static string LastUrl = "";

        // 시험할 때만 쓴다. "127.0.0.1:포트" 꼴이며, 이 주소의 흉내 서버를 K-MOOC처럼 다룬다.
        public static string TestHost = "";
        public static bool TestMode { get { return TestHost.Length > 0; } }

        static string dataDir;
        static string settingsFile;
        static string logFile;
        static string contentScript;
        static Task<CoreWebView2Environment> envTask;
        static readonly object logLock = new object();

        public static void Init()
        {
            TestHost = Environment.GetEnvironmentVariable("KMOOC_AUTONEXT_TEST_HOST") ?? "";

            string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            // 시험할 때는 따로 둔 폴더를 써서 실제 로그인 정보와 설정을 건드리지 않는다.
            dataDir = Path.Combine(local, "KMOOC-AutoNext", TestMode ? "app-test" : "app");
            Directory.CreateDirectory(dataDir);
            settingsFile = Path.Combine(dataDir, "settings.txt");

            logFile = Environment.GetEnvironmentVariable("KMOOC_AUTONEXT_LOG");
            if (string.IsNullOrEmpty(logFile)) { logFile = Path.Combine(dataDir, "app.log"); }
            try
            {
                var info = new FileInfo(logFile);
                if (info.Exists && info.Length > 1000000) { info.Delete(); }
            }
            catch (Exception) { }

            if (!TestMode) { LoadSettings(); }
            contentScript = ReadResource("content.js");
        }

        static string ReadResource(string name)
        {
            using (Stream stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
            {
                if (stream == null) { return ""; }
                using (var reader = new StreamReader(stream, Encoding.UTF8)) { return reader.ReadToEnd(); }
            }
        }

        // ---- 설정 ----
        static void LoadSettings()
        {
            try
            {
                if (!File.Exists(settingsFile)) { return; }
                foreach (string line in File.ReadAllLines(settingsFile, Encoding.UTF8))
                {
                    int eq = line.IndexOf('=');
                    if (eq <= 0) { continue; }
                    string key = line.Substring(0, eq);
                    string value = line.Substring(eq + 1);
                    if (key == "autoNext") { AutoNext = value != "0"; }
                    else if (key == "lastUrl") { LastUrl = value; }
                }
            }
            catch (Exception) { }
        }

        public static void SaveSettings()
        {
            if (TestMode) { return; }
            try
            {
                File.WriteAllLines(settingsFile, new[] { "autoNext=" + (AutoNext ? "1" : "0"), "lastUrl=" + LastUrl }, Encoding.UTF8);
            }
            catch (Exception) { }
        }

        // ---- 기록 파일 ----
        public static string LogFile { get { return logFile; } }

        public static void Log(string text)
        {
            try
            {
                lock (logLock)
                {
                    File.AppendAllText(logFile, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + " " + text + Environment.NewLine, Encoding.UTF8);
                }
            }
            catch (Exception) { }
        }

        /// 기록에 남길 짧은 주소. 쿼리는 숫자 id만 남긴다.
        public static string Brief(Uri url)
        {
            if (url == null) { return "-"; }
            if (!url.IsAbsoluteUri || (url.Scheme != "http" && url.Scheme != "https")) { return url.Scheme + ":"; }
            string text = url.Authority + url.AbsolutePath;
            foreach (string part in url.Query.TrimStart('?').Split('&'))
            {
                if (!part.StartsWith("id=", StringComparison.Ordinal)) { continue; }
                string id = part.Substring(3);
                bool digits = id.Length > 0;
                foreach (char c in id) { if (c < '0' || c > '9') { digits = false; } }
                if (digits) { text += "?id=" + id; }
                break;
            }
            return text;
        }

        public static Uri ParseUri(string text)
        {
            Uri url;
            return Uri.TryCreate(text, UriKind.Absolute, out url) ? url : null;
        }

        // ---- 어느 주소를 K-MOOC로 볼지 ----
        public static bool IsSiteUrl(Uri url)
        {
            if (url == null || !url.IsAbsoluteUri) { return false; }
            if (url.Scheme == "https" && url.Host == SiteHost) { return true; }
            return TestMode && url.Authority == TestHost;
        }

        public static bool IsViewerUrl(Uri url)
        {
            return IsSiteUrl(url) && url.AbsolutePath.StartsWith(ViewerPath, StringComparison.Ordinal);
        }

        public static bool IsKmoocHost(string host)
        {
            if (string.IsNullOrEmpty(host)) { return false; }
            host = host.ToLowerInvariant();
            return host == "kmooc.kr" || host.EndsWith(".kmooc.kr", StringComparison.Ordinal);
        }

        public static string StartUrl()
        {
            string start = Environment.GetEnvironmentVariable("KMOOC_AUTONEXT_START");
            if (TestMode && !string.IsNullOrEmpty(start)) { return start; }
            Uri last = ParseUri(LastUrl);
            if (last != null && last.Scheme == "https" && IsKmoocHost(last.Host)) { return LastUrl; }
            return Home;
        }

        // ---- 브라우저 환경 (모든 창이 함께 쓴다) ----
        public static Task<CoreWebView2Environment> GetEnvironment()
        {
            if (envTask == null)
            {
                var options = new CoreWebView2EnvironmentOptions();
                // 누르지 않아도 다음 영상이 소리와 함께 재생되게 한다.
                options.AdditionalBrowserArguments = "--autoplay-policy=no-user-gesture-required";
                envTask = CoreWebView2Environment.CreateAsync(null, Path.Combine(dataDir, "WebView2"), options);
            }
            return envTask;
        }

        // ---- 페이지에 넣는 스크립트 ----
        // 강의실 페이지가 열릴 때마다 켬/끔 설정을 페이지에 알려 주고,
        // 영상 창(/mod/vod/)에서는 자동 넘김 스크립트를 실행한다.
        public static string BuildScript()
        {
            var sb = new StringBuilder();
            sb.Append("(function(){\n");
            sb.Append("var hosts=[\"").Append(SiteHost).Append("\"");
            if (TestMode) { sb.Append(",\"").Append(TestHost).Append("\""); }
            sb.Append("];\n");
            sb.Append("if(hosts.indexOf(location.host)===-1){return;}\n");
            sb.Append(EnabledScript()).Append("\n");
            sb.Append("if(location.pathname.indexOf('").Append(ViewerPath).Append("')!==0){return;}\n");
            sb.Append("if(window.top!==window){return;}\n");
            sb.Append("var post=function(t,d){try{window.chrome.webview.postMessage('kmoocAutoNext|'+t+'|'+(d||''));}catch(e){}};\n");
            sb.Append("var run=function(){\n");
            sb.Append("if(window.__kmoocAutoNext){return;}\n");   // 이미 들어가 있으면 건너뛴다
            sb.Append("post('ready');\n");
            sb.Append("try{\n");
            sb.Append(contentScript);
            sb.Append("\n}catch(e){post('error',String((e&&e.message)||e));}\n");
            sb.Append("};\n");
            sb.Append("if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',run);}else{run();}\n");
            sb.Append("})();");
            return sb.ToString();
        }

        public static string EnabledScript()
        {
            return "try{localStorage.setItem('kmoocAutoNext.enabled','" + (AutoNext ? "1" : "0") + "');}catch(e){}";
        }

        // ---- 자동 넘김 켬/끔 ----
        public static void SetAutoNext(bool on)
        {
            if (AutoNext == on) { return; }
            AutoNext = on;
            SaveSettings();
            Log("자동 다음 영상: " + (on ? "켬" : "끔"));
            foreach (BrowserForm form in Forms.ToArray()) { form.ApplyAutoNext(); }
        }
    }

    // ---- 창 하나 ----
    // 큰 창(강의실)에는 위쪽 막대가 있고, 사이트가 새로 여는 창(영상 창 등)에는 없다.
    sealed class BrowserForm : Form
    {
        public readonly WebView2 Web = new WebView2();
        readonly bool isMain;
        string scriptId;
        DateTime autoArrivedAt = DateTime.MinValue;   // 자동으로 다음 영상으로 넘어가기 시작한 때
        bool closingViaSite;
        bool reallyClose;
        bool syncing;
        Button backButton;
        Button forwardButton;
        CheckBox autoCheck;

        CoreWebView2 Core { get { return Web.CoreWebView2; } }

        public BrowserForm(bool isMain, Size? size)
        {
            this.isMain = isMain;
            Text = App.Title;
            Font = SystemFonts.MessageBoxFont;
            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.Dpi;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch (Exception) { }

            if (isMain)
            {
                StartPosition = FormStartPosition.CenterScreen;
                ClientSize = new Size(1280, 860);
            }
            else
            {
                StartPosition = FormStartPosition.WindowsDefaultLocation;
                ClientSize = size ?? new Size(1000, 640);
            }

            Web.Dock = DockStyle.Fill;
            Controls.Add(Web);
            if (isMain) { Controls.Add(MakeBar()); }   // 나중에 넣은 것이 먼저 자리를 잡는다(위쪽 막대 → 나머지는 웹 화면)

            App.Forms.Add(this);
            if (isMain) { Load += async (s, e) => { await StartMainAsync(); }; }
        }

        // ---- 위쪽 막대 ----
        Button MakeButton(string text, string tip, EventHandler onClick, ToolTip tips)
        {
            var button = new Button { Text = text, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, Margin = new Padding(3, 3, 3, 3), Padding = new Padding(6, 2, 6, 2) };
            button.Click += onClick;
            tips.SetToolTip(button, tip);
            return button;
        }

        Control MakeBar()
        {
            var tips = new ToolTip();
            var bar = new Panel { Dock = DockStyle.Top, Height = 42, Padding = new Padding(6, 4, 10, 4) };

            backButton = MakeButton("←", "뒤로", (s, e) => { if (Core != null && Core.CanGoBack) { Core.GoBack(); } }, tips);
            forwardButton = MakeButton("→", "앞으로", (s, e) => { if (Core != null && Core.CanGoForward) { Core.GoForward(); } }, tips);
            Button reload = MakeButton("새로 고침", "새로 고침", (s, e) => { if (Core != null) { Core.Reload(); } }, tips);
            Button home = MakeButton("강의실 홈", "K-MOOC 강의실 첫 화면", (s, e) => { if (Core != null) { Core.Navigate(App.Home); } }, tips);
            Button log = MakeButton("기록 파일", "동작 기록 파일 열기", (s, e) => OpenLog(), tips);
            backButton.Enabled = false;
            forwardButton.Enabled = false;

            var left = new FlowLayoutPanel { Dock = DockStyle.Left, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, WrapContents = false };
            left.Controls.AddRange(new Control[] { backButton, forwardButton, reload, home, log });

            autoCheck = new CheckBox { Text = "영상이 끝나면 자동으로 다음 영상 재생", AutoSize = true, Checked = App.AutoNext, Dock = DockStyle.Right };
            autoCheck.CheckedChanged += (s, e) => { if (!syncing) { App.SetAutoNext(autoCheck.Checked); } };

            bar.Controls.Add(left);
            bar.Controls.Add(autoCheck);
            return bar;
        }

        void OpenLog()
        {
            try
            {
                if (!File.Exists(App.LogFile)) { App.Log("기록 파일 열기"); }
                System.Diagnostics.Process.Start("notepad.exe", "\"" + App.LogFile + "\"");
            }
            catch (Exception) { }
        }

        void UpdateTitle()
        {
            string title = Core != null ? Core.DocumentTitle : "";
            if (string.IsNullOrEmpty(title)) { Text = App.Title; }
            else { Text = isMain ? title + " - " + App.Title : title; }
        }

        void UpdateNavButtons()
        {
            if (backButton == null || Core == null) { return; }
            backButton.Enabled = Core.CanGoBack;
            forwardButton.Enabled = Core.CanGoForward;
        }

        // ---- 시작 ----
        async Task StartMainAsync()
        {
            try
            {
                await InitAsync();
                Core.Navigate(App.StartUrl());
            }
            catch (WebView2RuntimeNotFoundException)
            {
                MessageBox.Show(this,
                    "Microsoft Edge WebView2 런타임을 찾지 못했습니다.\n\n" +
                    "Microsoft의 WebView2 내려받기 페이지에서 \"Evergreen Bootstrapper\"를 받아 설치한 뒤 다시 실행해 주세요.",
                    App.Title, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                reallyClose = true;
                Close();
            }
            catch (Exception ex)
            {
                App.Log("시작 실패: " + ex.Message);
                MessageBox.Show(this, "화면을 준비하지 못했습니다.\n\n" + ex.Message, App.Title, MessageBoxButtons.OK, MessageBoxIcon.Error);
                reallyClose = true;
                Close();
            }
        }

        public async Task InitAsync()
        {
            CoreWebView2Environment environment = await App.GetEnvironment();
            await Web.EnsureCoreWebView2Async(environment);

            Core.Settings.AreDefaultScriptDialogsEnabled = false;   // alert, confirm 창을 직접 그린다(자동 확인 때문)
            Core.Settings.IsStatusBarEnabled = false;
            scriptId = await Core.AddScriptToExecuteOnDocumentCreatedAsync(App.BuildScript());

            // 사이트가 새로 연 창의 첫 페이지에는 위에서 등록한 스크립트가 들어가지 않는 경우가 있어서,
            // 페이지가 준비되면 한 번 더 넣는다. 이미 들어가 있으면 스크립트가 스스로 건너뛴다.
            Core.DOMContentLoaded += async (s, e) =>
            {
                try { await Core.ExecuteScriptAsync(App.BuildScript()); } catch (Exception) { }
            };

            Core.NewWindowRequested += OnNewWindowRequested;
            Core.WindowCloseRequested += (s, e) => { reallyClose = true; Close(); };
            Core.DocumentTitleChanged += (s, e) => UpdateTitle();
            Core.HistoryChanged += (s, e) => UpdateNavButtons();
            Core.WebMessageReceived += OnWebMessage;
            Core.ScriptDialogOpening += OnScriptDialog;
            Core.NavigationCompleted += OnNavigationCompleted;
            Core.ProcessFailed += (s, e) => App.Log("페이지 프로세스 오류: " + e.ProcessFailedKind);
        }

        // ---- 사이트가 새 창을 열 때 (영상 창, 로그인 창 등) ----
        async void OnNewWindowRequested(object sender, CoreWebView2NewWindowRequestedEventArgs e)
        {
            CoreWebView2Deferral deferral = e.GetDeferral();
            try
            {
                Size? size = null;
                if (e.WindowFeatures != null && e.WindowFeatures.HasSize)
                {
                    size = new Size((int)e.WindowFeatures.Width, (int)e.WindowFeatures.Height);
                }
                var popup = new BrowserForm(false, size);
                popup.Show();
                await popup.InitAsync();
                e.NewWindow = popup.Core;
                e.Handled = true;
                App.Log("새 창: " + App.Brief(App.ParseUri(e.Uri)));
            }
            catch (Exception ex)
            {
                App.Log("새 창 실패: " + ex.Message);
            }
            finally
            {
                deferral.Complete();
            }
        }

        void OnNavigationCompleted(object sender, CoreWebView2NavigationCompletedEventArgs e)
        {
            Uri url = Web.Source;
            if (!e.IsSuccess)
            {
                App.Log("불러오기 실패: " + App.Brief(url) + " (" + e.WebErrorStatus + ")");
                return;
            }
            App.Log("열림: " + App.Brief(url));
            UpdateNavButtons();
            // 다음에 앱을 열면 보던 강의실 페이지에서 시작한다(로그인 화면은 빼고).
            if (isMain && url != null && url.Scheme == "https" && App.IsKmoocHost(url.Host)
                && url.AbsolutePath.ToLowerInvariant().IndexOf("login", StringComparison.Ordinal) < 0)
            {
                App.LastUrl = url.AbsoluteUri;
                App.SaveSettings();
            }
        }

        // ---- 자동 넘김 스크립트가 보내는 소식 ----
        void OnWebMessage(object sender, CoreWebView2WebMessageReceivedEventArgs e)
        {
            string message;
            try { message = e.TryGetWebMessageAsString(); } catch (Exception) { return; }
            if (message == null || !message.StartsWith("kmoocAutoNext|", StringComparison.Ordinal)) { return; }
            Uri source = App.ParseUri(e.Source);
            if (!App.IsSiteUrl(source)) { return; }

            string[] parts = message.Split(new[] { '|' }, 3);
            string type = parts.Length > 1 ? parts[1] : "";
            string detail = parts.Length > 2 ? parts[2] : "";
            string where = "[영상 " + App.Brief(source) + "] ";

            switch (type)
            {
                case "ready":
                    App.Log(where + "뷰어 준비");
                    break;
                case "error":
                    App.Log(where + "스크립트 오류: " + detail);
                    break;
                case "ended":
                    App.Log(where + "영상 끝");
                    break;
                case "countdown":
                    App.Log(where + "다음 영상 찾음(" + (detail == "button" ? "버튼" : "주소") + ")");
                    break;
                case "go":
                    autoArrivedAt = DateTime.Now;
                    if (detail == "button") { App.Log(where + "다음 영상보기 버튼 누름"); }
                    else if (detail == "site") { App.Log(where + "사이트가 스스로 다음 영상으로 넘어감"); }
                    else { App.Log(where + "다음 영상 주소로 이동"); }
                    break;
                case "playing":
                    App.Log(where + "재생 중");
                    break;
                case "blocked":
                    App.Log(where + "자동 재생이 막힘");
                    break;
                case "notfound":
                    App.Log(where + "다음 영상 없음");
                    break;
                case "enabled":
                    App.SetAutoNext(detail == "1");
                    break;
            }
        }

        // 켬/끔이 바뀌면: 체크 상자, 앞으로 열릴 페이지에 넣을 스크립트, 지금 열린 페이지를 모두 맞춘다.
        public async void ApplyAutoNext()
        {
            try
            {
                if (autoCheck != null && autoCheck.Checked != App.AutoNext)
                {
                    syncing = true;
                    autoCheck.Checked = App.AutoNext;
                    syncing = false;
                }
                if (Core == null) { return; }
                if (scriptId != null) { Core.RemoveScriptToExecuteOnDocumentCreated(scriptId); }
                scriptId = await Core.AddScriptToExecuteOnDocumentCreatedAsync(App.BuildScript());
                if (App.IsSiteUrl(Web.Source)) { await Core.ExecuteScriptAsync(App.EnabledScript()); }
            }
            catch (Exception) { syncing = false; }
        }

        // ---- 페이지가 띄우는 창 (alert, confirm, prompt) ----
        void OnScriptDialog(object sender, CoreWebView2ScriptDialogOpeningEventArgs e)
        {
            CoreWebView2Deferral deferral = e.GetDeferral();
            BeginInvoke(new Action(() =>
            {
                try
                {
                    switch (e.Kind)
                    {
                        case CoreWebView2ScriptDialogKind.Alert:
                            MessageBox.Show(this, e.Message, Text);
                            e.Accept();
                            break;
                        case CoreWebView2ScriptDialogKind.Confirm:
                            // 자동으로 넘어온 영상에서 "이어서 보시겠습니까?"가 뜨면, 자리에 없어도 멈추지 않게
                            // 잠시 기다렸다가 "확인"을 대신 누른다. 직접 연 영상에서는 대신 누르지 않는다.
                            bool auto = App.AutoNext && App.IsViewerUrl(Web.Source)
                                && (DateTime.Now - autoArrivedAt).TotalSeconds < 60;
                            if (auto) { App.Log("이어 보기 확인 창: " + App.ResumeAutoAcceptSeconds + "초 뒤 자동으로 확인"); }
                            if (ConfirmDialog.Ask(this, Text, e.Message, auto ? App.ResumeAutoAcceptSeconds : 0)) { e.Accept(); }
                            break;
                        case CoreWebView2ScriptDialogKind.Prompt:
                            string answer = PromptDialog.Ask(this, Text, e.Message, e.DefaultText);
                            if (answer != null)
                            {
                                e.ResultText = answer;
                                e.Accept();
                            }
                            break;
                        default:
                            // 페이지를 떠날 때 묻는 창: 그대로 떠나게 둔다.
                            e.Accept();
                            break;
                    }
                }
                catch (Exception ex)
                {
                    App.Log("창 표시 실패: " + ex.Message);
                }
                finally
                {
                    deferral.Complete();
                }
            }));
        }

        // ---- 닫기 ----
        // 영상 창은 사이트의 닫기 버튼을 거쳐 닫는다. 그래야 일시정지와 "페이지를 떠남" 기록이
        // 브라우저에서 닫을 때와 같이 남는다.
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (!reallyClose && e.CloseReason == CloseReason.UserClosing)
            {
                if (!isMain && Core != null && App.IsViewerUrl(Web.Source))
                {
                    e.Cancel = true;
                    if (!closingViaSite)
                    {
                        closingViaSite = true;
                        App.Log("영상 창 닫기: " + App.Brief(Web.Source));
                        Core.ExecuteScriptAsync(
                            "(function(){var b=document.querySelector('#viewer .vod-header .btn-close');if(b){b.click();}})();");
                        CloseLater(1500);
                    }
                    return;
                }
                if (isMain && HasOpenViewer())
                {
                    // 영상 창이 열린 채 앱을 끝내면, 영상 창부터 닫고 나서 끝낸다.
                    e.Cancel = true;
                    if (!closingViaSite)
                    {
                        closingViaSite = true;
                        foreach (BrowserForm form in App.Forms.ToArray())
                        {
                            if (form != this) { form.Close(); }
                        }
                        CloseLater(2200);
                    }
                    return;
                }
            }
            base.OnFormClosing(e);
        }

        bool HasOpenViewer()
        {
            foreach (BrowserForm form in App.Forms)
            {
                if (form != this && form.Core != null && App.IsViewerUrl(form.Web.Source)) { return true; }
            }
            return false;
        }

        void CloseLater(int milliseconds)
        {
            var timer = new Timer { Interval = milliseconds };
            timer.Tick += (s, e) =>
            {
                timer.Stop();
                timer.Dispose();
                reallyClose = true;
                if (!IsDisposed) { Close(); }
            };
            timer.Start();
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            App.Forms.Remove(this);
            if (!isMain) { App.Log("창 닫힘: " + App.Brief(Web.Source)); }
            base.OnFormClosed(e);
            Web.Dispose();
        }
    }

    // ---- 확인 창. seconds가 0보다 크면 그만큼 기다렸다가 스스로 "확인"을 누른다. ----
    static class ConfirmDialog
    {
        public static bool Ask(IWin32Window owner, string title, string message, int seconds)
        {
            using (var form = new Form())
            {
                form.Text = title;
                form.Font = SystemFonts.MessageBoxFont;
                form.FormBorderStyle = FormBorderStyle.FixedDialog;
                form.StartPosition = FormStartPosition.CenterParent;
                form.MinimizeBox = false;
                form.MaximizeBox = false;
                form.ShowInTaskbar = false;
                form.AutoSize = true;
                form.AutoSizeMode = AutoSizeMode.GrowAndShrink;
                form.Padding = new Padding(16);

                var layout = new TableLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, ColumnCount = 1, Dock = DockStyle.Fill };
                var text = new Label { Text = message, AutoSize = true, MaximumSize = new Size(460, 0), Margin = new Padding(0, 0, 0, 8) };
                var note = new Label { AutoSize = true, ForeColor = SystemColors.GrayText, Margin = new Padding(0, 0, 0, 12), Visible = seconds > 0 };
                var buttons = new FlowLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, FlowDirection = FlowDirection.RightToLeft, Dock = DockStyle.Fill };
                var cancel = new Button { Text = "취소", DialogResult = DialogResult.Cancel, AutoSize = true };
                var ok = new Button { Text = "확인", DialogResult = DialogResult.OK, AutoSize = true };
                buttons.Controls.Add(cancel);
                buttons.Controls.Add(ok);
                layout.Controls.Add(text);
                layout.Controls.Add(note);
                layout.Controls.Add(buttons);
                form.Controls.Add(layout);
                form.AcceptButton = ok;
                form.CancelButton = cancel;

                Timer timer = null;
                if (seconds > 0)
                {
                    int left = seconds;
                    note.Text = left + "초 뒤 자동으로 \"확인\"을 누릅니다.";
                    timer = new Timer { Interval = 1000 };
                    timer.Tick += (s, e) =>
                    {
                        left -= 1;
                        if (left <= 0)
                        {
                            timer.Stop();
                            form.DialogResult = DialogResult.OK;
                        }
                        else
                        {
                            note.Text = left + "초 뒤 자동으로 \"확인\"을 누릅니다.";
                        }
                    };
                    timer.Start();
                }

                DialogResult result = form.ShowDialog(owner);
                if (timer != null)
                {
                    timer.Stop();
                    timer.Dispose();
                }
                return result == DialogResult.OK;
            }
        }
    }

    // ---- 글을 입력받는 창 (페이지의 prompt) ----
    static class PromptDialog
    {
        public static string Ask(IWin32Window owner, string title, string message, string defaultText)
        {
            using (var form = new Form())
            {
                form.Text = title;
                form.Font = SystemFonts.MessageBoxFont;
                form.FormBorderStyle = FormBorderStyle.FixedDialog;
                form.StartPosition = FormStartPosition.CenterParent;
                form.MinimizeBox = false;
                form.MaximizeBox = false;
                form.ShowInTaskbar = false;
                form.AutoSize = true;
                form.AutoSizeMode = AutoSizeMode.GrowAndShrink;
                form.Padding = new Padding(16);

                var layout = new TableLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, ColumnCount = 1, Dock = DockStyle.Fill };
                var text = new Label { Text = message, AutoSize = true, MaximumSize = new Size(460, 0), Margin = new Padding(0, 0, 0, 8) };
                var input = new TextBox { Text = defaultText ?? "", Width = 420, Margin = new Padding(0, 0, 0, 12) };
                var buttons = new FlowLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, FlowDirection = FlowDirection.RightToLeft, Dock = DockStyle.Fill };
                var cancel = new Button { Text = "취소", DialogResult = DialogResult.Cancel, AutoSize = true };
                var ok = new Button { Text = "확인", DialogResult = DialogResult.OK, AutoSize = true };
                buttons.Controls.Add(cancel);
                buttons.Controls.Add(ok);
                layout.Controls.Add(text);
                layout.Controls.Add(input);
                layout.Controls.Add(buttons);
                form.Controls.Add(layout);
                form.AcceptButton = ok;
                form.CancelButton = cancel;

                return form.ShowDialog(owner) == DialogResult.OK ? input.Text : null;
            }
        }
    }

    static class Program
    {
        // 설치·제거 프로그램이 "앱이 켜져 있다"를 알아보는 표시다(installer/KMOOCAutoNext.iss의 AppMutex).
        static System.Threading.Mutex runningMark;

        [STAThread]
        static void Main()
        {
            try { runningMark = new System.Threading.Mutex(false, "KMOOCAutoNext.Running"); } catch (Exception) { }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            App.Init();
            Application.ThreadException += (s, e) => App.Log("오류: " + e.Exception.Message);
            App.Log("앱 시작");
            Application.Run(new BrowserForm(true, null));
            App.Log("앱 종료");
            GC.KeepAlive(runningMark);
        }
    }
}
