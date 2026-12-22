#!/usr/bin/env python3
"""확장 프로그램을 진짜 브라우저에 넣고 흉내 서버로 다섯 편 연속 재생을 시험한다. 실제 K-MOOC에는 접속하지 않는다.

사용: python3 run_test.py chrome|firefox <결과를 둘 폴더>
  chrome   크롬, Chromium, Edge. 실행 파일은 BROWSER 환경 변수로 바꿀 수 있다. 창 없이 띄우고 파이프로 확장 프로그램을 넣는다.
  firefox  geckodriver가 있어야 한다(GECKODRIVER, FIREFOX 환경 변수로 위치를 바꿀 수 있다).

임시 프로필을 쓰므로 평소 쓰는 브라우저에는 영향이 없다. 이 시험 동안만, 그 임시 브라우저 안에서만
lms.kmooc.kr 이 이 컴퓨터의 흉내 서버로 이어진다. python3 표준 라이브러리와 openssl만 쓴다.
"""
import json
import os
import select
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
EXTENSION = os.path.dirname(HERE)
TESTS = os.path.join(os.path.dirname(EXTENSION), "mac-app", "test")
WAIT = float(os.environ.get("WAIT", "75"))


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def finished(log):
    try:
        with open(log, encoding="utf-8", errors="replace") as f:
            return "ev=ended id=105" in f.read()
    except FileNotFoundError:
        return False


def copy_extension(tmp):
    """시험 폴더를 뺀 확장 프로그램 파일만 복사한다."""
    dest = os.path.join(tmp, "extension")
    os.mkdir(dest)
    for name in ("manifest.json", "content.js"):
        shutil.copy(os.path.join(EXTENSION, name), dest)
    return dest


def run_chrome(tmp, port, url, log):
    candidates = [os.environ.get("BROWSER"), "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
                  shutil.which("google-chrome"), shutil.which("chromium"), shutil.which("microsoft-edge")]
    browser = next((c for c in candidates if c and os.path.exists(c)), None)
    if not browser:
        sys.exit("크롬을 찾지 못했습니다. BROWSER 환경 변수로 알려 주세요.")
    to_read, to_write = os.pipe()
    from_read, from_write = os.pipe()

    def child():
        # 크롬은 3번에서 읽고 4번에 쓴다. 번호가 겹쳐도 덮어쓰지 않게 먼저 높은 번호로 옮긴다.
        a, b = os.dup(to_read), os.dup(from_write)
        import fcntl
        a2, b2 = fcntl.fcntl(a, fcntl.F_DUPFD, 20), fcntl.fcntl(b, fcntl.F_DUPFD, 20)
        os.dup2(a2, 3)
        os.dup2(b2, 4)

    args = [browser, "--headless=new", "--remote-debugging-pipe", "--enable-unsafe-extension-debugging",
            "--user-data-dir=" + os.path.join(tmp, "profile"), "--no-first-run", "--no-default-browser-check",
            "--autoplay-policy=no-user-gesture-required", "--mute-audio", "--ignore-certificate-errors",
            "--host-resolver-rules=MAP lms.kmooc.kr:443 127.0.0.1:%d" % port, "about:blank"]
    args += os.environ.get("BROWSER_ARGS", "").split()
    output = os.path.join(os.path.dirname(log), "browser.log")
    with open(output, "wb") as f:
        proc = subprocess.Popen(args, preexec_fn=child, close_fds=False,
                                stdin=subprocess.DEVNULL, stdout=f, stderr=f)
    os.close(to_read)
    os.close(from_write)
    buffer = b""
    sent = 0

    def receive(timeout):
        """소식 하나를 읽는다. 시간 안에 오지 않으면 None."""
        nonlocal buffer
        while b"\0" not in buffer:
            if not select.select([from_read], [], [], timeout)[0]:
                return None
            chunk = os.read(from_read, 65536)
            if not chunk:
                fail("브라우저가 끝났습니다.")
            buffer += chunk
        raw, buffer = buffer.split(b"\0", 1)
        return json.loads(raw)

    def send(method, params, session=None):
        nonlocal sent
        sent += 1
        message = {"id": sent, "method": method, "params": params}
        if session:
            message["sessionId"] = session
        os.write(to_write, json.dumps(message).encode() + b"\0")
        return sent

    def fail(reason):
        with open(output, encoding="utf-8", errors="replace") as f:
            print("브라우저 출력의 끝부분:\n" + f.read()[-3000:])
        if sys.platform == "linux":
            subprocess.call("ps -ef | grep -v grep | grep -iE 'edge|chrom' | cut -c1-230 | head -12; ls -l /proc/%d/fd | head -20"
                            % proc.pid, shell=True, stderr=subprocess.DEVNULL)
        sys.exit(reason)

    def call(method, params, session=None):
        number = send(method, params, session)
        while True:
            answer = receive(45)
            if answer is None:
                fail("%s: 답이 없습니다(브라우저 상태 %s)." % (method, proc.poll()))
            if answer.get("id") == number:
                if "error" in answer:
                    sys.exit("%s 실패: %s" % (method, answer["error"]))
                return answer["result"]

    try:
        print("브라우저:", call("Browser.getVersion", {})["product"])
        print("확장 프로그램:", call("Extensions.loadUnpacked", {"path": copy_extension(tmp)})["id"])
        target = call("Target.createTarget", {"url": "about:blank"})["targetId"]
        session = call("Target.attachToTarget", {"targetId": target, "flatten": True})["sessionId"]
        call("Page.enable", {}, session)
        call("Page.navigate", {"url": url}, session)
        deadline = time.time() + WAIT
        while time.time() < deadline and not finished(log) and proc.poll() is None:
            event = receive(0.5)
            if event and event.get("method") == "Page.javascriptDialogOpening":
                # 확장 프로그램은 이어 보기 확인 창을 건드리지 않는다. 사람이 "확인"을 누르는 것을 대신한다.
                send("Page.handleJavaScriptDialog", {"accept": True}, session)
    finally:
        proc.terminate()
        proc.wait(timeout=20)


