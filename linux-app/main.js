// K-MOOC 자동재생 (Linux)
//
// lms.kmooc.kr 강의 영상이 끝나면 다음 영상으로 넘어가 재생하는 전용 창이다.
// 영상을 건너뛰거나 진도를 바꾸지 않는다. 사이트가 띄우는 "다음 영상보기" 버튼을 대신 누를 뿐이다.
//
// 화면은 Electron(크롬과 같은 엔진)으로 그린다. 자동 넘김 스크립트는 Mac 앱과 같은 파일
// (mac-app/Resources/autonext.js)을 쓴다.
'use strict';

const { app, BrowserWindow, Menu, dialog, ipcMain, session, shell } = require('electron');
const fs = require('fs');
const path = require('path');

const TITLE = 'K-MOOC 자동재생';
const HOME = 'https://lms.kmooc.kr/';
const SITE_HOST = 'lms.kmooc.kr';
const VIEWER_PATH = '/mod/vod/';
const COUNTDOWN_SECONDS = 5;
const RESUME_AUTO_ACCEPT_SECONDS = 10;
const ISOLATED_WORLD = 999;   // Electron이 preload를 돌리는 격리된 세계

// 시험할 때만 쓴다. "127.0.0.1:포트" 꼴이며, 이 주소의 흉내 서버를 K-MOOC처럼 다룬다.
const TEST_HOST = process.env.KMOOC_AUTONEXT_TEST_HOST || '';
// 시험할 때만: 창을 앞으로 가져오지 않고, 전체 화면 전환도 하지 않는다.
const QUIET = TEST_HOST !== '' && process.env.KMOOC_AUTONEXT_QUIET === '1';

// 시험할 때는 따로 둔 폴더를 써서 실제 로그인 정보와 설정을 건드리지 않는다.
app.setPath('userData', path.join(app.getPath('appData'), TEST_HOST ? 'kmooc-autonext-test' : 'kmooc-autonext'));
// 누르지 않아도 다음 영상이 소리와 함께 재생되게 한다.
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required');

// ---- 기록 파일 ----
const logFile = process.env.KMOOC_AUTONEXT_LOG || path.join(app.getPath('userData'), 'app.log');

function log(text) {
  const d = new Date();
  const two = (n) => String(n).padStart(2, '0');
  const stamp = `${d.getFullYear()}-${two(d.getMonth() + 1)}-${two(d.getDate())} ` +
    `${two(d.getHours())}:${two(d.getMinutes())}:${two(d.getSeconds())}`;
  try { fs.appendFileSync(logFile, `${stamp} ${text}\n`); } catch (e) { /* 무시 */ }
}

function startLog() {
  try {
    fs.mkdirSync(path.dirname(logFile), { recursive: true });
    if (fs.existsSync(logFile) && fs.statSync(logFile).size > 1000000) { fs.unlinkSync(logFile); }
  } catch (e) { /* 무시 */ }
  log('앱 시작');
}

// ---- 주소 ----
function parse(url) {
  try { return new URL(url); } catch (e) { return null; }
}

/** 기록에 남길 짧은 주소. 쿼리는 숫자 id만 남긴다. */
function brief(url) {
  const u = parse(url);
  if (!u) { return '-'; }
  if (u.protocol !== 'http:' && u.protocol !== 'https:') { return u.protocol; }
  const id = u.searchParams.get('id');
  return u.host + u.pathname + (id && /^\d+$/.test(id) ? `?id=${id}` : '');
}

function isSite(url) {
  const u = parse(url);
  if (!u) { return false; }
  return (u.protocol === 'https:' && u.host === SITE_HOST) || (TEST_HOST !== '' && u.host === TEST_HOST);
}

function isViewer(url) {
  return isSite(url) && parse(url).pathname.startsWith(VIEWER_PATH);
}

