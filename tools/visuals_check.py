#!/usr/bin/env python3
"""visuals.json 점검 (Godot 없이). 사용법: python3 tools/visuals_check.py [story_pack 폴더]
- 색 문자열이 올바른지, 프로필 id가 화면 id와 맞는지, signs의 상호작용 id가 씬에 실제로 있는지 확인한다."""
import glob, json, os, re, sys
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
V = json.load(open(os.path.join(ROOT, 'resources', 'visuals', 'visuals.json'), encoding='utf-8'))
HEX = re.compile(r'^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$')
ids = {}
for f in glob.glob(os.path.join(ROOT, 'scenes', '**', '*.tscn'), recursive=True) + glob.glob(os.path.join(ROOT, '..', '*.tscn')):
    s = open(f, encoding='utf-8').read()
    ids[os.path.basename(f)[:-5]] = set(re.findall(r'interaction_id = &"([^"]*)"', s))
bad = 0
def err(m):
    global bad; bad += 1; print('  !', m)
for pid, p in V['profiles'].items():
    for k, c in p.get('palette', {}).items():
        if not HEX.match(c): err('%s palette.%s 색이 이상함: %s' % (pid, k, c))
    if pid in ids:
        for sid in p.get('signs', {}):
            if sid not in ids[pid]: err('%s signs에 없는 상호작용 id: %s' % (pid, sid))
        for iid in ids[pid]:
            if p.get('show_signs') and iid not in p.get('signs', {}): print('  (참고) %s: %s 간판 글자 없음' % (pid, iid))
for l in V.get('layers', []):
    if 'tint' in l and not HEX.match(l['tint']): err('layers tint 색이 이상함: %s' % l['tint'])
print('문제 %d건' % bad)
