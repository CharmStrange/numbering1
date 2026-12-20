#!/usr/bin/env python3
"""계절 점검 도구 (Godot 없이 실행). 사용법: python3 tools/season_lint.py [resources 폴더]

1) 계절 말이 들어 있는데 계절 조건이 없는 대사 줄 찾기
2) 달(1~12)마다 장면표·행동의 장면 후보가 비는 곳 찾기
"""
import glob, json, os, re, sys

RES = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'resources')
SEASON_TYPES = ('season', 'month', 'climate')
COLD = re.compile(r'겨울|추[운위웠]|춥|차갑|차가운|쌀쌀|입김|서리|김장|난방|히터|외투|코트|목도리|장갑|해가 짧|연말|한파|첫눈|눈발|얼어|온기|따뜻한 (국|차|죽|커피)')
WARM = re.compile(r'여름|더위|덥[다고지]|무더|땀|선풍기|에어컨|매미|장마|벚꽃|단풍|낙엽|이슬|시원한')

def load(p):
    return json.load(open(p, encoding='utf-8'))

CAL_PATHS = [os.path.join(RES, 'calendar', 'calendar.json'), os.path.join(RES, '..', '..', 'calendar.json')]
cal = next((load(p) for p in CAL_PATHS if os.path.exists(p)), {})
SEASONS = cal.get('seasons') or {"spring": [3, 4, 5], "summer": [6, 7, 8], "autumn": [9, 10, 11], "winter": [12, 1, 2]}
TAGS = cal.get('month_tags') or {"1": ["cold", "snow"], "2": ["cold", "snow"], "3": ["cool"], "4": ["mild"], "5": ["mild"], "6": ["warm", "rainy"],
                                 "7": ["hot", "humid"], "8": ["hot", "humid"], "9": ["warm"], "10": ["mild"], "11": ["cold"], "12": ["cold"]}
# 날짜가 고정된 이야기(day_range, week_range)와 의도적으로 허용한 줄(tools/season_lint_ok.txt: 이름[번호])은 점검에서 뺀다
OK_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'season_lint_ok.txt')
ALLOW = set(open(OK_PATH, encoding='utf-8').read().split()) if os.path.exists(OK_PATH) else set()

def season_of(m):
    for k, v in SEASONS.items():
        if m in [int(x) for x in v]:
            return k
    return ''

def vals(c):
    return c['values'] if isinstance(c.get('values'), list) else ([c['value']] if 'value' in c else [])

def passes(conds, month):
    """계절 조건만 판정하고 나머지는 '통과'로 본다"""
    for c in conds or []:
        t = c.get('type')
        if t not in SEASON_TYPES:
            continue
        if t == 'season': ok = season_of(month) in [str(v) for v in vals(c)]
        elif t == 'month': ok = month in [int(v) for v in vals(c)]
        else: ok = any(str(v) in TAGS.get(str(month), []) for v in vals(c))
        if ok == bool(c.get('not', False)):
            return False
    return True

def gated(conds):
    return any(c.get('type') in SEASON_TYPES + ('day_range', 'week_range') for c in conds or [])

# ---- 장면 목록 모으기: (이름, 항목 목록)
pools = []
scenes = load(os.path.join(RES, 'locations', 'scenes.json'))
for k, v in scenes.items():
    pools.append(('scenes.json:' + k, v.get('scenes', [])))
for a in load(os.path.join(RES, 'actions', 'actions.json')):
    for key in ('dialogues', 'flavor'):
        if a.get(key):
            pools.append(('actions:%s.%s' % (a['id'], key), a[key]))
gated_ids, all_ids = set(), set()
for _, entries in pools:
    for e in entries:
        all_ids.add(e['id'])
        if gated(e.get('if')):
            gated_ids.add(e['id'])

# ---- 1) 대사 줄 점검
variant_keys = set(SEASONS) | {t for v in TAGS.values() for t in v}
problems = 0
print('== 1) 계절 말이 있는데 조건이 없는 줄')
for f in sorted(glob.glob(os.path.join(RES, 'dialogues', '*.json'))):
    name = os.path.basename(f)[:-5]
    if name.rsplit('.', 1)[-1] in variant_keys:      # 변형 파일 자체는 조건이 붙은 것으로 본다
        continue
    if name in gated_ids:
        continue
    has_variant = any(os.path.exists(os.path.join(RES, 'dialogues', '%s.%s.json' % (name, k))) for k in variant_keys)
    data = load(f)
    lines = data if isinstance(data, list) else data.get('lines', [])
    for i, l in enumerate(lines):
        t = l.get('text', '')
        m = COLD.search(t) or WARM.search(t)
        if m and not gated(l.get('if')) and not has_variant and '%s[%d]' % (name, i) not in ALLOW:
            problems += 1
            print('  %s[%d] "%s" -> %s' % (name, i, m.group(0), t[:50]))
print('  (%d건)' % problems)

# ---- 2) 달별 후보 점검
print('== 2) 달별로 계절 조건 때문에 후보가 모두 사라지는 곳')
empty = 0
for name, entries in pools:
    if not any(gated(e.get('if')) for e in entries):
        continue
    bad = [m for m in range(1, 13) if not any(passes(e.get('if'), m) for e in entries)]
    if bad:
        empty += 1
        print('  %s: %s월에 후보 없음' % (name, ','.join(map(str, bad))))
print('  (%d곳)' % empty)