function isKmooc(url) {
  const u = parse(url);
  return !!u && u.protocol === 'https:' && (u.hostname === 'kmooc.kr' || u.hostname.endsWith('.kmooc.kr'));
}

// ---- 설정 ----
const settingsFile = path.join(app.getPath('userData'), 'settings.json');
const settings = { autoNext: true, lastUrl: '' };

function loadSettings() {
  if (TEST_HOST) { return; }
  try {
    const saved = JSON.parse(fs.readFileSync(settingsFile, 'utf8'));
    if (typeof saved.autoNext === 'boolean') { settings.autoNext = saved.autoNext; }
    if (typeof saved.lastUrl === 'string') { settings.lastUrl = saved.lastUrl; }
  } catch (e) { /* 처음 실행 */ }
}

function saveSettings() {
  if (TEST_HOST) { return; }
  try { fs.writeFileSync(settingsFile, JSON.stringify(settings, null, 2)); } catch (e) { /* 무시 */ }
}

function startUrl() {
  if (TEST_HOST && process.env.KMOOC_AUTONEXT_START) { return process.env.KMOOC_AUTONEXT_START; }
  return isKmooc(settings.lastUrl) ? settings.lastUrl : HOME;
}

// ---- 자동 넘김 스크립트 ----
let scriptBody = '';

function loadScript() {
  const packed = path.join(process.resourcesPath, 'autonext.js');
  const source = path.join(__dirname, '..', 'mac-app', 'Resources', 'autonext.js');
  scriptBody = fs.readFileSync(app.isPackaged ? packed : source, 'utf8');
}

function buildScript() {
  const config = {
    hosts: TEST_HOST ? [SITE_HOST, TEST_HOST] : [SITE_HOST],
    countdown: COUNTDOWN_SECONDS,
    enabled: settings.autoNext
  };
  return `(function () { var __KMOOC_AUTONEXT_CONFIG__ = ${JSON.stringify(config)};\n${scriptBody}\n})();`;
}

function runInPage(contents, code) {
  return contents.executeJavaScriptInIsolatedWorld(ISOLATED_WORLD, [{ code }]).catch(() => null);
}

// ---- 창 ----
const arrivedAt = new Map();   // webContents id → 자동으로 다음 영상으로 넘어가기 시작한 때
const immersed = new Set();    // 큰 화면을 이어 가려고 앱이 전체 화면으로 바꾼 창
let mainWindow = null;
let quitting = false;
let openingConfirm = false;    // 확인 창을 만드는 중(사이트의 창과 구별한다)

const webPreferences = {
  preload: path.join(__dirname, 'preload.js'),
  contextIsolation: true,
  sandbox: true,
  nodeIntegration: false,
  backgroundThrottling: false   // 창이 가려져 있어도 타이머가 늦어지지 않게 한다
};

function windowOptions(width, height) {
  return {
    width, height, minWidth: 520, minHeight: 360, title: TITLE, show: !QUIET, webPreferences,
    icon: app.isPackaged ? undefined : path.join(__dirname, 'build-resources', 'icon.png')
  };
}

function openMainWindow() {
  mainWindow = new BrowserWindow(windowOptions(1280, 860));
  mainWindow.on('closed', () => { mainWindow = null; });
  mainWindow.loadURL(startUrl()).catch(() => { /* did-fail-load에서 알린다 */ });
}

/** 영상 창은 사이트의 닫기 버튼을 거쳐 닫는다. 일시정지와 "페이지를 떠남" 기록이 브라우저에서 닫을 때와 같이 남는다. */
function closeViaSite(win) {
  if (win.closingViaSite) { return; }
  win.closingViaSite = true;
  log(`영상 창 닫기: ${brief(win.webContents.getURL())}`);
  runInPage(win.webContents, "(function(){var b=document.querySelector('#viewer .vod-header .btn-close');if(b){b.click();}})();");
  setTimeout(() => {
    if (!win.isDestroyed()) { win.readyToClose = true; win.close(); }
  }, 1500);
}

