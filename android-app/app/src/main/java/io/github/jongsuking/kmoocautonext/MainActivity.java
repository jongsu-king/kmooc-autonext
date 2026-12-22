package io.github.jongsuking.kmoocautonext;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.app.AlertDialog;
import android.app.DownloadManager;
import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.graphics.Insets;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.os.Message;
import android.os.SystemClock;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.CookieManager;
import android.webkit.JavascriptInterface;
import android.webkit.JsPromptResult;
import android.webkit.JsResult;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.URLUtil;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.PopupMenu;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URISyntaxException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * K-MOOC 자동재생 (안드로이드)
 *
 * lms.kmooc.kr 강의 영상이 끝나면 다음 영상으로 넘어가 재생하는 전용 앱이다.
 * 영상을 건너뛰거나 진도를 바꾸지 않는다. 사이트가 띄우는 "다음 영상보기" 버튼을 대신 누를 뿐이다.
 *
 * 화면은 안드로이드의 WebView로 그린다. 자동 넘김 스크립트는 Mac 앱과 같은 파일
 * (mac-app/Resources/autonext.js)을 쓴다.
 */
public final class MainActivity extends Activity {
    private static final String TITLE = "K-MOOC 자동재생";
    private static final String HOME = "https://lms.kmooc.kr/";
    private static final String SITE_HOST = "lms.kmooc.kr";
    private static final String VIEWER_PATH = "/mod/vod/";
    private static final int COUNTDOWN_SECONDS = 5;
    private static final int RESUME_AUTO_ACCEPT_SECONDS = 10;
    private static final long KEEP_AWAKE_MS = 60_000;
    private static final int REQUEST_FILE = 1;

    private final Handler handler = new Handler(Looper.getMainLooper());
    /** 열린 화면들. 맨 앞이 강의실이고, 사이트가 새로 연 창(영상 창, 로그인 창)이 그 위에 쌓인다. */
    private final List<Page> pages = new ArrayList<>();

    private AppLog log;
    private SharedPreferences prefs;
    private boolean autoNext = true;
    private String scriptBody = "";
    /** 시험할 때만 쓴다(디버그 빌드에서만). "127.0.0.1:포트" 꼴이며, 이 주소의 흉내 서버를 K-MOOC처럼 다룬다. */
    private String testHost = "";

    private FrameLayout root;
    private LinearLayout bar;
    private FrameLayout holder;
    private ProgressBar progress;
    private Button backButton;
    private TextView titleView;
    private Switch autoSwitch;
    private boolean syncingSwitch;

    private View customView;
    private WebChromeClient.CustomViewCallback customViewCallback;
    private ValueCallback<Uri[]> fileCallback;
    private long lastPlayingAt = -KEEP_AWAKE_MS;

    /** 화면 하나. */
    private static final class Page {
        final WebView web;
        final boolean isMain;
        /** 자동으로 다음 영상으로 넘어가기 시작한 때. 이어 보기 확인 창을 대신 누를지 정할 때 쓴다. */
        long arrivedAt = Long.MIN_VALUE;
        /** 전체 화면으로 보던 중 넘어와서 큰 화면을 이어 가는 중인지. */
        boolean immersive;
        boolean closing;
        boolean removed;

        Page(WebView web, boolean isMain) {
            this.web = web;
            this.isMain = isMain;
        }
    }

    // ---- 시작과 끝 ----

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        log = new AppLog(this);
        log.write("앱 시작");
        prefs = getSharedPreferences("settings", Context.MODE_PRIVATE);

        String startUrl = null;
        if (BuildConfig.DEBUG) {
            String host = getIntent().getStringExtra("test_host");
            if (host != null) {
                testHost = host;
                startUrl = getIntent().getStringExtra("start_url");
            }
        }
        autoNext = isTest() || prefs.getBoolean("autoNext", true);
        scriptBody = readAsset("autonext.js");

