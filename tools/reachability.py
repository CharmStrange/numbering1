#!/usr/bin/env python3
"""도달 가능성 정적 점검 (Godot 실행 없음). 사용: python3 tools/reachability.py <프로젝트 루트(res://)>
데이터(JSON)의 조건과 효과, 스크립트(.gd)의 문자열을 훑어 "조건이 있는데 그걸 채울 방법이 없는" 곳을 찾는다.
시뮬레이션이 아니라 구조 분석이므로, 경고는 '의심'이다. 동적으로 만드는 플래그 이름은 스크립트 문자열 접두사로 근사한다."""
import json, os, re, sys, glob, collections

root = sys.argv[1] if len(sys.argv) > 1 else '.'
TOTAL_DAYS, WEEKS, SLOTS = 28, 4, 2
COND_KEYS = {'if', 'conditions', 'visible_if', 'requires', 'show_if', 'unlock', 'needs', 'gate'}
EFFECT_KEYS = {'effects', 'rewards', 'on_done'}
LIST_KEYS = {'scenes', 'dialogues', 'flavor', 'variants'}
AUTO_PREFIX = ('seen_scene_', 'scene_last_')

data = {}
for p in glob.glob(os.path.join(root, '**', '*.json'), recursive=True):
    try: data[p] = json.load(open(p, encoding='utf-8'))
    except Exception: pass
gd = ''.join(open(p, encoding='utf-8', errors='ignore').read() for p in glob.glob(os.path.join(root, '**', '*.gd'), recursive=True))
tscn = ''.join(open(p, encoding='utf-8', errors='ignore').read() for p in glob.glob(os.path.join(root, '**', '*.tscn'), recursive=True))
gd_literals = set(re.findall(r'"([A-Za-z0-9_]+)"', gd))
gd_prefixes = set(re.findall(r'"([a-z0-9_]+_)"\s*\+', gd))

conds = []      # (조건 dict, 출처, 같은 if 목록)
effects = []    # (효과 dict, 출처)
scene_lists = []  # (제목, 항목 목록, 출처)
def walk(o, src, key=None):
    if isinstance(o, dict):
        for k, v in o.items():
            if k in COND_KEYS and isinstance(v, list):
                group = [c for c in v if isinstance(c, dict) and 'type' in c]
                for c in group: conds.append((c, src, group))
            elif k in EFFECT_KEYS and isinstance(v, list):
                for e in v:
                    if isinstance(e, dict) and 'type' in e: effects.append((e, src))
            if k in LIST_KEYS and isinstance(v, list) and v and all(isinstance(x, dict) for x in v):
                scene_lists.append((k, v, src))
            walk(v, src, k)
    elif isinstance(o, list):
        for v in o: walk(v, src, key)
for p, d in data.items():
    if p.endswith(('visuals.json', 'speakers.json')): continue
    walk(d, os.path.relpath(p, root))

problems = collections.defaultdict(list)
def warn(section, msg):
    if msg not in problems[section]: problems[section].append(msg)

# 생산자 표
flag_set = collections.defaultdict(list)    # key -> 값 목록
clue_set, aff_pos, train_set, stat_set, res_set = set(), collections.defaultdict(int), set(), set(), set()
for e, src in effects:
    t = e['type']
    if t == 'flag': flag_set[e.get('key')].append(e.get('value', True))
    elif t == 'clue': clue_set.add(e.get('id'))
    elif t == 'affinity' and int(e.get('delta', 0)) > 0: aff_pos[e.get('id')] += int(e.get('delta', 0))
    elif t == 'train': train_set.add(e.get('name'))
    elif t == 'stat': stat_set.add(e.get('name'))
for p, d in data.items():   # 행동 id와 태그 (횟수 조건의 키)
    if isinstance(d, list):
        pass
action_ids, action_tags = set(), set()
for p, d in data.items():
    if p.endswith('actions.json') and isinstance(d, list):
        for a in d:
            if isinstance(a, dict):
                action_ids.add(a.get('id'))
                for tg in a.get('tags', []): action_tags.add(tg)
interaction_ids = set()
for p, d in data.items():
    if p.endswith('scenes.json') and isinstance(d, dict): interaction_ids |= set(d)

def flag_produced(key, value):
    if str(key).startswith(AUTO_PREFIX): return True
    if any(str(key).startswith(px) for px in gd_prefixes): return True
    if value in flag_set.get(key, []): return True
    return key in gd_literals and value is True   # 스크립트가 직접 켜는 경우

