#!/usr/bin/env python3
"""흉내 서버(mock_server.py)의 기록을 보고 다섯 편이 차례로 재생됐는지 판정한다.

사용: python3 check_server_log.py <server.log> [--wait 초] [--no-resume]
  --wait       마지막 영상(105)이 끝날 때까지 이만큼 기다린다(기본 0).
  --no-resume  이어 보기 확인 창을 대신 눌러 주지 않는 형태(확장 프로그램)일 때, 102번의 확인 창 항목을 뺀다.
통과하면 0, 아니면 1로 끝난다.
"""
import argparse
import re
import sys
import time

parser = argparse.ArgumentParser()
parser.add_argument("log")
parser.add_argument("--wait", type=float, default=0)
parser.add_argument("--no-resume", action="store_true")
args = parser.parse_args()


def read():
    try:
        with open(args.log, encoding="utf-8", errors="replace") as f:
            return f.read()
    except FileNotFoundError:
        return ""


deadline = time.time() + args.wait
while time.time() < deadline and "ev=ended id=105" not in read():
    time.sleep(0.5)
text = read()

checks = [("101번: 다음 영상보기 버튼을 누름", r"ev=nextclick id=101")]
if not args.no_resume:
    checks.append(("102번: 이어 보기 확인 창을 자동으로 확인", r"ev=resume-yes id=102"))
for i in (102, 103, 104, 105):
    checks.append(("%d번: 사람이 누르지 않아도 재생 시작" % i, r"ev=play id=%d\b" % i))
checks.append(("105번: 강좌 목록에서 찾아감(퀴즈 건너뜀)", r"serve viewer id=105"))
checks.append(("105번: 마지막 영상까지 재생", r"ev=ended id=105"))

failed = 0
for name, pattern in checks:
    ok = re.search(pattern, text) is not None
    failed += not ok
    print(("PASS  " if ok else "FAIL  ") + name)

# 끝까지 본 뒤에만 넘어갔는지: 다음 영상을 열기 전에 앞 영상의 ended 가 있어야 한다.
for a, b in ((101, 102), (102, 103), (103, 104), (104, 105)):
    end, serve = text.find("ev=ended id=%d" % a), text.find("serve viewer id=%d" % b)
    ok = 0 <= end < serve
    failed += not ok
    print(("PASS  " if ok else "FAIL  ") + "%d번이 끝난 뒤에 %d번을 엶" % (a, b))

# 다시 재생하면 카운트다운을 멈추고, 다시 끝까지 본 뒤에 넘어가야 한다.
replay, click = text.find("ev=replay id=101"), text.find("ev=nextclick id=101")
ok = 0 <= replay < text.rfind("ev=ended id=101") < click
failed += not ok
print(("PASS  " if ok else "FAIL  ") + "101번: 다시 재생하면 기다렸다가, 다시 끝난 뒤에 넘어감")
# 이어 보기로 재생하자마자 끝난 영상을 처음부터 다시 재생하면 안 된다.
end = text.find("ev=ended id=102")
ok = end >= 0 and "ev=play id=102" not in text[end:]
failed += not ok
print(("PASS  " if ok else "FAIL  ") + "102번: 끝난 영상을 다시 재생하지 않음")

print("결과: " + ("모두 통과" if not failed else "%d개 실패" % failed))
if failed:
    print("----- server.log -----")
    print(text)
sys.exit(1 if failed else 0)
