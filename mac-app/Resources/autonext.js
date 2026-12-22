/* K-MOOC 자동 다음 영상 (전용 앱이 강의 뷰어 페이지에 넣는 스크립트)
 *
 * 영상을 건너뛰거나 진도를 바꾸지 않는다. 영상이 끝까지 재생된 뒤에만,
 * 사이트가 띄우는 "다음 영상보기" 버튼을 대신 누르고 다음 영상을 재생한다.
 *
 * 2026-11-30 실제 뷰어 페이지에서 확인한 구조:
 *   - 주소: https://lms.kmooc.kr/mod/vod/viewer.php?id=<번호>
 *   - 영상이 끝나면 플레이어(.video-js) 안에 #next-video-btn 이 붙는다.
 *     이 강좌는 자동 카운트다운이 꺼져 있어(nextplaydelay = 0) 사람이 눌러야 넘어간다.
 *   - 다음 영상 주소는 페이지 안 스크립트의 progress(...) 호출에도 들어 있다.
 *
 * Mac, iPhone/iPad, 안드로이드, Linux 전용 앱이 이 파일 하나를 같이 쓴다(Windows 앱은 content.js).
 * 앱마다 다른 점은 앞에 붙는 __KMOOC_AUTONEXT_CONFIG__ 로 받는다:
 *   hosts, countdown, enabled  공통
 *   touch: true                Esc 키가 없는 기기. 큰 화면을 끄는 버튼을 화면에 띄운다.
 *   inline: true               iPhone에서 영상이 시스템 전체 화면으로 넘어가지 않고 페이지 안에서 재생되게 한다.
 */
