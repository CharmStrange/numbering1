#!/usr/bin/env python3
"""프로젝트 정적 점검 (Godot 실행 없음).  사용: python3 tools/project_audit.py <프로젝트 루트(res:// 에 해당)>
점검: JSON 파싱 / 대사 줄 형식 / 변형 파일의 기본본 / 표(씬·행동·이벤트)가 가리키는 대사 파일 / 조건·효과 type 지원 여부
GDScript 구문은 `pip install "gdtoolkit==4.*"` 후 `gdparse <파일>`로 따로 확인."""
import json, os, re, sys, glob, collections

root = sys.argv[1] if len(sys.argv) > 1 else '.'
J = lambda *p: glob.glob(os.path.join(root, *p), recursive=True)
problems = 0
def bad(msg):
    global problems; problems += 1; print('  ✗', msg)

data = {}
for p in J('**', '*.json'):
    try: data[p] = json.load(open(p, encoding='utf-8'))
    except Exception as e: bad('JSON 오류 %s: %s' % (os.path.relpath(p, root), e))
print('JSON %d개 읽음' % len(data))

dlg = {p: d for p, d in data.items() if os.sep + 'dialogues' + os.sep in p and not p.endswith('speakers.json')}
stems = {os.path.basename(p)[:-5] for p in dlg}
for p, d in dlg.items():
    n = os.path.basename(p)
    L = d.get('lines') if isinstance(d, dict) else d
    if not isinstance(L, list) or not L: bad('%s: 줄이 없음' % n); continue
    for i, l in enumerate(L):
        if not isinstance(l, dict): bad('%s #%d: 사전이 아님' % (n, i)); continue
        if not isinstance(l.get('text'), str) or not l['text'].strip(): bad('%s #%d: text 비어 있음/문자열 아님' % (n, i))
    m = re.match(r'(.+)\.(spring|summer|autumn|winter|cold|hot|rainy|\w+)$', n[:-5])
    if m and m.group(1) not in stems: bad('%s: 기본본(%s.json) 없음' % (n, m.group(1)))

refs = collections.defaultdict(set)
def walk(o, src, key=None):
    if isinstance(o, dict):
        for k, v in o.items(): walk(v, src, k)
    elif isinstance(o, list):
        for v in o: walk(v, src, key)
    elif isinstance(o, str) and key in ('id', 'dialogue', 'dialogue_id', 'intro', 'then'):
        refs[o].add(os.path.basename(src))
for p, d in data.items():
    if p not in dlg and not p.endswith(('visuals.json', 'speakers.json')): walk(d, p)
prefixes = ('flavor_', 'street_', 'river_', 'temple_', 'event_', 'end_', 'action_', 'hub_', 'store_', 'ramen_', 'bookstore_')
for r in sorted(refs):
    if r.startswith(prefixes) and r not in stems:
        bad('대사 파일 없음: %s (%s)' % (r, ', '.join(sorted(refs[r]))))

gs = J('**', 'gamestate.gd')
if gs:
    src = open(gs[0], encoding='utf-8').read()
    body = lambda fn: (re.search(r'func %s\(.*?\n(?=func |\Z)' % fn, src, re.S) or [''])[0]
    ct = set(re.findall(r'"([a-z_]+)"', body('_check_one'))); at = set(re.findall(r'"([a-z_]+)"', body('_apply_one')))
    def scan(o, key=None):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in ('if', 'requires', 'conditions') and isinstance(v, list):
                    for c in v:
                        if isinstance(c, dict) and c.get('type') not in ct and 'type' in c: bad('지원하지 않는 조건 type: %s' % c['type'])
                if k == 'effects' and isinstance(v, list):
                    for c in v:
                        if isinstance(c, dict) and c.get('type') not in at and 'type' in c: bad('지원하지 않는 효과 type: %s' % c['type'])
                scan(v, k)
        elif isinstance(o, list):
            for v in o: scan(v, key)
    for p, d in data.items():
        if not p.endswith(('visuals.json', 'speakers.json')): scan(d)
print('문제 %d건' % problems)
sys.exit(1 if problems else 0)
