#!/usr/bin/env python3
"""K-MOOC 강의 뷰어를 흉내 내는 시험용 서버. 실제 사이트와는 통신하지 않는다.

사용: python3 mock_server.py <포트> <음원 파일(.m4a 또는 .wav)>
      MOCK_ORIGIN=https://lms.kmooc.kr:<포트> MOCK_CERT=cert.pem MOCK_KEY=key.pem 을 주면 https로 연다
      (확장 프로그램 시험용. 브라우저가 이 이름을 이 컴퓨터로 찾아오게 따로 설정해야 한다).

뷰어 페이지의 동작은 2026-11-30에 읽은 lms.kmooc.kr 의 mod/vod/amd/src/vod.js 를 따라 했다.
  - 영상이 끝나면 .video-js 안에 #next-video-btn 을 붙이고, 누르면 0.5초 뒤 다음 주소로 간다.
  - 덜 본 영상은 confirm() 으로 이어 보기를 묻고, 확인하면 0.5초 뒤 스스로 재생한다.
  - 닫기 버튼은 일시정지 뒤 0.5초 있다가 창을 닫는다.
  - 페이지를 떠날 때 연 창을 새로 고친다.
"""
import json
import os
import re
import ssl
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

PORT = int(sys.argv[1])
MEDIA = sys.argv[2]
ORIGIN = os.environ.get("MOCK_ORIGIN") or "http://127.0.0.1:%d" % PORT
MEDIA_TYPE = "audio/wav" if MEDIA.lower().endswith(".wav") else "audio/mp4"

# button: 끝나면 "다음 영상보기" 버튼을 띄움 / info: 페이지 안 progress(...) 에 다음 주소가 있음
# resume: 이어 보기 확인 창. 거의 끝에서 이어 보므로 재생하자마자 끝난다 / theater: 큰 화면으로 보고 있던 것처럼 흉내
# 101번은 처음 끝난 뒤 사람이 한 번 다시 재생한 것처럼 움직인다(카운트다운이 취소되고, 다시 끝나면 넘어가야 한다).
SCENES = {
    101: dict(button=True, info=True, resume=False, theater=False, next=102),
    102: dict(button=True, info=True, resume=True, theater=False, next=103),
    103: dict(button=False, info=True, resume=False, theater=True, next=104),
    104: dict(button=False, info=False, resume=False, theater=False, next=None),
    105: dict(button=False, info=False, resume=False, theater=False, next=None),
}
COURSE_ORDER = [("vod", 101), ("vod", 102), ("vod", 103), ("vod", 104), ("quiz", 900), ("vod", 105)]

VIEWER = """<!doctype html>
<html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>흉내 강의 __ID__</title>
<link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/video.js/7.20.3/video-js.min.css">
<style>
body{margin:0;font-family:-apple-system,sans-serif;background:#222;color:#eee}
.vod-header{display:flex;justify-content:space-between;align-items:center;padding:8px 12px;background:#1b2a6b}
.vod-title{font-size:16px;margin:0}
.vod-footer{padding:8px 12px}
#next-video-btn{position:absolute;right:20px;bottom:60px;z-index:5;display:none;padding:8px 14px}
</style></head>
<body id="page-mod-vod-viewer" class="path-mod path-mod-vod course-1 cmid-__ID__">
<div role="main"><div id="viewer">
  <div class="vod-header">
    <h1 class="vod-title">[흉내 주차] 영상 __ID__</h1>
    <div class="buttons"><button type="button" class="close btn-close" aria-label="Close"><span>&times;</span></button></div>
  </div>
  <div class="vod-container"><div class="vod-player"><div class="vod-viewer">
    <video id="my-video" class="video-js vjs-default-skin vjs-big-play-centered" controls preload="auto">
      <source src="/media/clip.m4a" type="__MEDIA_TYPE__">
    </video>
  </div></div></div>
  <div class="vod-footer">진도 체크 기간 : 흉내</div>
</div></div>
<script src="https://cdnjs.cloudflare.com/ajax/libs/video.js/7.20.3/video.min.js"></script>
<script>
var ID = __ID__, NEXT = __NEXT_PLAIN__, BUTTON = __BUTTON__, RESUME = __RESUME__, THEATER = __THEATER__;
function ev(name) { try { navigator.sendBeacon('/log?ev=' + name + '&id=' + ID); } catch (e) {} }
var player = videojs('my-video', { fluid: true, controls: true, preload: 'auto' });

document.querySelector('#viewer .vod-header .btn-close').addEventListener('click', function () {
  ev('closebutton');
  player.pause();
  setTimeout(function () { self.close(); }, 500);
});
window.addEventListener('beforeunload', function () {
  if (window.opener && !window.opener.closed) { window.opener.location.reload(); }
  ev('leave99');
});
player.ready(function () {
  var p = this;
  if (THEATER) { document.documentElement.classList.add('kmooc-an-theater'); }
  if (RESUME) {
    if (confirm('이전에 시청한 위치(00:01)부터 이어서 보시겠습니까?')) {
      ev('resume-yes');
      setTimeout(function () {
        if (p.duration()) { p.currentTime(Math.max(0, p.duration() - 0.4)); }
        p.play();
      }, 500);
    } else {
      ev('resume-no');
    }
  }
  if (/[?&]autoplay=1/.test(location.search)) { setTimeout(function () { p.play(); }, 300); }
});
player.on('play', function () { ev('play'); });
var replayed = ID !== 101;
player.on('ended', function () {
  ev('ended');
  if (!replayed) { replayed = true; setTimeout(function () { ev('replay'); player.play(); }, 1500); }
  var el = document.getElementById('next-video-btn');
  if (el) { el.remove(); }
  if (BUTTON && NEXT) {
    document.querySelector('.video-js').insertAdjacentHTML('beforeend',
      '<button class="nexturlbutton" id="next-video-btn"><span class="label" id="next-video-btn-label">다음 영상보기</span></button>');
    var btn = document.getElementById('next-video-btn');
    player.pause();
    btn.style.setProperty('display', 'inline-block', 'important');
    btn.onclick = function () {
      ev('nextclick');
      player.pause();
      setTimeout(function () { window.location.href = NEXT; }, 500);
    };
  }
});
</script>
<script>
var amd = { progress: function () {} };
amd.progress("my-video", "1", 3, 0, true, "1", "__ID__", "0", "0", 60000, "1", true, true, 2, false, null, "", "5", "5", "__NB__", "0", __NEXT_INFO__, "Y", "ko");
</script>
</body></html>
"""

