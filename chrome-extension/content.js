// ==UserScript==
// @name         K-MOOC 자동 다음 영상
// @namespace    kmooc-autonext
// @version      0.3.0
// @description  K-MOOC 강의 영상이 끝나면 다음 영상으로 자동으로 넘어가 재생합니다.
// @match        https://lms.kmooc.kr/mod/vod/*
// @run-at       document-idle
// @grant        none
// @homepageURL  https://github.com/jongsu-king/kmooc-autonext
// @updateURL    https://raw.githubusercontent.com/jongsu-king/kmooc-autonext/main/userscript/kmooc-autonext.user.js
// @downloadURL  https://raw.githubusercontent.com/jongsu-king/kmooc-autonext/main/userscript/kmooc-autonext.user.js
// ==/UserScript==

// 확장 프로그램(크롬, Edge, 웨일, Firefox)의 content script로도, 사용자 스크립트(Tampermonkey, Safari용 Userscripts)로도 쓸 수 있다.
// 고친 뒤에는 userscript/sync.sh 로 userscript/kmooc-autonext.user.js 를 맞춘다(같은 내용이어야 한다).
// 영상을 건너뛰거나 진도를 바꾸지 않는다. 영상이 끝까지 재생된 뒤에만 움직인다.
(function () {
  'use strict';

  if (window.__kmoocAutoNext) { return; }
  window.__kmoocAutoNext = true;

  // ---- 설정 ----
  var VERSION = '0.3.0';
  var COUNTDOWN_SEC = 5;                      // 영상이 끝난 뒤 넘어가기까지 기다리는 시간(초)
  var ENABLED_KEY = 'kmoocAutoNext.enabled';  // localStorage: 켬/끔
  var ARRIVE_KEY = 'kmoocAutoNext.arrive';    // sessionStorage: 자동으로 넘어온 직후 표시
  var ARRIVE_VALID_MS = 60 * 1000;

  var NEXT_BTN_ID = 'next-video-btn';         // K-MOOC 플레이어가 영상 끝에 붙이는 "다음 영상보기" 버튼
  var LIST_ALL = 'div[data-role="cat"][data-action="list-popup"] a';

  var endedHandled = false;
  var countdownTimer = null;

  // ---- 전용 앱에 알리기 ----
  // 이 스크립트를 Windows 전용 앱(WebView2)이 넣었을 때만 앱으로 소식을 보낸다.
  // 크롬 확장 프로그램이나 사용자 스크립트로 쓸 때는 아무 일도 하지 않는다.
  function notifyHost(type, detail) {
    try {
      var w = window.chrome && window.chrome.webview;
      if (w && typeof w.postMessage === 'function') {
        w.postMessage('kmoocAutoNext|' + type + '|' + (detail || ''));
      }
    } catch (e) { /* 무시 */ }
  }

  // ---- 저장소 ----
  function isEnabled() {
    try { return localStorage.getItem(ENABLED_KEY) !== '0'; } catch (e) { return true; }
  }
  function setEnabled(on) {
    try { localStorage.setItem(ENABLED_KEY, on ? '1' : '0'); } catch (e) { /* 무시 */ }
    notifyHost('enabled', on ? '1' : '0');
  }
  function markArrive() {
    try { sessionStorage.setItem(ARRIVE_KEY, String(Date.now())); } catch (e) { /* 무시 */ }
  }
  function clearArrive() {
    try { sessionStorage.removeItem(ARRIVE_KEY); } catch (e) { /* 무시 */ }
  }
  function consumeArrive() {
    try {
      var v = sessionStorage.getItem(ARRIVE_KEY);
      sessionStorage.removeItem(ARRIVE_KEY);
      return !!v && (Date.now() - Number(v)) < ARRIVE_VALID_MS;
    } catch (e) { return false; }
  }

  // ---- 도우미 ----
  function waitFor(fn, timeoutMs) {
    return new Promise(function (resolve) {
      var start = Date.now();
      (function tick() {
        var v = null;
        try { v = fn(); } catch (e) { v = null; }
        if (v) { resolve(v); return; }
        if (Date.now() - start >= timeoutMs) { resolve(null); return; }
        setTimeout(tick, 150);
      })();
    });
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

  function isPlaying(root) {
    var v = root.querySelector('video');
    return root.classList.contains('vjs-playing') || !!(v && !v.paused && !v.ended);
  }

  function hasEnded(root) {
    var v = root.querySelector('video');
    return root.classList.contains('vjs-ended') || !!(v && v.ended);
  }

  // ---- 알림 ----
  var ui = null, toastMsg = null, toastBtns = null, toastTimer = null;

  function uiParent() {
    return document.fullscreenElement || document.body || document.documentElement;
  }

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
        'font-family:-apple-system,BlinkMacSystemFont,"Apple SD Gothic Neo","Malgun Gothic",sans-serif'
      ].join(';');
      toastMsg = document.createElement('span');
      toastBtns = document.createElement('span');
      toastBtns.style.cssText = 'display:inline-flex;gap:8px;flex:none;white-space:nowrap';
      ui.appendChild(toastMsg);
      ui.appendChild(toastBtns);
    }
    var parent = uiParent();
    if (ui.parentNode !== parent) { parent.appendChild(ui); }
  }

  // opts: { buttons: [{ label, onClick }], timeout }
  function showToast(text, opts) {
    opts = opts || {};
    ensureUi();
    clearTimeout(toastTimer);
    toastMsg.textContent = text;
    while (toastBtns.firstChild) { toastBtns.removeChild(toastBtns.firstChild); }
    (opts.buttons || []).forEach(function (b) {
      var el = document.createElement('button');
      el.type = 'button';
      el.textContent = b.label;
      el.style.cssText = [
        'border:1px solid rgba(255,255,255,.6)', 'background:transparent', 'color:#fff',
        'border-radius:6px', 'padding:4px 10px', 'font-size:14px', 'cursor:pointer'
      ].join(';');
      el.addEventListener('click', b.onClick);
      toastBtns.appendChild(el);
    });
    ui.style.display = 'flex';
    if (opts.timeout) { toastTimer = setTimeout(hideToast, opts.timeout); }
  }

  function hideToast() {
    clearTimeout(toastTimer);
    if (ui) { ui.style.display = 'none'; }
  }

  document.addEventListener('fullscreenchange', function () {
    if (ui && ui.style.display !== 'none') { ensureUi(); }
  });

  // ---- 플레이어 설정 읽기 ----
  // 페이지 안의 `….progress("플레이어 id", …, nextplaybutton, nextplaydelay, nextvodurl, …)` 호출에서
  // 인자를 읽는다. 순서는 K-MOOC의 mod/vod/amd/src/vod.js 기준(20~22번째).
  function parseArgs(text, start) {
    var depth = 0, inStr = false, esc = false, quote = '';
    for (var i = start; i < text.length; i++) {
      var c = text.charAt(i);
      if (inStr) {
        if (esc) { esc = false; } else if (c === '\\') { esc = true; } else if (c === quote) { inStr = false; }
        continue;
      }
      if (c === '"' || c === "'") { inStr = true; quote = c; continue; }
      if (c === '(' || c === '[' || c === '{') { depth += 1; continue; }
      if (c === ')' || c === ']' || c === '}') {
        if (depth === 0) {
          try { return JSON.parse('[' + text.slice(start, i) + ']'); } catch (e) { return null; }
        }
        depth -= 1;
      }
    }
    return null;
  }

  function readPlayerConfig() {
    var KEY = '.progress(';
    var scripts = document.querySelectorAll('script:not([src])');
    for (var i = 0; i < scripts.length; i++) {
      var t = scripts[i].textContent || '';
      var k = t.indexOf(KEY);
      while (k !== -1) {
        var args = parseArgs(t, k + KEY.length);
        if (args && args.length >= 22) {
          return { nextplaybutton: args[19], nextplaydelay: args[20], nextvodurl: args[21] };
        }
        k = t.indexOf(KEY, k + 1);
      }
    }
    return null;
  }

  // ---- 다음 영상 찾기 (플레이어가 버튼을 주지 않을 때) ----
  function currentId() {
    return new URLSearchParams(location.search).get('id');
  }

  function vodIdOf(href) {
    if (!href) { return null; }
    try {
      var u = new URL(href, location.href);
      if (u.origin !== location.origin || u.pathname.indexOf('/mod/vod/') === -1) { return null; }
      return u.searchParams.get('id');
    } catch (e) { return null; }
  }

  function pickNextId(ids, cur) {
    var i = ids.indexOf(cur);
    if (i === -1) { return null; }
    for (var j = i + 1; j < ids.length; j++) {
      if (ids[j] && ids[j] !== cur) { return ids[j]; }
    }
    return null;
  }

  function urlForId(id) {
    return location.origin + location.pathname + '?id=' + encodeURIComponent(id);
  }

  function nextFromConfig() {
    var cfg = readPlayerConfig();
    if (!cfg || typeof cfg.nextvodurl !== 'string' || !cfg.nextvodurl) { return null; }
    var id = vodIdOf(cfg.nextvodurl);
    if (!id || id === currentId()) { return null; }
    return new URL(cfg.nextvodurl, location.href).href;
  }

  function nextFromList() {
    var cur = currentId();
    if (!cur) { return null; }
    var ids = Array.prototype.map.call(document.querySelectorAll(LIST_ALL), function (a) {
      return vodIdOf(a.getAttribute('href'));
    });
    var next = pickNextId(ids, cur);
    return next ? urlForId(next) : null;
  }

  function courseId() {
    var m = (document.body && document.body.className || '').match(/(?:^|\s)course-(\d+)(?:\s|$)/);
    if (m) { return m[1]; }
    var a = document.querySelector('a[href*="/course/view.php?id="]');
    if (a) {
      try { return new URL(a.getAttribute('href'), location.href).searchParams.get('id'); } catch (e) { /* 무시 */ }
    }
    return null;
  }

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
        var next = pickNextId(ids, cur);
        return next ? urlForId(next) : null;
      })
      .catch(function () { return null; });
  }

  function findNextUrl() {
    var direct = nextFromConfig() || nextFromList();
    if (direct) { return Promise.resolve(direct); }
    return nextFromCourse();
  }

  // ---- 진단 ----
  // 실제 페이지 구조가 예상과 다를 때 원인을 찾기 위한 요약. 강의 제목, 이름, 쿠키는 담지 않는다.
  function shortUrl(href) {
    try {
      var u = new URL(href, location.href);
      var id = u.searchParams.get('id');
      return (u.origin === location.origin ? '' : u.origin) + u.pathname + (id ? '?id=' + id : '');
    } catch (e) { return '(주소 아님)'; }
  }

  function collectDiag() {
    var lines = ['[K-MOOC 자동 다음 영상 진단 ' + VERSION + ']'];
    lines.push('주소: ' + shortUrl(location.href));
    lines.push('창: ' + (window.top === window ? '최상위' : '프레임 안') + ', 연 창: ' + (window.opener ? '있음' : '없음'));

    var bodyClasses = (document.body && document.body.className || '').split(/\s+/).filter(function (c) {
      return /^(path-|course-|cmid-|pagelayout-|format-)/.test(c);
    });
    lines.push('body: ' + (bodyClasses.join(' ') || '(해당 클래스 없음)'));

    var roots = document.querySelectorAll('.video-js');
    lines.push('플레이어: ' + roots.length + '개');
    Array.prototype.slice.call(roots, 0, 2).forEach(function (r) {
      var tech = r.querySelector('.vjs-tech');
      var state = Array.prototype.filter.call(r.classList, function (c) {
        return /^vjs-(paused|playing|ended|has-started|youtube|waiting)$/.test(c);
      });
      lines.push('- 기술: ' + (tech ? tech.tagName : '없음') + ', 상태: ' + (state.join(' ') || '(없음)') +
        ', 큰 재생 버튼: ' + (r.querySelector('.vjs-big-play-button') ? '있음' : '없음'));
    });

    var btn = document.getElementById(NEXT_BTN_ID);
    lines.push('다음 버튼: ' + (btn ? '있음 "' + (btn.textContent || '').trim() + '"' : '없음'));

    var cfg = readPlayerConfig();
    lines.push('플레이어 설정: ' + (cfg
      ? 'nextplaybutton=' + String(cfg.nextplaybutton) + ', nextplaydelay=' + String(cfg.nextplaydelay) +
        ', nextvodurl=' + (cfg.nextvodurl ? shortUrl(String(cfg.nextvodurl)) : '(없음)')
      : '못 읽음'));

    var links = document.querySelectorAll(LIST_ALL);
    lines.push('목록 링크: ' + links.length + '개');
    Array.prototype.slice.call(links, 0, 15).forEach(function (a) {
      var href = a.getAttribute('href');
      lines.push('- [' + (a.className || '') + '] ' +
        (href ? shortUrl(href) : '(href 없음' + (a.getAttribute('onclick') ? ', onclick 있음' : '') + ')'));
    });

    var frames = document.querySelectorAll('iframe');
    lines.push('iframe: ' + frames.length + '개');
    Array.prototype.slice.call(frames, 0, 3).forEach(function (f) {
      lines.push('- ' + (f.id ? '#' + f.id + ' ' : '') + (f.getAttribute('src') ? shortUrl(f.getAttribute('src')) : '(src 없음)'));
    });

    lines.push('켜짐: ' + (isEnabled() ? '예' : '아니오'));
    lines.push('브라우저: ' + navigator.userAgent);
    return lines.join('\n');
  }

  function copyText(text) {
    function fallback() {
      var ta = document.createElement('textarea');
      ta.value = text;
      ta.style.cssText = 'position:fixed;left:-9999px;top:0';
      uiParent().appendChild(ta);
      ta.select();
      var ok = false;
      try { ok = document.execCommand('copy'); } catch (e) { ok = false; }
      ta.remove();
      return ok;
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(text).then(function () { return true; }, fallback);
    }
    return Promise.resolve(fallback());
  }

  var diagButton = {
    label: '진단 복사',
    onClick: function () {
      copyText(collectDiag()).then(function (ok) {
        showToast(ok ? '진단 내용을 복사했습니다. 문제를 알릴 때 붙여 넣어 주세요.' : '복사하지 못했습니다.', { timeout: 5000 });
      });
    }
  };

  // ---- 영상이 끝났을 때 ----
  function cancelCountdown() {
    if (countdownTimer) { clearInterval(countdownTimer); countdownTimer = null; }
  }

  function notFound() {
    notifyHost('notfound');
    showToast('다음 영상을 찾지 못했습니다. 목록에서 직접 골라 주세요.', { buttons: [diagButton], timeout: 15000 });
  }

  function go(target) {
    markArrive();
    // 플레이어가 버튼을 새로 만들었을 수 있으므로 지금 있는 버튼을 누른다.
    var button = target.button && (target.button.isConnected ? target.button : document.getElementById(NEXT_BTN_ID));
    if (button) {
      notifyHost('go', 'button');
      button.click();
    } else if (target.url) {
      notifyHost('go', 'url');
      location.href = target.url;
    } else {
      clearArrive();
      notFound();
    }
  }

  function startCountdown(target) {
    cancelCountdown();
    notifyHost('countdown', target.button ? 'button' : 'url');
    var left = COUNTDOWN_SEC;
    function render() {
      showToast(left + '초 뒤 다음 영상으로 넘어갑니다', {
        buttons: [{
          label: '취소',
          onClick: function () {
            cancelCountdown();
            showToast('자동 넘김을 취소했습니다.', { timeout: 3000 });
          }
        }]
      });
    }
    render();
    countdownTimer = setInterval(function () {
      left -= 1;
      if (left <= 0) {
        cancelCountdown();
        hideToast();
        go(target);
      } else {
        render();
      }
    }, 1000);
  }

  function onEnded() {
    if (endedHandled || !isEnabled()) { return; }
    endedHandled = true;
    notifyHost('ended');

    // 다시 재생한 영상이면 플레이어가 옛 버튼을 지우고 새로 붙인다. 그 일이 끝난 다음부터 찾는다.
    new Promise(function (resolve) { setTimeout(resolve, 0); })
      .then(function () { return waitFor(function () { return document.getElementById(NEXT_BTN_ID); }, 2000); })
      .then(function (btn) {
        if (btn) {
          // 사용자가 직접 눌러도 다음 페이지에서 이어서 재생되게 한다.
          btn.addEventListener('click', markArrive, true);
          return { button: btn };
        }
        return findNextUrl().then(function (url) { return url ? { url: url } : null; });
      })
      .then(function (target) {
        if (!endedHandled) { return; }   // 그 사이 다시 재생했다.
        if (!target) { notFound(); return; }
        // 플레이어가 스스로 카운트다운("다음 영상보기 (5)")을 하고 있으면 그대로 둔다.
        if (target.button && /\(\s*\d+\s*\)/.test(target.button.textContent || '')) {
          markArrive();
          notifyHost('go', 'site');
          return;
        }
        startCountdown(target);
      });
  }

  function onReplay() {
    if (!endedHandled) { return; }
    endedHandled = false;
    cancelCountdown();
    hideToast();
    clearArrive();
  }

  // 미디어 이벤트는 위로 전파되지 않으므로 캡처 단계에서 받는다.
  document.addEventListener('ended', function (e) {
    if (inPlayer(e.target)) { onEnded(); }
  }, true);
  document.addEventListener('playing', function (e) {
    if (inPlayer(e.target)) { onReplay(); }
  }, true);

  // 유튜브 영상처럼 <video> 이벤트가 없는 경우에는 플레이어의 상태 클래스를 본다.
  function watchPlayerClass(root) {
    var wasEnded = root.classList.contains('vjs-ended');
    new MutationObserver(function () {
      var nowEnded = root.classList.contains('vjs-ended');
      if (nowEnded && !wasEnded) { onEnded(); }
      if (!nowEnded && wasEnded && root.classList.contains('vjs-playing')) { onReplay(); }
      wasEnded = nowEnded;
    }).observe(root, { attributes: true, attributeFilter: ['class'] });
  }

  // ---- 자동으로 넘어온 페이지에서 재생 시작 ----
  function tryPlay(root, attempt) {
    if (hasEnded(root)) { return; }   // 이어 본 위치가 끝부분이면 확인하기 전에 끝날 수 있다. 다시 틀지 않는다.
    if (isPlaying(root)) { notifyHost('playing'); return; }
    var big = root.querySelector('.vjs-big-play-button');
    var v = root.querySelector('video');
    if (big && big.offsetParent !== null) {
      big.click();
    } else if (v) {
      var p = v.play();
      if (p && p.catch) { p.catch(function () { /* 아래에서 다시 확인 */ }); }
    }
    setTimeout(function () {
      if (hasEnded(root)) { return; }
      if (isPlaying(root)) { notifyHost('playing'); return; }
      if (attempt < 2) { tryPlay(root, attempt + 1); return; }
      notifyHost('blocked');
      showToast('브라우저가 자동 재생을 막았습니다. 영상을 한 번 눌러 주세요.', { buttons: [diagButton], timeout: 15000 });
    }, 2000);
  }

  // ---- 시작 ----
  var arrived = consumeArrive();

  waitFor(findPlayer, 30000).then(function (root) {
    if (!root) { return; }
    watchPlayerClass(root);

    if (isEnabled()) {
      if (arrived) {
        setTimeout(function () { tryPlay(root, 0); }, 800);
      }
      showToast('자동 다음 영상: 켜짐', {
        timeout: 6000,
        buttons: [{
          label: '끄기',
          onClick: function () {
            setEnabled(false);
            cancelCountdown();
            clearArrive();
            showToast('자동 다음 영상을 껐습니다.', { timeout: 3000 });
          }
        }, diagButton]
      });
    } else {
      showToast('자동 다음 영상: 꺼짐', {
        timeout: 6000,
        buttons: [{
          label: '켜기',
          onClick: function () {
            setEnabled(true);
            showToast('자동 다음 영상을 켰습니다.', { timeout: 3000 });
          }
        }, diagButton]
      });
    }
  });
})();