def run_firefox(tmp, port, url, log):
    driver = os.environ.get("GECKODRIVER") or shutil.which("geckodriver")
    if not driver:
        sys.exit("geckodriver를 찾지 못했습니다. GECKODRIVER 환경 변수로 알려 주세요.")
    driver_port = free_port()
    proc = subprocess.Popen([driver, "--port", str(driver_port)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def call(method, path, body=None):
        request = urllib.request.Request("http://127.0.0.1:%d%s" % (driver_port, path), method=method,
                                         data=None if body is None else json.dumps(body).encode(),
                                         headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(request, timeout=60) as r:
                return json.loads(r.read())["value"]
        except urllib.error.HTTPError as e:
            raise RuntimeError("%s: %s" % (path, e.read().decode(errors="replace")[:400]))

    options = {"args": ["-headless"], "prefs": {
        "network.dns.localDomains": "lms.kmooc.kr",   # 이 이름을 이 컴퓨터로 찾아오게 한다
        "media.autoplay.default": 0,                   # 소리 있는 자동 재생 허용(설명서에서 안내하는 설정과 같다)
        "media.autoplay.blocking_policy": 0,
        "media.volume_scale": "0.0",
    }}
    if os.environ.get("FIREFOX"):
        options["binary"] = os.environ["FIREFOX"]
    session = None
    try:
        for _ in range(40):
            try:
                call("GET", "/status")
                break
            except OSError:
                time.sleep(0.25)
        created = call("POST", "/session", {"capabilities": {"alwaysMatch": {
            "acceptInsecureCerts": True, "unhandledPromptBehavior": "accept", "moz:firefoxOptions": options}}})
        session = "/session/" + created["sessionId"]
        print("브라우저: Firefox/" + created["capabilities"]["browserVersion"])
        addon = os.path.join(tmp, "extension.xpi")
        shutil.make_archive(os.path.join(tmp, "extension"), "zip", copy_extension(tmp))
        os.rename(os.path.join(tmp, "extension.zip"), addon)
        print("확장 프로그램:", call("POST", session + "/moz/addon/install", {"path": addon, "temporary": True}))
        call("POST", session + "/url", {"url": url})
        deadline = time.time() + WAIT
        while time.time() < deadline and not finished(log):
            try:
                call("GET", session + "/title")   # 떠 있는 확인 창이 있으면 이 요청이 "확인"을 누른다
            except RuntimeError:
                pass
            time.sleep(0.5)
    finally:
        if session:
            try:
                call("DELETE", session)
            except (RuntimeError, OSError):
                pass
        proc.terminate()
        proc.wait(timeout=20)


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("chrome", "firefox"):
        sys.exit(__doc__)
    out = os.path.abspath(sys.argv[2])
    os.makedirs(out, exist_ok=True)
    log = os.path.join(out, "server.log")
    port = free_port()
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        media = os.path.join(tmp, "clip.wav")
        with wave.open(media, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(44100)
            w.writeframes(b"\0\0" * 44100 * 3)   # 3초 무음
        cert, key = os.path.join(tmp, "cert.pem"), os.path.join(tmp, "key.pem")
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj",
                        "/CN=lms.kmooc.kr", "-keyout", key, "-out", cert], check=True, stderr=subprocess.DEVNULL)
        # 크롬은 443 포트를 흉내 서버로 돌리고, Firefox는 주소에 포트를 적는다.
        origin = "https://lms.kmooc.kr" + ("" if sys.argv[1] == "chrome" else ":%d" % port)
        env = dict(os.environ, MOCK_ORIGIN=origin, MOCK_CERT=cert, MOCK_KEY=key)
        with open(log, "w") as f:
            server = subprocess.Popen([sys.executable, "-u", os.path.join(TESTS, "mock_server.py"), str(port), media],
                                      stdout=f, stderr=subprocess.DEVNULL, env=env)
        try:
            time.sleep(1)
            url = origin + "/mod/vod/viewer.php?id=101&autoplay=1"
            (run_chrome if sys.argv[1] == "chrome" else run_firefox)(tmp, port, url, log)
        finally:
            server.terminate()
    # 확장 프로그램은 이어 보기 확인 창을 대신 눌러 주지 않으므로 그 항목은 뺀다.
    sys.exit(subprocess.call([sys.executable, os.path.join(TESTS, "check_server_log.py"), log, "--no-resume"]))


if __name__ == "__main__":
    main()