(function () {
  'use strict';

  var CFG = (typeof __KMOOC_AUTONEXT_CONFIG__ !== 'undefined' && __KMOOC_AUTONEXT_CONFIG__) || {};
  var HOSTS = CFG.hosts || ['lms.kmooc.kr'];

  if (HOSTS.indexOf(location.host) === -1) { return; }
  if (location.pathname.indexOf('/mod/vod/') === -1) { return; }
  if (window.top !== window) { return; }
  if (window.__kmoocAutoNext) { return; }
  window.__kmoocAutoNext = true;

  // ---- 설정 ----
  var COUNTDOWN_SEC = CFG.countdown || 5;   // 영상이 끝난 뒤 넘어가기까지 기다리는 시간(초)
  var ARRIVE_KEY = 'kmoocAutoNext.arrive';   // 자동으로 넘어온 직후 표시
  var THEATER_KEY = 'kmoocAutoNext.theater'; // 큰 화면을 이어 가라는 표시
  var FLAG_VALID_MS = 60 * 1000;
  var NEXT_BTN_ID = 'next-video-btn';
  var PLAY_TRIES = 4;

  // ---- 상태 ----
  var enabled = CFG.enabled !== false;
  // idle → waitButton → (fetching) → countdown → navigating → done
  var state = 'idle';
  var deadline = 0;
  var target = null;          // { button, url, how }
  var wentDirect = false;
  var root = null;            // .video-js
  var rootSearchUntil = Date.now() + 60000;
  var needPlay = false;
  var playAt = 0;
  var playTries = 0;
  var lastPump = Date.now();
  var lastShownSec = -1;

  // ---- 앱과 주고받기 ----
  // Mac, iOS 앱: WebKit의 메시지 통로(답이 돌아온다).
  // 안드로이드, Linux 앱: window.kmoocAutoNextHost.post(JSON 글). 답은 없고, 켬/끔은 설정으로 미리 받는다.
  var handler = null;
  try { handler = window.webkit.messageHandlers.autonext; } catch (e) { handler = null; }
  var host = window.kmoocAutoNextHost || null;

  function native(msg) {
    if (!handler) {
      try { if (host) { host.post(JSON.stringify(msg)); } } catch (e) { /* 무시 */ }
      return Promise.resolve(null);
    }
    try {
      return Promise.resolve(handler.postMessage(msg)).catch(function () { return null; });
    } catch (e) {
      return Promise.resolve(null);
    }
  }
  function log(text) { native({ type: 'log', text: String(text) }); }

  // ---- 표시(자동으로 넘어온 직후, 큰 화면 이어 가기) ----
  function setFlag(key) {
    try { sessionStorage.setItem(key, String(Date.now())); } catch (e) { /* 무시 */ }
  }
  function clearFlag(key) {
    try { sessionStorage.removeItem(key); } catch (e) { /* 무시 */ }
  }
  function takeFlag(key) {
    try {
      var v = sessionStorage.getItem(key);
      sessionStorage.removeItem(key);
      return !!v && (Date.now() - Number(v)) < FLAG_VALID_MS;
    } catch (e) { return false; }
  }

  var arrived = takeFlag(ARRIVE_KEY);
  var theaterWanted = takeFlag(THEATER_KEY);
  if (arrived) { native({ type: 'arrived' }); }

  native({ type: 'getEnabled' }).then(function (v) {
    if (typeof v === 'boolean') { enabled = v; }
  });

  // ---- 도우미 ----
  function currentId() {
    return new URLSearchParams(location.search).get('id');
  }

  function shortUrl(u) {
    try { var x = new URL(u, location.href); return x.pathname + '?id=' + x.searchParams.get('id'); }
    catch (e) { return '?'; }
  }

  function inPlayer(node) {
    return !!(node && node.closest && node.closest('.video-js'));
  }

  function findPlayer() {
    var roots = document.querySelectorAll('.video-js');
    for (var i = 0; i < roots.length; i++) {
      if (roots[i].querySelector('.vjs-tech, video')) { return roots[i]; }
    }
    return null;
  }

  function isPlaying(r) {
    var v = r.querySelector('video');
    if (v) { return !v.paused && !v.ended; }
    return r.classList.contains('vjs-playing');
  }

  function hasEnded(r) {
    var v = r.querySelector('video');
    return r.classList.contains('vjs-ended') || !!(v && v.ended);
  }

  function fullscreenEl() {
    return document.fullscreenElement || document.webkitFullscreenElement || null;
  }

  // iPhone의 시스템 영상 전체 화면은 fullscreenElement에 나타나지 않는다.
  function systemVideoFullscreen() {
    var v = root && root.querySelector('video');
    return !!(v && v.webkitDisplayingFullscreen);
  }

  // ---- 알림 ----
  var ui = null, toastMsg = null, toastBtn = null, toastTimer = null;

  function ensureUi() {
    if (!ui) {
      ui = document.createElement('div');
      ui.id = 'kmooc-autonext-toast';
      ui.style.cssText = [
        'position:fixed', 'top:64px', 'left:50%', 'transform:translateX(-50%)',
        'z-index:2147483647', 'display:none', 'align-items:center', 'gap:12px',
        'padding:10px 16px', 'border-radius:8px', 'background:rgba(20,20,28,.92)',
        'color:#fff', 'font-size:15px', 'line-height:1.4',
        'box-sizing:border-box', 'width:max-content', 'max-width:calc(100vw - 24px)',
        'box-shadow:0 4px 16px rgba(0,0,0,.35)',
        'font-family:-apple-system,BlinkMacSystemFont,"Apple SD Gothic Neo",sans-serif'
      ].join(';');
      toastMsg = document.createElement('span');
      toastBtn = document.createElement('button');
      toastBtn.type = 'button';
      toastBtn.style.cssText = [
        'border:1px solid rgba(255,255,255,.6)', 'background:transparent', 'color:#fff',
        'border-radius:6px', 'padding:4px 10px', 'font-size:14px', 'cursor:pointer',
        'white-space:nowrap', 'flex:none'
      ].join(';');
      ui.appendChild(toastMsg);
      ui.appendChild(toastBtn);
    }
    var parent = fullscreenEl() || document.body || document.documentElement;
    if (ui.parentNode !== parent) { parent.appendChild(ui); }
  }

  function showToast(text, opts) {
    opts = opts || {};
    ensureUi();
    clearTimeout(toastTimer);
    toastMsg.textContent = text;
    if (opts.button) {
      toastBtn.textContent = opts.button;
      toastBtn.onclick = opts.onClick || null;
      toastBtn.style.display = '';
    } else {
      toastBtn.style.display = 'none';
      toastBtn.onclick = null;
    }
    ui.style.display = 'flex';
    if (opts.timeout) { toastTimer = setTimeout(hideToast, opts.timeout); }
  }

  function hideToast() {
    clearTimeout(toastTimer);
    if (ui) { ui.style.display = 'none'; }
  }

  function onFullscreenChange() {
    if (ui && ui.style.display !== 'none') { ensureUi(); }
  }
  document.addEventListener('fullscreenchange', onFullscreenChange);
  document.addEventListener('webkitfullscreenchange', onFullscreenChange);

  // ---- 큰 화면 이어 가기 ----
  // 플레이어의 전체 화면은 페이지가 바뀌면 풀린다. 대신 창을 전체 화면으로 두고
  // 플레이어가 창을 꽉 채우게 해서, 다음 영상에서도 같은 크기로 이어 본다.
  var theaterStyle = null;
  var theaterExit = null;

  function isTheater() {
    return document.documentElement.classList.contains('kmooc-an-theater');
  }

  function setTheater(on) {
    if (on && !theaterStyle) {
      theaterStyle = document.createElement('style');
      theaterStyle.textContent =
        'html.kmooc-an-theater, html.kmooc-an-theater body { overflow: hidden !important; background: #000 !important; }' +
        'html.kmooc-an-theater .video-js {' +
        ' position: fixed !important; top: 0 !important; left: 0 !important;' +
        ' width: 100vw !important; height: 100vh !important; height: 100dvh !important;' +
        ' max-width: none !important; max-height: none !important;' +
        ' padding-top: 0 !important; margin: 0 !important; z-index: 2147483000 !important; }';
      (document.head || document.documentElement).appendChild(theaterStyle);
    }
    document.documentElement.classList.toggle('kmooc-an-theater', !!on);
    if (CFG.touch) { showTheaterExit(on); }
    if (!on) { native({ type: 'theaterOff' }); log('큰 화면 끔'); }
  }

  // 터치 기기에는 Esc 키가 없으므로 오른쪽 위에 끄는 버튼을 둔다.
  function showTheaterExit(on) {
    if (!on) {
      if (theaterExit) { theaterExit.remove(); theaterExit = null; }
      return;
    }
    if (theaterExit) { return; }
    theaterExit = document.createElement('button');
    theaterExit.type = 'button';
    theaterExit.id = 'kmooc-autonext-theater-exit';
    theaterExit.textContent = '작은 화면으로';
    theaterExit.style.cssText = [
      'position:fixed', 'z-index:2147483600',
      'top:calc(12px + env(safe-area-inset-top, 0px))', 'right:calc(12px + env(safe-area-inset-right, 0px))',
      'border:1px solid rgba(255,255,255,.5)', 'background:rgba(20,20,28,.55)', 'color:#fff',
      'border-radius:6px', 'padding:8px 12px', 'font-size:13px'
    ].join(';');
    theaterExit.addEventListener('click', function () { setTheater(false); });
    (document.body || document.documentElement).appendChild(theaterExit);
  }

  window.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && isTheater() && !fullscreenEl()) {
      setTheater(false);
      showToast('큰 화면을 껐습니다.', { timeout: 2500 });
    }
  }, true);

  // ---- 다음 영상 찾기 ----
  function vodIdOf(href) {
    try {
      var u = new URL(href, location.href);
      if (u.origin !== location.origin || u.pathname.indexOf('/mod/vod/') === -1) { return null; }
      return u.searchParams.get('id');
    } catch (e) { return null; }
  }

  function urlForId(id) {
    var path = /viewer\.php$/.test(location.pathname) ? location.pathname : '/mod/vod/viewer.php';
    return location.origin + path + '?id=' + encodeURIComponent(id);
  }

  // 페이지 안 스크립트의 progress(...) 호출에 들어 있는 다음 영상 주소
  function nextFromScript() {
    var cur = currentId();
    var scripts = document.scripts;
    for (var i = 0; i < scripts.length; i++) {
      if (scripts[i].src) { continue; }
      var text = scripts[i].textContent || '';
      var from = 0;
      for (;;) {
        var p = text.indexOf('.progress(', from);
        if (p === -1) { break; }
        from = p + 10;
        var seg = text.slice(p, p + 4000);
        var end = seg.indexOf(');');
        if (end !== -1) { seg = seg.slice(0, end); }
        var re = /"([^"]*\/mod\\?\/vod\\?\/[^"]*[?&]id=(\d+)[^"]*)"/g;
        var m;
        while ((m = re.exec(seg))) {
          if (m[2] === cur) { continue; }
          var raw;
          try { raw = JSON.parse('"' + m[1] + '"'); } catch (e) { raw = m[1].replace(/\\\//g, '/'); }
          try {
            var u = new URL(raw, location.href);
            if (u.origin === location.origin) { return u.href; }
          } catch (e2) { /* 다음 후보 */ }
        }
      }
    }
    return null;
  }

  function courseId() {
    var m = ((document.body && document.body.className) || '').match(/(?:^|\s)course-(\d+)(?:\s|$)/);
    return m ? m[1] : null;
  }

  // 강좌 페이지의 영상 순서에서 다음 영상(영상이 아닌 활동은 건너뜀)
  function nextFromCourse() {
    var cur = currentId();
    var cid = courseId();
    if (!cur || !cid) { return Promise.resolve(null); }
    return fetch('/course/view.php?id=' + encodeURIComponent(cid), { credentials: 'same-origin' })
      .then(function (r) { return r.ok ? r.text() : ''; })
      .then(function (html) {
        if (!html) { return null; }
        var doc = new DOMParser().parseFromString(html, 'text/html');
        var seen = {};
        var ids = [];
        Array.prototype.forEach.call(doc.querySelectorAll('a[href*="/mod/vod/"]'), function (a) {
          var id = vodIdOf(a.getAttribute('href'));
          if (id && !seen[id]) { seen[id] = true; ids.push(id); }
        });
        var i = ids.indexOf(cur);
        if (i === -1 || i + 1 >= ids.length) { return null; }
        return urlForId(ids[i + 1]);
      })
      .catch(function () { return null; });
  }

  // ---- 영상이 끝났을 때 ----
  function markArrive() { setFlag(ARRIVE_KEY); }

  function onEnded() {
    if (state !== 'idle' || !enabled) { return; }
    state = 'waitButton';
    deadline = Date.now() + 2000;
    log('영상 끝');
    // 다시 재생한 영상이면 플레이어가 옛 버튼을 지우고 새로 붙인다. 그 일이 끝난 다음에 찾는다.
    setTimeout(pump, 0);
  }

  function onReplay() {
    if (state === 'idle' || state === 'navigating') { return; }
    state = 'idle';
    target = null;
    hideToast();
    clearFlag(ARRIVE_KEY);
    clearFlag(THEATER_KEY);
    log('다시 재생해서 자동 넘김을 멈춤');
  }

  function noNext() {
    state = 'done';
    log('다음 영상 없음');
    showToast('다음 영상이 없습니다. 마지막 영상이거나 목록에서 찾지 못했습니다.', { timeout: 15000 });
  }

  function startCountdown(t) {
    target = t;
    log('다음 영상 찾음(' + t.how + ')' + (t.url ? ' ' + shortUrl(t.url) : ''));
    if (t.button) {
      // 사람이 직접 눌러도 다음 페이지에서 이어서 재생되게 한다.
      t.button.addEventListener('click', markArrive, true);
      // 플레이어가 스스로 카운트다운("다음 영상보기 (5)") 중이면 맡겨 둔다.
      if (/\(\s*\d+\s*\)/.test(t.button.textContent || '')) {
        markArrive();
        native({ type: 'go' });
        state = 'done';
        log('플레이어가 스스로 넘어가는 중');
        return;
      }
    }
    state = 'countdown';
    deadline = Date.now() + COUNTDOWN_SEC * 1000;
    lastShownSec = -1;
  }

  function resolveTarget() {
    var btn = document.getElementById(NEXT_BTN_ID);
    if (!btn && Date.now() < deadline) { return; }   // 버튼이 붙기를 조금 더 기다린다.
    var url = nextFromScript();
    if (btn) { startCountdown({ button: btn, url: url, how: '버튼' }); return; }
    if (url) { startCountdown({ url: url, how: '페이지 정보' }); return; }
    state = 'fetching';
    nextFromCourse().then(function (u) {
      if (state !== 'fetching') { return; }
      if (u) { startCountdown({ url: u, how: '강좌 목록' }); pump(); } else { noNext(); }
    });
  }

  function cancelCountdown() {
    state = 'done';
    clearFlag(ARRIVE_KEY);
    showToast('자동 넘김을 취소했습니다.', { timeout: 3000 });
    log('사용자가 취소');
  }

  function go() {
    hideToast();
    markArrive();
    native({ type: 'go' });
    if (isTheater() || fullscreenEl() || systemVideoFullscreen()) { setFlag(THEATER_KEY); }
    state = 'navigating';
    deadline = Date.now() + 3000;
    // 플레이어가 버튼을 새로 만들었을 수 있으므로 지금 있는 버튼을 누른다.
    var button = target.button && (target.button.isConnected ? target.button : document.getElementById(NEXT_BTN_ID));
    if (button) {
      wentDirect = false;
      log('다음 영상보기 버튼 누름');
      button.click();
    } else if (target.url) {
      wentDirect = true;
      log('다음 영상 주소로 이동');
      location.href = target.url;
    } else {
      noNext();
    }
  }

  // ---- 자동으로 넘어온 페이지에서 재생 시작 ----
  function tryPlay() {
    if (hasEnded(root)) {   // 이어 본 위치가 끝부분이면 확인하기 전에 끝날 수 있다. 다시 틀지 않는다.
      needPlay = false;
      return;
    }
    if (isPlaying(root)) {
      needPlay = false;
      log('재생 중');
      return;
    }
    if (playTries >= PLAY_TRIES) {
      needPlay = false;
      log('자동 재생이 시작되지 않음');
      showToast('자동 재생이 시작되지 않았습니다. 영상을 한 번 눌러 주세요.', { timeout: 15000 });
      return;
    }
    playTries += 1;
    playAt = Date.now() + 2000;
    var big = root.querySelector('.vjs-big-play-button');
    var v = root.querySelector('video');
    if (big && big.offsetParent !== null) {
      big.click();
    } else if (v) {
      var p = v.play();
      if (p && p.catch) { p.catch(function () { /* 다음 차례에 다시 확인 */ }); }
    }
  }

  // ---- 한 걸음씩 진행 ----
  // 창이 가려져 있으면 페이지의 타이머가 늦어질 수 있어서, 앱도 1초마다 이 함수를 부른다.
  // 돌려주는 값: 재생 중이면 2, 아니면 1(휴대전화 앱이 화면을 켜 둘지 정할 때 쓴다).
  function pump() {
    var now = Date.now();
    // 확인 창 때문에 한동안 멈춰 있었다면, 페이지가 먼저 움직일 틈을 준다.
    if (now - lastPump > 3000 && needPlay) { playAt = Math.max(playAt, now + 1000); }
    lastPump = now;

    if (!root && now < rootSearchUntil) {
      root = findPlayer();
      if (root) { onPlayerFound(); }
    }

    if (state === 'waitButton') {
      resolveTarget();
    }
    if (state === 'countdown') {
      if (!enabled) {
        state = 'done';
        hideToast();
      } else if (now >= deadline) {
        go();
      } else {
        var left = Math.ceil((deadline - now) / 1000);
        if (left !== lastShownSec) {
          lastShownSec = left;
          showToast(left + '초 뒤 다음 영상으로 넘어갑니다', { button: '취소', onClick: cancelCountdown });
        }
      }
    } else if (state === 'navigating' && now >= deadline) {
      if (!wentDirect && target && target.url) {
        wentDirect = true;
        deadline = now + 10000;
        log('버튼이 반응하지 않아 주소로 이동');
        location.href = target.url;
      } else {
        state = 'done';
      }
    }

    if (needPlay && root && now >= playAt) {
      if (enabled) { tryPlay(); } else { needPlay = false; }
    }
    return root && isPlaying(root) ? 2 : 1;
  }

  function watchPlayerClass(r) {
    // 유튜브 영상처럼 <video> 이벤트가 없는 경우에는 플레이어의 상태 클래스를 본다.
    var wasEnded = r.classList.contains('vjs-ended');
    new MutationObserver(function () {
      var nowEnded = r.classList.contains('vjs-ended');
      if (nowEnded && !wasEnded) { onEnded(); }
      if (!nowEnded && wasEnded && r.classList.contains('vjs-playing')) { onReplay(); }
      wasEnded = nowEnded;
    }).observe(r, { attributes: true, attributeFilter: ['class'] });
  }

  function onPlayerFound() {
    watchPlayerClass(root);
    if (CFG.inline) {
      var iv = root.querySelector('video');
      if (iv) { iv.setAttribute('playsinline', ''); iv.setAttribute('webkit-playsinline', ''); }
    }
    log('뷰어 준비 id=' + currentId() + (arrived ? ' (자동으로 넘어옴)' : ''));

    if (theaterWanted && enabled) {
      setTheater(true);
      native({ type: 'windowFullscreen' });
      setTimeout(function () {
        var r = root.getBoundingClientRect();
        log('큰 화면 적용: 플레이어 ' + Math.round(r.width) + 'x' + Math.round(r.height) +
            ', 창 ' + window.innerWidth + 'x' + window.innerHeight);
      }, 600);
    }
    if (arrived && enabled) {
      needPlay = true;
      playAt = Date.now() + 1200;
    }

    if (enabled) {
      showToast(theaterWanted && !CFG.touch ? '자동 다음 영상: 켜짐 · 큰 화면은 Esc로 끕니다' : '자동 다음 영상: 켜짐', {
        button: '끄기',
        timeout: 4000,
        onClick: function () { native({ type: 'setEnabled', value: false }); }
      });
    } else {
      showToast('자동 다음 영상: 꺼짐', {
        button: '켜기',
        timeout: 4000,
        onClick: function () { native({ type: 'setEnabled', value: true }); }
      });
    }
  }

  // 미디어 이벤트는 위로 전파되지 않으므로 캡처 단계에서 받는다.
  document.addEventListener('ended', function (e) {
    if (inPlayer(e.target)) { onEnded(); }
  }, true);
  document.addEventListener('playing', function (e) {
    if (inPlayer(e.target)) { onReplay(); }
  }, true);

  // ---- 앱에서 부르는 함수 ----
  window.__kmoocAutoNextPump = pump;
  window.__kmoocAutoNextSetEnabled = function (on) {
    enabled = !!on;
    if (!enabled && (state === 'waitButton' || state === 'fetching' || state === 'countdown')) {
      state = 'done';
      clearFlag(ARRIVE_KEY);
    }
    showToast(enabled ? '자동 다음 영상을 켰습니다.' : '자동 다음 영상을 껐습니다.', { timeout: 3000 });
    return 1;
  };

  setInterval(pump, 250);
})();