function viewers() {
  return BrowserWindow.getAllWindows().filter((w) => !w.isDestroyed() && isViewer(w.webContents.getURL()));
}

app.on('browser-window-created', (event, win) => {
  if (openingConfirm) { return; }
  const contents = win.webContents;
  const id = contents.id;
  if (QUIET) { win.showInactive(); }

  // 사이트가 크기를 정해서 여는 창(영상 창 같은 팝업)에는 메뉴를 숨긴다. Alt를 누르면 나온다.
  if (mainWindow && win !== mainWindow) { win.setAutoHideMenuBar(true); win.setMenuBarVisibility(false); }

  contents.setWindowOpenHandler(({ url }) => {
    const u = parse(url);
    if (url && url !== 'about:blank' && (!u || !['http:', 'https:', 'blob:', 'data:'].includes(u.protocol))) {
      return { action: 'deny' };
    }
    log(`새 창: ${brief(url)}`);
    return { action: 'allow', overrideBrowserWindowOptions: { minWidth: 520, minHeight: 360, title: TITLE, show: !QUIET, webPreferences } };
  });

  contents.on('will-navigate', (e, url) => {
    const u = parse(url);
    if (u && (u.protocol === 'mailto:' || u.protocol === 'tel:')) { e.preventDefault(); shell.openExternal(url); }
  });

  contents.on('dom-ready', () => {
    if (isViewer(contents.getURL())) { runInPage(contents, buildScript()); }
  });

  contents.on('did-finish-load', () => {
    const url = contents.getURL();
    log(`열림: ${brief(url)}`);
    // 다음에 앱을 열면 보던 강의실 페이지에서 시작한다(로그인 화면은 빼고).
    if (win === mainWindow && isKmooc(url) && !parse(url).pathname.toLowerCase().includes('login')) {
      settings.lastUrl = url;
      saveSettings();
    }
  });

  contents.on('did-fail-load', (e, code, description, url, isMainFrame) => {
    if (!isMainFrame || code === -3) { return; }   // -3: 다른 이동으로 취소됨
    log(`불러오기 실패: ${brief(url)} (${description})`);
    if (win.isDestroyed()) { return; }
    dialog.showMessageBox(win, {
      type: 'warning', title: TITLE, message: '페이지를 열지 못했습니다.', detail: description,
      buttons: ['다시 시도', '닫기'], defaultId: 0, cancelId: 1, noLink: true
    }).then(({ response }) => {
      if (response === 0 && !win.isDestroyed()) { contents.loadURL(url).catch(() => { /* 다시 알린다 */ }); }
    });
  });

  contents.on('render-process-gone', (e, details) => {
    log(`페이지 프로세스 오류: ${details.reason}`);
    if (details.reason !== 'clean-exit' && !win.isDestroyed()) { contents.reload(); }
  });

  // 페이지가 "나가시겠습니까?"를 띄우려 하면 그대로 떠나게 둔다. 이 처리가 없으면 창이 닫히지 않는다.
  contents.on('will-prevent-unload', (e) => e.preventDefault());

  win.on('close', (e) => {
    if (win.readyToClose || quitting) { return; }
    if (isViewer(contents.getURL())) { e.preventDefault(); closeViaSite(win); return; }
    // 영상 창이 열린 채 강의실 창을 닫으면, 영상 창부터 닫고 나서 끝낸다.
    const open = win === mainWindow ? viewers() : [];
    if (open.length > 0) {
      e.preventDefault();
      open.forEach(closeViaSite);
      setTimeout(() => app.quit(), 2000);
    }
  });
  win.on('closed', () => { arrivedAt.delete(id); immersed.delete(id); });
});