for c, src, group in conds:
    t = c['type']
    if t == 'flag':
        key, val = c.get('key'), c.get('value', True)
        if val is True and not flag_produced(key, True):
            warn('1) 요구하지만 켜는 곳이 없는 플래그', '%s  (%s)' % (key, src))
    elif t == 'clue':
        cid = c.get('id')
        if cid not in clue_set and cid not in gd_literals: warn('2) 요구하지만 얻는 곳이 없는 단서', '%s  (%s)' % (cid, src))
    elif t == 'clue_count_min':
        pre, need = c.get('prefix', ''), int(c.get('value', 1))
        have = len([x for x in clue_set if str(x).startswith(pre)])
        if have < need: warn('2) 요구하지만 얻는 곳이 없는 단서', '접두사 %s 단서 %d개 필요, 효과로 얻는 것 %d개  (%s)' % (pre, need, have, src))
    elif t == 'affinity_min':
        pid, need = c.get('id'), int(c.get('value', 0))
        if need > 10: warn('3) 능력치·호감도 범위', '호감도 %s ≥ %d (최대 10)  (%s)' % (pid, need, src))
        elif need > 0 and aff_pos.get(pid, 0) == 0: warn('3) 능력치·호감도 범위', '호감도 %s를 올리는 효과가 없음  (%s)' % (pid, src))
    elif t == 'stat_min':
        need = int(c.get('value', 0))
        if need > 10: warn('3) 능력치·호감도 범위', '능력치 %s ≥ %d (최대 10)  (%s)' % (c.get('name'), need, src))
        elif need > 1 and c.get('name') not in train_set | stat_set: warn('3) 능력치·호감도 범위', '능력치 %s를 올리는 효과가 없음  (%s)' % (c.get('name'), src))
    elif t == 'count_min':
        key, scope, need = str(c.get('key', '')), c.get('scope', 'total'), int(c.get('value', 1))
        if key.startswith('tag:'):
            if key[4:] not in action_tags: warn('4) 횟수 조건', '태그 %s를 가진 행동이 없음  (%s)' % (key, src))
        elif key not in action_ids: warn('4) 횟수 조건', '행동 %s가 없음  (%s)' % (key, src))
        cap = {'total': TOTAL_DAYS * SLOTS, 'week': 7 * SLOTS, 'day': SLOTS}.get(scope, TOTAL_DAYS * SLOTS)
        if need > cap: warn('4) 횟수 조건', '%s %s ≥ %d는 슬롯 수(%d)를 넘어 불가능  (%s)' % (key, scope, need, cap, src))
    elif t == 'inspected':
        iid = c.get('id')
        if iid not in interaction_ids and (iid or '') not in tscn and iid not in gd_literals:
            warn('5) 조사 기록', '%s: 장면표·씬·스크립트 어디에도 없음  (%s)' % (iid, src))
    elif t in ('day_range', 'week_range'):
        lo, hi = int(c.get('from', 1)), int(c.get('to', 9999))
        top = TOTAL_DAYS if t == 'day_range' else WEEKS
        if lo > top or hi < 1 or lo > hi: warn('6) 기간 조건', '%s %d~%d: 게임 기간(1~%d) 밖이거나 뒤집힘  (%s)' % (t, lo, hi, top, src))

# 같은 if 안의 모순
seen_groups = set()
for c, src, group in conds:
    if id(group) in seen_groups: continue
    seen_groups.add(id(group))
    fl = collections.defaultdict(set); times = set(); dtypes = set()
    for g in group:
        if g['type'] == 'flag': fl[g.get('key')].add(json.dumps(g.get('value', True)))
        elif g['type'] == 'time': times.add(g.get('value'))
        elif g['type'] == 'day_type': dtypes.add(g.get('value'))
    for k, vs in fl.items():
        if len(vs) > 1: warn('7) 한 조건 안의 모순', '플래그 %s가 서로 다른 값을 요구  (%s)' % (k, src))
    if len(times) > 1: warn('7) 한 조건 안의 모순', 'time이 %s를 동시에 요구  (%s)' % (sorted(map(str, times)), src))
    if len(dtypes) > 1: warn('7) 한 조건 안의 모순', 'day_type이 %s를 동시에 요구  (%s)' % (sorted(map(str, dtypes)), src))

# 장면 목록: 앞의 '항상 맞는 고정 항목'이 뒤를 가린다
for title, items, src in scene_lists:
    if not any('id' in x for x in items): continue
    for i, it in enumerate(items):
        always = (not it.get('random')) and not it.get('if') and not it.get('once') and not it.get('cooldown_days')
        if always and i < len(items) - 1:
            hidden = [str(x.get('id')) for x in items[i + 1:]]
            warn('8) 앞 항목이 뒤를 영원히 가림', '%s: %s는 조건·once가 없어 항상 선택됨 → %s는 나오지 않음  (%s)' % (title, it.get('id'), ', '.join(hidden), src))
            break

# 참고: 켜기만 하고 읽지 않는 플래그 (오타 후보)
read_flags = {c.get('key') for c, _, _ in conds if c['type'] == 'flag'}
unused = sorted(k for k in flag_set if k not in read_flags and k not in gd_literals and not str(k).startswith(AUTO_PREFIX))
if unused: problems['참고) 켜기만 하고 어디서도 읽지 않는 플래그 (오타 후보)'].append(', '.join(map(str, unused)))

print('조건 %d개, 효과 %d개, 장면 목록 %d개 분석' % (len(conds), len(effects), len(scene_lists)))
total = 0
for sec in sorted(problems):
    print('\n== %s (%d)' % (sec, len(problems[sec])))
    for m in problems[sec]: print('  -', m)
    if not sec.startswith('참고'): total += len(problems[sec])
print('\n의심 %d건' % total)
sys.exit(1 if total else 0)
