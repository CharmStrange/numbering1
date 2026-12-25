#!/usr/bin/env python3
"""대사 품질 점검 (Godot 실행 없음). 사용: python3 tools/dialogue_lint.py <프로젝트 루트(res://)> [규칙 json]
규칙은 tools/dialogue_lint_rules.json. 종료 코드 1 = 오류(error)가 있음. 경고(warn)와 참고(info)는 종료 코드에 영향이 없다.

점검 항목
  오류  숫자 화자 id가 speakers.json에 없음 / 빈 text / 괄호·따옴표 짝 안 맞음 / 주인공(내레이션·speaker 0)이나 화자 이름표가 이름을 알기 전에 그 이름을 부르는 줄
  경고  한 줄이 너무 김 / 같은 인물의 호칭이 한 파일에 섞임 / 말줄임표 혼용 / BBCode로 읽힐 '[' / 공백 문제 / 화자 접두사('이름:')가 본문에 섞임
  참고  speakers.json 이름과 같은 문자열 화자(표 id를 쓰면 색·초상이 적용됨) / 장면표가 가리키지 않아 이름 공개 여부를 판정할 수 없는 파일"""
import json, os, re, sys, glob, collections

root = sys.argv[1] if len(sys.argv) > 1 else '.'
here = os.path.dirname(os.path.abspath(__file__))
rules_path = sys.argv[2] if len(sys.argv) > 2 else os.path.join(here, 'dialogue_lint_rules.json')
rules = json.load(open(rules_path, encoding='utf-8')) if os.path.exists(rules_path) else {}
MAX_WARN, MAX_ERR = int(rules.get('max_len_warn', 75)), int(rules.get('max_len_error', 120))
NAMES, GROUPS = rules.get('names', []), rules.get('alias_groups', [])
COND_KEYS = {'if', 'conditions', 'visible_if', 'requires', 'show_if', 'unlock', 'needs', 'gate'}
EFFECT_KEYS = {'effects', 'rewards', 'on_done'}
REF_KEYS = {'id', 'dialogue', 'dialogue_id', 'intro', 'then'}

issues = {'error': collections.defaultdict(list), 'warn': collections.defaultdict(list), 'info': collections.defaultdict(list)}
def report(level, section, msg):
    issues[level][section].append(msg)

# ---- 화자 표
table_ids, table_names = set(), {}
sp_path = os.path.join(root, rules.get('speakers_path', 'resources/dialogues/speakers.json'))
if os.path.exists(sp_path):
    for e in json.load(open(sp_path, encoding='utf-8')):
        table_ids.add(str(int(e['id'])) if isinstance(e['id'], (int, float)) else str(e['id']))
        table_names[e.get('name', '')] = str(e['id'])
else:
    print('※ speakers.json을 찾지 못해 숫자 화자 id 점검은 건너뜁니다: %s' % sp_path)

# ---- 대사 파일
files = {}
for p in glob.glob(os.path.join(root, '**', 'dialogues', '*.json'), recursive=True):
    n = os.path.basename(p)
    if n == 'speakers.json': continue
    try: d = json.load(open(p, encoding='utf-8'))
    except Exception: continue
    lines = d.get('lines') if isinstance(d, dict) else d
    if isinstance(lines, list): files[n[:-5]] = lines
base_of = lambda s: s.split('.')[0]

# ---- 장면표가 가리키는 대사의 조건 맥락 수집
contexts = collections.defaultdict(list)   # 대사 id -> [{"conds", "sets", "implied"}]
def conds_of(d):
    out = []
    for k in COND_KEYS:
        v = d.get(k)
        if isinstance(v, list): out += [c for c in v if isinstance(c, dict)]
    return out
def sets_of(d):
    out = set()
    for k in EFFECT_KEYS:
        v = d.get(k)
        if isinstance(v, list):
            for e in v:
                if isinstance(e, dict) and e.get('type') == 'flag' and e.get('value', True) is True: out.add(e.get('key'))
    return out
def walk(o, stack, implied):
    if isinstance(o, dict):
        for k, v in o.items():
            if k in REF_KEYS and isinstance(v, str) and base_of(v) in files:
                chain = [c for d in stack + [o] for c in conds_of(d)]
                contexts[base_of(v)].append({'conds': chain, 'sets': sets_of(o), 'implied': set(implied)})
        for k, v in o.items(): walk(v, stack + [o], implied)
    elif isinstance(o, list):
        implied = set(implied)
        for item in o:
            walk(item, stack, implied)
            # 조건 없는 고정 once 항목은 먼저 소진되므로, 뒤 항목에서는 그 항목이 켠 플래그가 켜져 있다고 볼 수 있다
            if isinstance(item, dict) and item.get('once') and not item.get('if') and not item.get('random'):
                implied |= sets_of(item)
for p in glob.glob(os.path.join(root, '**', '*.json'), recursive=True):
    if os.sep + 'dialogues' + os.sep in p or p.endswith(('visuals.json', 'speakers.json', 'dialogue_lint_rules.json')): continue
    try: walk(json.load(open(p, encoding='utf-8')), [], set())
    except Exception: pass

def satisfied(conds, rule):
    for c in conds:
        if c.get('not'): continue
        if c.get('type') == 'flag' and c.get('key') in rule['flags'] and c.get('value', True) is True: return True
        if c.get('type') == 'affinity_min' and c.get('id') == rule.get('affinity') and int(c.get('value', 0)) >= 1: return True
    return False
def name_regex(rule):
    return re.compile(r'(?<![가-힣])' + re.escape(rule['name']))