// ---- 자동 넘김 켬/끔 ----
function setAutoNext(on) {
  settings.autoNext = on;
  saveSettings();
  const item = Menu.getApplicationMenu() && Menu.getApplicationMenu().getMenuItemById('auto-next');
  if (item) { item.checked = on; }
  viewers().forEach((w) => runInPage(w.webContents,
    `window.__kmoocAutoNextSetEnabled ? window.__kmoocAutoNextSetEnabled(${on}) : 0`));
  log(`자동 다음 영상: ${on ? '켬' : '끔'}`);
}

ipcMain.on('autonext', (event, json) => {
  const contents = event.sender;
  if (!event.senderFrame || event.senderFrame !== contents.mainFrame || !isViewer(event.senderFrame.url)) { return; }
  let message;
  try { message = JSON.parse(json); } catch (e) { return; }
  const win = BrowserWindow.fromWebContents(contents);
  switch (message.type) {
    case 'log':
      log(`[영상 ${brief(contents.getURL())}] ${String(message.text).slice(0, 300)}`);
      break;
    case 'go':
      arrivedAt.set(contents.id, Date.now());
      break;
    case 'setEnabled':
      setAutoNext(message.value !== false);
      break;
    case 'windowFullscreen':
      if (QUIET) { log('전체 화면 요청(시험 중이라 바꾸지 않음)'); break; }
      if (win && !win.isFullScreen()) { immersed.add(contents.id); win.setFullScreen(true); }
      break;
    case 'theaterOff':
      if (win && immersed.delete(contents.id)) { win.setFullScreen(false); }
      break;
    default:
      break;
  }
});

ipcMain.on('is-viewer', (event, url) => { event.returnValue = isViewer(url); });

// ---- 영상 창의 확인 창 ----
/** 확인 창을 띄운다. seconds가 0보다 크면 그만큼 기다렸다가 스스로 "확인"을 누른다. */
function askConfirm(parent, message, seconds) {
  return new Promise((resolve) => {
    openingConfirm = true;
    const box = new BrowserWindow({
      parent, modal: true, width: 460, height: 210, useContentSize: true, title: TITLE, show: false,
      resizable: false, minimizable: false, maximizable: false, fullscreenable: false,
      webPreferences: { sandbox: true, contextIsolation: true, nodeIntegration: false, backgroundThrottling: false }
    });
    openingConfirm = false;
    box.setMenuBarVisibility(false);

    let timer = null;
    let answered = false;
    const answer = (ok) => {
      if (answered) { return; }
      answered = true;
      clearInterval(timer);
      if (!box.isDestroyed()) { box.destroy(); }
      resolve(ok);
    };
    const setText = (id, text) => box.webContents
      .executeJavaScript(`document.getElementById(${JSON.stringify(id)}).textContent = ${JSON.stringify(text)}; 0`)
      .catch(() => null);
    const note = (n) => `${n}초 뒤 자동으로 "확인"을 누릅니다.`;

    box.on('closed', () => answer(false));
    box.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
    box.webContents.on('will-navigate', (e, url) => { e.preventDefault(); answer(url === 'https://confirm.invalid/ok'); });
    box.webContents.on('before-input-event', (e, input) => {
      if (input.type === 'keyDown' && input.key === 'Escape') { e.preventDefault(); answer(false); }
    });
    box.loadFile(path.join(__dirname, 'confirm.html')).then(() => {
      setText('message', message);
      if (seconds > 0) { setText('note', note(seconds)); }
      if (QUIET) { box.showInactive(); } else { box.show(); }
      box.webContents.executeJavaScript("document.getElementById('ok').focus()").catch(() => null);
    }).catch(() => answer(false));

    if (seconds > 0) {
      let left = seconds;
      timer = setInterval(() => {
        left -= 1;
        if (left > 0) { setText('note', note(left)); return; }
        log('이어 보기 확인 창: 자동으로 확인');
        answer(true);
      }, 1000);
    }
  });
}

