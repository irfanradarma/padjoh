"""Check the delivered instruction/example against the actual COBIT source model."""
from pathlib import Path
import json
import re
import fitz

ROOT=Path(__file__).resolve().parents[2]
PORTAL=ROOT.parent/'Audit SI'
html=(PORTAL/'Externals/cobit-2019-core-model-explorer.html').read_text(encoding='utf-8')
model=json.JSONDecoder().raw_decode(html.split('const COBIT=',1)[1])[0]
codes=['EDM03','APO12','APO13','DSS04','DSS05']
practices=[p for o in model['objectives'] if o['id'] in codes for p in o['practices']]
actions=json.loads((ROOT/'scripts/generators/governance-assignment-actions.json').read_text(encoding='utf-8'))
assert len(practices)==27 and set(actions)=={p['id'] for p in practices}
assert sum(map(len,actions.values()))==161
for p in practices:assert len(actions[p['id']])==len(p['activities']),p['id']
doc=fitz.open(PORTAL/'Externals/assignments/contoh-laporan-it-governance.pdf')
text='\n'.join(page.get_text() for page in doc)
assert 'Penanggung jawab' not in text and 'Rencana implementasi dan evaluasi' not in text
assert not re.search(r'(?m)^Waktu\s*$',text)
compact=lambda value:re.sub(r'\s+','',value).lower()
full=compact(text)
for code,rows in actions.items():
    assert 'To-do-list|'+code in re.sub(r'\s+','',text),code
    for index,row in enumerate(rows,1):
        for cell in row:assert compact(cell) in full,(code,index,cell)
for page in doc:
    for b in page.get_text('blocks'):
        if b[6]==0:assert b[0]>=38 and b[2]<=558 and b[3]<825,b[:4]
content=(PORTAL/'portal-assignment-content.js').read_text(encoding='utf-8')
guide=(PORTAL/'Externals/assignments/panduan-it-governance.html').read_text(encoding='utf-8')
for item in [content,guide]:
    assert 'seluruh practice dan seluruh activities' in item
    assert 'minimal satu practice' not in item
    assert 'penanggung jawab berbasis peran' not in item
    assert 'urutan implementasi, trade-off' not in item
    assert 'Kolom penanggung jawab dan waktu tidak perlu dibuat' in item
    assert 'rencana implementasi dan evaluasi tidak perlu dibuat' in item
print(f'Materials passed: {len(doc)} PDF pages, all 27 practices/161 contextual activities and outputs, simplified columns, matching HTML instructions.')
