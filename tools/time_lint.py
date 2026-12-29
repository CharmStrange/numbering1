#!/usr/bin/env python3
"""대사의 시간 단어와 재생 시점의 시간대가 맞는지 정적으로 검사한다 (경고만. 과거 회상은 사람이 가려낸다).

재생 시점을 아는 대사만 검사한다:
  이벤트  day_start/week_start = 낮(아침)   night/week_end = 저녁·밤
  행동    conditions에 time이 있으면 그 시간대
  장면표  장면의 if에 time이 있으면 그 시간대
아침 단어는 저녁 시점에서, 저녁 단어는 낮 시점에서 경고한다. 사용: python3 time_lint.py <프로젝트 resources 폴더>
"""
import glob
import json
import os
import re
import sys

root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "resources")
MORNING = ["아침", "오전"]
EVENING = ["저녁", "밤", "노을", "해 질", "야근 뒤", "새벽"]
ctx = {}   # dialogue id -> set of (시간대, 출처)


def add(dialogue, time_id, src):
    if dialogue:
        ctx.setdefault(dialogue, set()).add((time_id, src))


def cond_time(conds):
    for c in conds or []:
        if isinstance(c, dict) and c.get("type") == "time" and not c.get("not"):
            return c.get("value")
    return None


events = json.load(open(os.path.join(root, "events/week_events.json"), encoding="utf-8"))
phase = {"day_start": "day", "week_start": "day", "night": "evening", "week_end": "evening"}
for e in events:
    t = phase.get(e.get("trigger"))
    if t:
        add(e.get("dialogue"), t, "event " + e["id"])
        for v in e.get("variants", []):
            add(v.get("id"), t, "event " + e["id"])

actions = json.load(open(os.path.join(root, "actions/actions.json"), encoding="utf-8"))
for a in actions:
    t = cond_time(a.get("conditions"))
    if t:
        add(a.get("dialogue"), t, "action " + a["id"])
        for s in a.get("dialogues", []):
            add(s.get("id"), t, "action " + a["id"])
        for s in a.get("flavor", []):
            add(s.get("id"), t, "action " + a["id"])
    else:
        for s in a.get("dialogues", []):
            st = cond_time(s.get("if"))
            if st:
                add(s.get("id"), st, "action " + a["id"])

scenes = json.load(open(os.path.join(root, "locations/scenes.json"), encoding="utf-8"))
for key, val in scenes.items():
    for s in val.get("scenes", []):
        st = cond_time(s.get("if"))
        if st:
            add(s.get("id"), st, "scene " + key)

warn = 0
for dialogue, places in sorted(ctx.items()):
    path = os.path.join(root, "dialogues", dialogue + ".json")
    if not os.path.exists(path):
        continue
    data = json.load(open(path, encoding="utf-8"))
    lines = data["lines"] if isinstance(data, dict) else data
    for time_id, src in sorted(places):
        bad = MORNING if time_id == "evening" else EVENING
        for i, line in enumerate(lines, 1):
            text = str(line.get("text", ""))
            hit = [w for w in bad if w in text]
            if hit:
                warn += 1
                print("경고  %-26s #%d  %s 시점(%s)에 %s: %s" % (dialogue, i, "저녁" if time_id == "evening" else "낮", src, "/".join(hit), text[:40].replace("\n", " ")))
print("time_lint: 경고 %d건 (재생 시점을 아는 대사 %d개 검사)" % (warn, len(ctx)))