// 페이지는 답(event.returnValue)이 올 때까지 멈춰 있다. 원래 confirm()과 같다.
ipcMain.on('confirm', async (event, message) => {
  const contents = event.sender;
  const win = BrowserWindow.fromWebContents(contents);
  if (!win || win.isDestroyed()) { event.returnValue = false; return; }
  const auto = settings.autoNext && Date.now() - (arrivedAt.get(contents.id) || 0) < 60000;
  arrivedAt.delete(contents.id);
  event.returnValue = await askConfirm(win, String(message), auto ? RESUME_AUTO_ACCEPT_SECONDS : 0);
});

// ---- 메뉴 ----
function focused() { return BrowserWindow.getFocusedWindow() || mainWindow; }

function buildMenu() {
  const nav = (fn) => () => { const w = focused(); if (w) { fn(w.webContents); } };
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    {
      label: '보기',
      submenu: [
        { label: '강의실 홈', accelerator: 'CmdOrCtrl+Shift+H', click: () => { if (mainWindow) { mainWindow.loadURL(HOME).catch(() => {}); mainWindow.focus(); } else { openMainWindow(); } } },
        { label: '뒤로', accelerator: 'Alt+Left', click: nav((c) => c.navigationHistory.goBack()) },
        { label: '앞으로', accelerator: 'Alt+Right', click: nav((c) => c.navigationHistory.goForward()) },
        { label: '새로 고침', accelerator: 'CmdOrCtrl+R', click: nav((c) => c.reload()) },
        { type: 'separator' },
        { label: '확대', role: 'zoomIn' },
        { label: '축소', role: 'zoomOut' },
        { label: '실제 크기', role: 'resetZoom' },
        { type: 'separator' },
        { label: '전체 화면', role: 'togglefullscreen' },
        { type: 'separator' },
        { label: '창 닫기', role: 'close' },
        { label: '끝내기', role: 'quit' }
      ]
    },
    {
      label: '편집',
      submenu: [
        { label: '실행 취소', role: 'undo' }, { label: '다시 실행', role: 'redo' }, { type: 'separator' },
        { label: '잘라내기', role: 'cut' }, { label: '복사', role: 'copy' }, { label: '붙여넣기', role: 'paste' },
        { label: '모두 선택', role: 'selectAll' }
      ]
    },
    {
      label: '자동 넘김',
      submenu: [
        { id: 'auto-next', label: '영상이 끝나면 자동으로 다음 영상 재생', type: 'checkbox', checked: settings.autoNext, accelerator: 'CmdOrCtrl+Shift+N', click: (item) => setAutoNext(item.checked) },
        { type: 'separator' },
        { label: '기록 파일 보기', click: () => shell.openPath(logFile) }
      ]
    }
  ]));
}

// ---- 시작과 끝 ----
if (!app.requestSingleInstanceLock()) {
  app.quit();
} else {
  app.on('second-instance', () => {
    if (!mainWindow) { openMainWindow(); return; }
    if (mainWindow.isMinimized()) { mainWindow.restore(); }
    mainWindow.focus();
  });

  app.on('before-quit', (e) => {
    if (quitting) { return; }
    const open = viewers();
    if (open.length === 0) { quitting = true; return; }
    e.preventDefault();
    open.forEach(closeViaSite);
    setTimeout(() => { quitting = true; app.quit(); }, 2000);
  });

  app.on('window-all-closed', () => app.quit());
  app.on('quit', () => log('앱 종료'));

  if (QUIET && app.dock) { app.dock.hide(); }
  app.whenReady().then(() => {
    startLog();
    loadSettings();
    loadScript();
    // 강의에 필요한 것만 허용한다. 카메라, 마이크, 위치, 알림 같은 요청은 거절한다.
    const allowed = new Set(['fullscreen', 'clipboard-sanitized-write', 'mediaKeySystem']);
    session.defaultSession.setPermissionRequestHandler((contents, permission, callback) => callback(allowed.has(permission)));
    buildMenu();
    openMainWindow();
  });
}