COURSE = """<!doctype html>
<html lang="ko"><head><meta charset="utf-8"><title>흉내 강좌</title></head>
<body class="course-1" style="font-family:-apple-system,sans-serif;margin:32px">
<h2>흉내 강좌</h2>
<ul>__ITEMS__</ul>
<p id="reloads"></p>
<script>
var n = Number(sessionStorage.getItem('loads') || 0) + 1;
sessionStorage.setItem('loads', String(n));
document.getElementById('reloads').textContent = '이 페이지가 열린 횟수: ' + n;
if (/[?&]auto=1/.test(location.search) && !sessionStorage.getItem('opened')) {
  sessionStorage.setItem('opened', '1');
  window.open('/mod/vod/viewer.php?id=101&autoplay=1', 'vodplayer', 'width=1000,height=640');
}
</script>
</body></html>
"""


def viewer_html(vid):
    s = SCENES[vid]
    nxt = (ORIGIN + "/mod/vod/viewer.php?id=%d" % s["next"]) if s["next"] else ""
    info = json.dumps(nxt if s["info"] else "").replace("/", "\\/")
    html = VIEWER
    html = html.replace("__ID__", str(vid))
    html = html.replace("__MEDIA_TYPE__", MEDIA_TYPE)
    html = html.replace("__NEXT_PLAIN__", json.dumps(nxt if s["button"] else ""))
    html = html.replace("__BUTTON__", "true" if s["button"] else "false")
    html = html.replace("__RESUME__", "true" if s["resume"] else "false")
    html = html.replace("__THEATER__", "true" if s["theater"] else "false")
    html = html.replace("__NB__", "1" if s["button"] else "0")
    html = html.replace("__NEXT_INFO__", info)
    return html


def course_html():
    items = []
    for kind, i in COURSE_ORDER:
        if kind == "vod":
            items.append(
                '<li><a href="%s/mod/vod/view.php?id=%d" onclick="window.open(\'/mod/vod/viewer.php?id=%d\','
                "'vodplayer','width=1000,height=640');return false;\">영상 %d</a></li>" % (ORIGIN, i, i, i))
        else:
            items.append('<li><a href="%s/mod/quiz/view.php?id=%d">퀴즈 %d</a></li>' % (ORIGIN, i, i))
    return COURSE.replace("__ITEMS__", "\n".join(items))


def note(text):
    print(time.strftime("%H:%M:%S"), text, flush=True)


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        pass

    def send_body(self, code, ctype, body):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def send_media(self):
        size = os.path.getsize(MEDIA)
        start, end = 0, size - 1
        m = re.match(r"bytes=(\d*)-(\d*)", self.headers.get("Range", ""))
        partial = False
        if m and (m.group(1) or m.group(2)):
            partial = True
            if m.group(1):
                start = int(m.group(1))
                if m.group(2):
                    end = min(int(m.group(2)), size - 1)
            else:
                start = max(0, size - int(m.group(2)))
        length = max(0, end - start + 1)
        self.send_response(206 if partial else 200)
        self.send_header("Content-Type", MEDIA_TYPE)
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Length", str(length))
        if partial:
            self.send_header("Content-Range", "bytes %d-%d/%d" % (start, end, size))
        self.end_headers()
        if self.command != "HEAD":
            with open(MEDIA, "rb") as f:
                f.seek(start)
                self.wfile.write(f.read(length))

    def route(self):
        u = urlparse(self.path)
        q = parse_qs(u.query)
        if u.path == "/log":
            note("page  ev=%s id=%s" % (q.get("ev", ["?"])[0], q.get("id", ["?"])[0]))
            self.send_body(204, "text/plain", b"")
        elif u.path == "/media/clip.m4a":
            self.send_media()
        elif u.path == "/mod/vod/viewer.php":
            vid = int(q.get("id", ["0"])[0])
            if vid in SCENES:
                note("serve viewer id=%d" % vid)
                self.send_body(200, "text/html; charset=utf-8", viewer_html(vid).encode("utf-8"))
            else:
                self.send_body(404, "text/plain", b"no such video")
        elif u.path == "/course/view.php":
            note("serve course")
            self.send_body(200, "text/html; charset=utf-8", course_html().encode("utf-8"))
        else:
            self.send_body(404, "text/plain", b"not found")

    def do_GET(self):
        self.route()

    def do_HEAD(self):
        self.route()

    def do_POST(self):
        length = int(self.headers.get("Content-Length") or 0)
        if length:
            self.rfile.read(length)
        self.route()


if __name__ == "__main__":
    note("mock server on " + ORIGIN)
    server = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    if os.environ.get("MOCK_CERT"):
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(os.environ["MOCK_CERT"], os.environ["MOCK_KEY"])
        server.socket = context.wrap_socket(server.socket, server_side=True)
    server.serve_forever()