        buildLayout();
        Page main = addPage(true);
        main.web.loadUrl(startUrl != null ? startUrl : startUrl());
        handler.postDelayed(this::pump, 1000);
    }

    @Override
    protected void onStart() {
        super.onStart();
        for (Page p : pages) {
            p.web.onResume();
        }
    }

    @Override
    protected void onStop() {
        for (Page p : pages) {
            p.web.onPause();
        }
        CookieManager.getInstance().flush();
        super.onStop();
    }

    @Override
    protected void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        for (Page p : pages) {
            p.removed = true;
            p.web.destroy();
        }
        pages.clear();
        log.write("앱 종료");
        super.onDestroy();
    }

    @Override
    public void onConfigurationChanged(Configuration newConfig) {
        super.onConfigurationChanged(newConfig);
        updateChrome();
    }

    private boolean isTest() {
        return !testHost.isEmpty();
    }

    private String startUrl() {
        String last = prefs.getString("lastUrl", "");
        return isKmooc(last) ? last : HOME;
    }

    private String readAsset(String name) {
        try (InputStream in = getAssets().open(name)) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[8192];
            int n;
            while ((n = in.read(buffer)) > 0) {
                out.write(buffer, 0, n);
            }
            return new String(out.toByteArray(), StandardCharsets.UTF_8);
        } catch (IOException e) {
            log.write(name + "를 읽지 못함");
            return "";
        }
    }

    // ---- 주소 ----

    /** 기록에 남길 짧은 주소. 쿼리는 숫자 id만 남긴다. */
    private static String brief(String url) {
        if (url == null) {
            return "-";
        }
        Uri u = Uri.parse(url);
        String scheme = u.getScheme();
        if (!"http".equals(scheme) && !"https".equals(scheme)) {
            return scheme + ":";
        }
        String text = u.getAuthority() + u.getPath();
        String id = u.getQueryParameter("id");
        return id != null && id.matches("[0-9]+") ? text + "?id=" + id : text;
    }

    private boolean isSite(String url) {
        if (url == null) {
            return false;
        }
        Uri u = Uri.parse(url);
        return ("https".equals(u.getScheme()) && SITE_HOST.equals(u.getAuthority()))
                || (isTest() && testHost.equals(u.getAuthority()));
    }

    private boolean isViewer(String url) {
        if (!isSite(url)) {
            return false;
        }
        String path = Uri.parse(url).getPath();
        return path != null && path.startsWith(VIEWER_PATH);
    }

    private static boolean isKmooc(String url) {
        if (url == null || url.isEmpty()) {
            return false;
        }
        Uri u = Uri.parse(url);
        String host = u.getHost();
        return "https".equals(u.getScheme()) && host != null
                && (host.equals("kmooc.kr") || host.endsWith(".kmooc.kr"));
    }

    // ---- 화면 배치 ----

    private int dp(float value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private Button barButton(String text, String description, View.OnClickListener onClick) {
        Button b = new Button(this, null, android.R.attr.borderlessButtonStyle);
        b.setText(text);
        b.setTextColor(Color.WHITE);
        b.setTextSize(20);
        b.setContentDescription(description);
        b.setMinWidth(dp(48));
        b.setMinimumWidth(dp(48));
        b.setPadding(0, 0, 0, 0);
        b.setOnClickListener(onClick);
        return b;
    }

    private void buildLayout() {
        root = new FrameLayout(this);
        root.setBackgroundColor(Color.rgb(20, 20, 28));

        LinearLayout content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);

        bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);

        backButton = barButton("←", "뒤로", v -> goBack());
        titleView = new TextView(this);
        titleView.setTextColor(Color.WHITE);
        titleView.setTextSize(15);
        titleView.setSingleLine(true);
        titleView.setEllipsize(TextUtils.TruncateAt.END);
        titleView.setText(TITLE);

        autoSwitch = new Switch(this);
        autoSwitch.setText("자동 넘김");
        autoSwitch.setTextColor(Color.WHITE);
        autoSwitch.setTextSize(13);
        autoSwitch.setSwitchPadding(dp(6));
        autoSwitch.setChecked(autoNext);
        autoSwitch.setOnCheckedChangeListener((v, on) -> {
            if (!syncingSwitch) {
                setAutoNext(on);
            }
        });

        Button more = barButton("⋮", "메뉴", this::showMenu);

        int barHeight = dp(48);
        bar.addView(backButton, new LinearLayout.LayoutParams(dp(48), barHeight));
        bar.addView(titleView, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        LinearLayout.LayoutParams switchParams =
                new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, barHeight);
        switchParams.leftMargin = dp(8);
        bar.addView(autoSwitch, switchParams);
        bar.addView(more, new LinearLayout.LayoutParams(dp(48), barHeight));

        progress = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        progress.setMax(100);
        progress.setVisibility(View.GONE);

        holder = new FrameLayout(this);
        holder.setBackgroundColor(Color.WHITE);

        content.addView(bar, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, barHeight));
        FrameLayout body = new FrameLayout(this);
        body.addView(holder, matchParent());
        body.addView(progress, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(3), Gravity.TOP));
        content.addView(body, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(content, matchParent());
        setContentView(root);

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            WindowManager.LayoutParams attrs = getWindow().getAttributes();
            attrs.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            getWindow().setAttributes(attrs);
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // 상태 막대, 내비게이션 막대, 카메라 구멍, 키보드를 피해서 그린다. 전체 화면에서는 끝까지 쓴다.
            getWindow().setDecorFitsSystemWindows(false);
            root.setOnApplyWindowInsetsListener((v, insets) -> {
                int types = isFullscreen()
                        ? WindowInsets.Type.ime()
                        : WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime();
                Insets i = insets.getInsets(types);
                v.setPadding(i.left, i.top, i.right, i.bottom);
                return WindowInsets.CONSUMED;
            });
        }
    }

    private static FrameLayout.LayoutParams matchParent() {
        return new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT);
    }

    private Page top() {
        return pages.isEmpty() ? null : pages.get(pages.size() - 1);
    }

    /** 영상 창은 가로로 눕히거나 큰 화면을 이어 갈 때 위쪽 막대와 시스템 막대를 숨긴다. */
    private boolean isFullscreen() {
        if (customView != null) {
            return true;
        }
        Page p = top();
        boolean landscape = getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE;
        return p != null && !p.isMain && isViewer(p.web.getUrl()) && (p.immersive || landscape);
    }

    private void updateChrome() {
        Page p = top();
        if (p == null) {
            return;
        }
        boolean full = isFullscreen();
        bar.setVisibility(full ? View.GONE : View.VISIBLE);
        backButton.setText(p.isMain ? "←" : "✕");
        backButton.setContentDescription(p.isMain ? "뒤로" : "닫기");
        String title = p.web.getTitle();
        titleView.setText(title == null || title.isEmpty() || title.startsWith("http") ? TITLE : title);

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            WindowInsetsController c = getWindow().getInsetsController();
            if (c != null) {
                c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
                if (full) {
                    c.hide(WindowInsets.Type.systemBars());
                } else {
                    c.show(WindowInsets.Type.systemBars());
                }
            }
            root.requestApplyInsets();
        } else {
            legacySystemBars(full);
        }
    }

    @SuppressWarnings("deprecation")
    private void legacySystemBars(boolean hide) {
        getWindow().getDecorView().setSystemUiVisibility(hide
                ? View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                : View.SYSTEM_UI_FLAG_VISIBLE);
    }

    private void showMenu(View anchor) {
        PopupMenu menu = new PopupMenu(this, anchor);
        menu.getMenu().add("강의실 홈").setOnMenuItemClickListener(i -> {
            while (pages.size() > 1) {
                removePage(top());
            }
            pages.get(0).web.loadUrl(HOME);
            return true;
        });
        menu.getMenu().add("새로 고침").setOnMenuItemClickListener(i -> {
            top().web.reload();
            return true;
        });
        menu.getMenu().add("앞으로").setOnMenuItemClickListener(i -> {
            top().web.goForward();
            return true;
        });
        menu.getMenu().add("기록 보기").setOnMenuItemClickListener(i -> {
            showLog();
            return true;
        });
        menu.show();
    }

    private void showLog() {
        String text = log.read();
        TextView view = new TextView(this);
        view.setText(text);
        view.setTextSize(12);
        view.setTextIsSelectable(true);
        view.setPadding(dp(16), dp(8), dp(16), dp(8));
        ScrollView scroll = new ScrollView(this);
        scroll.addView(view);
        new AlertDialog.Builder(this)
                .setTitle("기록")
                .setView(scroll)
                .setPositiveButton("닫기", null)
                .setNeutralButton("공유", (d, w) -> {
                    Intent send = new Intent(Intent.ACTION_SEND)
                            .setType("text/plain")
                            .putExtra(Intent.EXTRA_TEXT, text);
                    startActivity(Intent.createChooser(send, "기록 공유"));
                })
                .show();
        scroll.post(() -> scroll.fullScroll(View.FOCUS_DOWN));
    }

    // ---- 화면 열기와 닫기 ----

    @SuppressLint({"SetJavaScriptEnabled", "AddJavascriptInterface"})
    private Page addPage(boolean isMain) {
        WebView web = new WebView(this);
        Page page = new Page(web, isMain);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setJavaScriptCanOpenWindowsAutomatically(true);
        s.setSupportMultipleWindows(true);
        s.setMediaPlaybackRequiresUserGesture(false);   // 누르지 않아도 다음 영상이 소리와 함께 재생되게 한다
        s.setUseWideViewPort(true);
        s.setLoadWithOverviewMode(true);
        s.setBuiltInZoomControls(true);
        s.setDisplayZoomControls(false);
        CookieManager.getInstance().setAcceptThirdPartyCookies(web, true);

        web.addJavascriptInterface(new Host(page), "kmoocAutoNextHost");
        web.setWebViewClient(new Client(page));
        web.setWebChromeClient(new Chrome(page));
        web.setDownloadListener((url, userAgent, disposition, mime, length) ->
                download(page, url, userAgent, disposition, mime));

        pages.add(page);
        holder.addView(web, matchParent());
        updateChrome();
        return page;
    }

    /** 영상 창은 사이트의 닫기 버튼을 거쳐 닫는다(일시정지 기록이 남게). */
    private void requestClose(Page page) {
        if (!isViewer(page.web.getUrl())) {
            removePage(page);
            return;
        }
        if (page.closing) {
            return;
        }
        page.closing = true;
        log.write("영상 창 닫기: " + brief(page.web.getUrl()));
        page.web.evaluateJavascript(
                "(function(){var b=document.querySelector('#viewer .vod-header .btn-close');if(b){b.click();}})();", null);
        handler.postDelayed(() -> removePage(page), 1200);
    }

    private void removePage(Page page) {
        if (page.isMain || page.removed) {
            return;
        }
        page.removed = true;
        pages.remove(page);
        if (customView != null) {
            hideCustomView();
        }
        log.write("창 닫힘: " + brief(page.web.getUrl()));
        page.web.setVisibility(View.GONE);
        // 빈 페이지로 보내서 "페이지를 떠남" 처리(beforeunload)가 돌게 한다. 사이트는 여기서 종료 기록을 보내고
        // 강의실 화면을 새로 고친다. 기록이 나갈 틈을 준 뒤 없앤다.
        page.web.loadUrl("about:blank");
        handler.postDelayed(() -> {
            holder.removeView(page.web);
            page.web.destroy();
        }, 1500);
        updateChrome();
    }

    private void goBack() {
        Page p = top();
        if (p == null) {
            finish();
        } else if (customView != null) {
            hideCustomView();
        } else if (p.immersive) {
            p.web.evaluateJavascript(
                    "(function(){var b=document.getElementById('kmooc-autonext-theater-exit');if(b){b.click();}})();", null);
            p.immersive = false;
            updateChrome();
        } else if (isViewer(p.web.getUrl())) {
            requestClose(p);
        } else if (p.web.canGoBack()) {
            p.web.goBack();
        } else if (!p.isMain) {
            removePage(p);
        } else {
            moveTaskToBack(true);
        }
    }

    @Override
    @SuppressLint("GestureBackNavigation")
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        goBack();
    }

    private void hideCustomView() {
        if (customView == null) {
            return;
        }
        root.removeView(customView);
        customView = null;
        if (customViewCallback != null) {
            customViewCallback.onCustomViewHidden();
            customViewCallback = null;
        }
        updateChrome();
    }

    // ---- 자동 넘김 ----

    private String buildScript() {
        JSONObject config = new JSONObject();
        try {
            JSONArray hosts = new JSONArray().put(SITE_HOST);
            if (isTest()) {
                hosts.put(testHost);
            }
            config.put("hosts", hosts);
            config.put("countdown", COUNTDOWN_SECONDS);
            config.put("enabled", autoNext);
            config.put("touch", true);
        } catch (JSONException e) {
            throw new IllegalStateException(e);
        }
        return "(function(){var __KMOOC_AUTONEXT_CONFIG__=" + config + ";\n" + scriptBody + "\n})();";
    }

    /** 1초마다: 영상 창에 스크립트가 없으면 넣고, 있으면 한 걸음 진행시킨다. */
    private void pump() {
        for (Page p : pages) {
            if (!isViewer(p.web.getUrl())) {
                continue;
            }
            p.web.evaluateJavascript(
                    "window.__kmoocAutoNextPump?window.__kmoocAutoNextPump():(document.readyState==='loading'?0:-1)",
                    value -> {
                        if ("-1".equals(value)) {
                            inject(p);
                        } else if ("2".equals(value)) {
                            lastPlayingAt = SystemClock.elapsedRealtime();
                        }
                    });
        }
        // 재생 중이거나 방금(1분 안에) 재생이 끝났으면 화면이 저절로 꺼지지 않게 한다.
        // 화면이 꺼지면 앱이 멈춰서 다음 영상으로 넘어가지 못한다.
        Page t = top();
        boolean awake = t != null && isViewer(t.web.getUrl())
                && SystemClock.elapsedRealtime() - lastPlayingAt < KEEP_AWAKE_MS;
        if (awake) {
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        } else {
            getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        }
        handler.postDelayed(this::pump, 1000);
    }

    /** 이미 들어가 있으면 스크립트가 스스로 건너뛴다. */
    private void inject(Page page) {
        if (!page.removed && isViewer(page.web.getUrl())) {
            page.web.evaluateJavascript(buildScript(), null);
        }
    }

    private void setAutoNext(boolean on) {
        autoNext = on;
        if (!isTest()) {
            prefs.edit().putBoolean("autoNext", on).apply();
        }
        syncingSwitch = true;
        autoSwitch.setChecked(on);
        syncingSwitch = false;
        for (Page p : pages) {
            if (isViewer(p.web.getUrl())) {
                p.web.evaluateJavascript(
                        "window.__kmoocAutoNextSetEnabled?window.__kmoocAutoNextSetEnabled(" + on + "):0", null);
            }
        }
        log.write("자동 다음 영상: " + (on ? "켬" : "끔"));
    }

    /** 자동 넘김 스크립트가 보내는 소식을 받는 곳. 다른 페이지에서도 보이므로 영상 창에서 온 것만 받는다. */
    private final class Host {
        private final Page page;

        Host(Page page) {
            this.page = page;
        }

        @JavascriptInterface
        public void post(String json) {
            runOnUiThread(() -> onHostMessage(page, json));
        }
    }

    private void onHostMessage(Page page, String json) {
        if (page.removed || !isViewer(page.web.getUrl())) {
            return;
        }
        JSONObject message;
        try {
            message = new JSONObject(json);
        } catch (JSONException e) {
            return;
        }
        switch (message.optString("type")) {
            case "log":
                String text = message.optString("text");
                log.write("[영상 " + brief(page.web.getUrl()) + "] " + text.substring(0, Math.min(300, text.length())));
                break;
            case "go":
                page.arrivedAt = SystemClock.elapsedRealtime();
                break;
            case "setEnabled":
                setAutoNext(message.optBoolean("value", true));
                break;
            case "windowFullscreen":
                page.immersive = true;
                updateChrome();
                break;
            case "theaterOff":
                page.immersive = false;
                updateChrome();
                break;
            default:
                break;
        }
    }

    // ---- 페이지 이동 ----

    private final class Client extends WebViewClient {
        private final Page page;

        Client(Page page) {
            this.page = page;
        }

        @Override
        public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
            Uri uri = request.getUrl();
            String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
            switch (scheme) {
                case "https":
                case "about":
                case "blob":
                case "data":
                case "javascript":
                    return false;
                case "http":
                    if (isSite(uri.toString()) || !request.isForMainFrame()) {
                        return false;
                    }
                    openOutside(new Intent(Intent.ACTION_VIEW, uri), null);
                    return true;
                case "intent":
                    // 카카오톡 앱으로 로그인하기 같은 주소. 웹에서 열어도 되는 화면만 열리게 제한한다.
                    try {
                        Intent intent = Intent.parseUri(uri.toString(), Intent.URI_INTENT_SCHEME);
                        intent.addCategory(Intent.CATEGORY_BROWSABLE);
                        intent.setComponent(null);
                        intent.setSelector(null);
                        String fallback = intent.getStringExtra("browser_fallback_url");
                        openOutside(intent, fallback != null && fallback.startsWith("https://") ? fallback : null);
                    } catch (URISyntaxException e) {
                        log.write("열 수 없는 주소");
                    }
                    return true;
                default:
                    openOutside(new Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE), null);
                    return true;
            }
        }

        private void openOutside(Intent intent, String fallback) {
            try {
                startActivity(intent);
            } catch (ActivityNotFoundException | SecurityException e) {
                if (fallback != null) {
                    page.web.loadUrl(fallback);
                } else {
                    Toast.makeText(MainActivity.this, "이 주소를 열 수 있는 앱이 없습니다.", Toast.LENGTH_LONG).show();
                }
            }
        }

        @Override
        public void onPageStarted(WebView view, String url, Bitmap favicon) {
            if (!page.removed) {
                updateChrome();
            }
        }

        @Override
        public void onPageFinished(WebView view, String url) {
            if (page.removed) {
                return;
            }
            log.write("열림: " + brief(url));
            // 다음에 앱을 열면 보던 강의실 페이지에서 시작한다(로그인 화면은 빼고).
            if (page.isMain && isKmooc(url)) {
                String path = Uri.parse(url).getPath();
                if (path == null || !path.toLowerCase(Locale.ROOT).contains("login")) {
                    prefs.edit().putString("lastUrl", url).apply();
                }
            }
            inject(page);
            updateChrome();
        }

        @Override
        public void onReceivedError(WebView view, WebResourceRequest request, WebResourceError error) {
            if (!request.isForMainFrame() || page.removed || isFinishing()) {
                return;
            }
            String url = request.getUrl().toString();
            log.write("불러오기 실패: " + brief(url) + " (" + error.getDescription() + ")");
            new AlertDialog.Builder(MainActivity.this)
                    .setTitle("페이지를 열지 못했습니다")
                    .setMessage(error.getDescription())
                    .setPositiveButton("다시 시도", (d, w) -> page.web.loadUrl(url))
                    .setNegativeButton("닫기", null)
                    .show();
        }

        @Override
        public boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail) {
            log.write("페이지 프로세스가 끝나서 다시 불러옴");
            // 화면들은 프로세스 하나를 같이 쓰므로 모두 없애고 강의실부터 다시 연다.
            if (customView != null) {
                hideCustomView();
            }
            for (Page p : pages) {
                p.removed = true;
                holder.removeView(p.web);
                p.web.destroy();
            }
            pages.clear();
            if (!isFinishing()) {
                addPage(true).web.loadUrl(startUrl());
            }
            return true;
        }
    }

    // ---- 페이지가 띄우는 창, 새 창, 전체 화면 ----

    private final class Chrome extends WebChromeClient {
        private final Page page;

        Chrome(Page page) {
            this.page = page;
        }

        /** 영상 그림이 뜨기 전에 WebView가 크게 그리는 회색 재생 그림을 없앤다. */
        @Override
        public Bitmap getDefaultVideoPoster() {
            return Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888);
        }

        @Override
        public void onProgressChanged(WebView view, int value) {
            if (page == top()) {
                progress.setProgress(value);
                progress.setVisibility(value < 100 ? View.VISIBLE : View.GONE);
            }
        }

        @Override
        public void onReceivedTitle(WebView view, String title) {
            if (page == top()) {
                updateChrome();
            }
        }

        @Override
        public boolean onCreateWindow(WebView view, boolean isDialog, boolean isUserGesture, Message resultMsg) {
            Page child = addPage(false);
            log.write("새 창");
            ((WebView.WebViewTransport) resultMsg.obj).setWebView(child.web);
            resultMsg.sendToTarget();
            return true;
        }

        @Override
        public void onCloseWindow(WebView window) {
            removePage(page);
        }

        @Override
        public void onShowCustomView(View view, CustomViewCallback callback) {
            if (customView != null) {
                callback.onCustomViewHidden();
                return;
            }
            customView = view;
            customViewCallback = callback;
            view.setBackgroundColor(Color.BLACK);
            root.addView(view, matchParent());
            updateChrome();
        }

        @Override
        public void onHideCustomView() {
            hideCustomView();
        }

        @Override
        public boolean onJsAlert(WebView view, String url, String message, JsResult result) {
            if (isFinishing()) {
                result.cancel();
                return true;
            }
            new AlertDialog.Builder(MainActivity.this)
                    .setMessage(message)
                    .setPositiveButton("확인", null)
                    .setOnDismissListener(d -> result.confirm())
                    .show();
            return true;
        }

        @Override
        public boolean onJsConfirm(WebView view, String url, String message, JsResult result) {
            if (isFinishing()) {
                result.cancel();
                return true;
            }
            // 자동으로 넘어온 영상에서 "이어서 보시겠습니까?"가 뜨면, 자리에 없어도 멈추지 않게
            // 잠시 기다렸다가 "확인"을 대신 누른다. 직접 연 영상에서는 대신 누르지 않는다.
            boolean auto = autoNext && isViewer(url) && page.arrivedAt != Long.MIN_VALUE
                    && SystemClock.elapsedRealtime() - page.arrivedAt < 60_000;
            page.arrivedAt = Long.MIN_VALUE;
            askConfirm(message, auto ? RESUME_AUTO_ACCEPT_SECONDS : 0, result);
            return true;
        }

        @Override
        public boolean onJsPrompt(WebView view, String url, String message, String value, JsPromptResult result) {
            if (isFinishing()) {
                result.cancel();
                return true;
            }
            EditText input = new EditText(MainActivity.this);
            input.setText(value);
            new AlertDialog.Builder(MainActivity.this)
                    .setMessage(message)
                    .setView(input)
                    .setPositiveButton("확인", (d, w) -> result.confirm(input.getText().toString()))
                    .setNegativeButton("취소", (d, w) -> result.cancel())
                    .setOnCancelListener(d -> result.cancel())
                    .show();
            return true;
        }

        @Override
        public boolean onJsBeforeUnload(WebView view, String url, String message, JsResult result) {
            result.confirm();   // 페이지를 떠날 때 묻는 창: 그대로 떠나게 둔다.
            return true;
        }

        @Override
        @SuppressWarnings("deprecation")
        public boolean onShowFileChooser(WebView view, ValueCallback<Uri[]> callback, FileChooserParams params) {
            if (fileCallback != null) {
                fileCallback.onReceiveValue(null);
            }
            fileCallback = callback;
            Intent intent = params.createIntent();
            if (params.getMode() == FileChooserParams.MODE_OPEN_MULTIPLE) {
                intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
            }
            try {
                startActivityForResult(intent, REQUEST_FILE);
            } catch (ActivityNotFoundException e) {
                fileCallback = null;
                return false;
            }
            return true;
        }
    }

    /** 확인 창. seconds가 0보다 크면 그만큼 기다렸다가 스스로 "확인"을 누른다. */
    private void askConfirm(String message, int seconds, JsResult result) {
        AlertDialog dialog = new AlertDialog.Builder(this)
                .setMessage(confirmText(message, seconds))
                .setPositiveButton("확인", (d, w) -> result.confirm())
                .setNegativeButton("취소", (d, w) -> result.cancel())
                .setOnCancelListener(d -> result.cancel())
                .create();
        dialog.setCanceledOnTouchOutside(false);
        dialog.show();
        if (seconds <= 0) {
            return;
        }
        Runnable tick = new Runnable() {
            private int left = seconds;

            @Override
            public void run() {
                if (!dialog.isShowing()) {
                    return;
                }
                left -= 1;
                if (left > 0) {
                    dialog.setMessage(confirmText(message, left));
                    handler.postDelayed(this, 1000);
                } else {
                    log.write("이어 보기 확인 창: 자동으로 확인");
                    dialog.getButton(AlertDialog.BUTTON_POSITIVE).performClick();
                }
            }
        };
        handler.postDelayed(tick, 1000);
    }

    private static String confirmText(String message, int seconds) {
        return seconds > 0 ? message + "\n\n" + seconds + "초 뒤 자동으로 \"확인\"을 누릅니다." : message;
    }

    @Override
    @SuppressWarnings("deprecation")
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != REQUEST_FILE || fileCallback == null) {
            return;
        }
        Uri[] chosen = null;
        if (resultCode == RESULT_OK && data != null) {
            if (data.getClipData() != null) {
                chosen = new Uri[data.getClipData().getItemCount()];
                for (int i = 0; i < chosen.length; i++) {
                    chosen[i] = data.getClipData().getItemAt(i).getUri();
                }
            } else {
                chosen = WebChromeClient.FileChooserParams.parseResult(resultCode, data);
            }
        }
        fileCallback.onReceiveValue(chosen);
        fileCallback = null;
    }

    // ---- 내려받기 ----

    private void download(Page page, String url, String userAgent, String disposition, String mime) {
        // 내려받기만 하려고 열린 빈 창은 닫는다.
        if (!page.isMain && (page.web.getUrl() == null || page.web.getUrl().equals("about:blank"))) {
            removePage(page);
        }
        if (!url.startsWith("https://")) {
            Toast.makeText(this, "이 파일은 앱에서 내려받을 수 없습니다.", Toast.LENGTH_LONG).show();
            return;
        }
        String name = URLUtil.guessFileName(url, disposition, mime);
        DownloadManager.Request request = new DownloadManager.Request(Uri.parse(url))
                .setTitle(name)
                .setMimeType(mime)
                .addRequestHeader("User-Agent", userAgent)
                .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
        String cookie = CookieManager.getInstance().getCookie(url);
        if (cookie != null) {
            request.addRequestHeader("Cookie", cookie);
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            request.setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, name);
        } else {
            // 안드로이드 9 이하에서는 저장 권한을 묻지 않으려고 앱 전용 폴더에 받는다. 알림을 누르면 열린다.
            request.setDestinationInExternalFilesDir(this, Environment.DIRECTORY_DOWNLOADS, name);
        }
        getSystemService(DownloadManager.class).enqueue(request);
        Toast.makeText(this, "내려받는 중: " + name, Toast.LENGTH_SHORT).show();
        log.write("내려받기 시작");
    }
}