def mentions(rule, text, speaker):
    # 주인공이 아는 이름으로 쓰인 경우만 센다: 내레이션·주인공(0)의 본문, 또는 화자 이름표.
    # 다른 인물이 이름을 말해 주는 줄은 '소개'이므로 점검하지 않는다.
    rx = name_regex(rule)
    if isinstance(speaker, str) and speaker not in ('', '0') and rx.search(speaker): return True
    knower = speaker in ('', 0, 0.0, '0')
    if not knower: return False
    t = text
    for ph in rule.get('allow_phrases', []): t = t.replace(ph, '')
    for w in rule.get('not_words', []): t = t.replace(w, '')
    return bool(rx.search(t))

unref = set()
for stem, lines in sorted(files.items()):
    ctxs = contexts.get(base_of(stem), [])
    speakers_used = collections.defaultdict(list)   # 묶음 점검용 (조건 없는 줄만)
    texts = ' '.join(str(l.get('text', '')) for l in lines if isinstance(l, dict))
    if '...' in texts and '…' in texts: report('warn', '말줄임표 혼용(... 와 …)', stem)
    for i, l in enumerate(lines):
        where = '%s #%d' % (stem, i)
        if not isinstance(l, dict): continue
        text, sp, cond = l.get('text', ''), l.get('speaker', ''), [c for c in l.get('if', []) if isinstance(c, dict)] if isinstance(l.get('if'), list) else []
        if not isinstance(text, str) or not text.strip(): report('error', '빈 text', where); continue
        # 화자
        if isinstance(sp, (int, float)) and table_ids and str(int(sp)) not in table_ids:
            report('error', 'speakers.json에 없는 숫자 화자 id', '%s: %s' % (where, sp))
        if isinstance(sp, str) and sp in table_names:
            report('info', '표에 있는 이름을 문자열로 씀 (표 id로 쓰면 색·초상이 적용됨)', '%s → id %s' % (sp, table_names[sp]))
        if isinstance(sp, str) and sp and not cond: speakers_used[sp].append(i)
        # 길이
        if len(text) > MAX_ERR: report('error', '한 줄이 너무 김(>%d자)' % MAX_ERR, '%s: %d자' % (where, len(text)))
        elif len(text) > MAX_WARN: report('warn', '한 줄이 김(>%d자)' % MAX_WARN, '%s: %d자' % (where, len(text)))
        # 형식
        if text != text.strip() or '  ' in text: report('warn', '앞뒤 공백 또는 연속 공백', where)
        if sp == '' and re.match(r'^[가-힣A-Za-z0-9 ]{1,8}:\s', text): report('warn', '내레이션에 화자 접두사처럼 보이는 "이름:"', where)
        if text.count("'") % 2 or text.count('"') % 2: report('error', '따옴표 짝이 맞지 않음', '%s: %s' % (where, text[:30]))
        for a, b in (('(', ')'), ('「', '」'), ('『', '』'), ('“', '”'), ('‘', '’')):
            if text.count(a) != text.count(b): report('error', '괄호 짝이 맞지 않음 %s%s' % (a, b), '%s: %s' % (where, text[:30]))
        if '[' in text or ']' in text: report('warn', "'[' ']'가 있음 (대화창이 BBCode를 켰다면 태그로 읽힘)", '%s: %s' % (where, text[:30]))
        # 이름 공개
        for rule in NAMES:
            if not mentions(rule, text, sp): continue
            if any(c.get('type') == 'flag' and c.get('key') in rule['flags'] and c.get('value', True) is False and not c.get('not') for c in cond):
                report('error', '이름을 알기 전(플래그 false)에 이름을 부름', '%s: %s' % (where, rule['name'])); continue
            if satisfied(cond, rule): continue
            if not ctxs: unref.add(stem); continue
            bad = [c for c in ctxs if not (satisfied(c['conds'], rule) or set(rule['flags']) & (c['sets'] | c['implied']))]
            if bad: report('error', '이름 공개 전에 나올 수 있는 줄 (줄 if나 장면 조건에 %s 계열이 없음)' % '/'.join(rule['flags']), '%s: "%s" ← %d개 진입로 중 %d개' % (where, rule['name'], len(ctxs), len(bad)))
    # 호칭 묶음
    for g in GROUPS:
        used = sorted(set(speakers_used) & set(g['members']))
        if len(used) > 1:
            exempt = any(set(g.get('exempt_if_sets', [])) & c['sets'] for c in ctxs)
            if not exempt: report('warn', '같은 인물의 호칭이 한 파일에 섞임 (줄 if로 나뉘지 않음)', '%s: %s' % (stem, ', '.join(used)))

if unref: report('info', '장면표가 가리키지 않아 이름 공개 여부를 판정하지 못한 파일 (줄 if로만 판정함)', ', '.join(sorted(unref)))

total = {k: sum(len(v) for v in d.values()) for k, d in issues.items()}
print('대사 파일 %d개, 줄 %d개 점검' % (len(files), sum(len(v) for v in files.values())))
for level, title in (('error', '오류'), ('warn', '경고'), ('info', '참고')):
    for sec in sorted(issues[level]):
        items = issues[level][sec]
        if level == 'info' and sec.startswith('표에 있는'):
            c = collections.Counter(items)
            items = ['%s (%d줄)' % (k, v) for k, v in sorted(c.items())]
        print('\n[%s] %s (%d)' % (title, sec, len(items)))
        for m in items[:40]: print('  -', m)
        if len(items) > 40: print('  ... 외 %d건' % (len(items) - 40))
print('\n오류 %d / 경고 %d / 참고 %d' % (total['error'], total['warn'], total['info']))
sys.exit(1 if total['error'] else 0)
