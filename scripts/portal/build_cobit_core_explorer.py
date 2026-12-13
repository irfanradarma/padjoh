"""Build a standalone COBIT 2019 explorer from the supplied, repository-owned PDF."""
from pathlib import Path
import fitz, re, json, hashlib, unicodedata

JOURNAL_ROOT=Path(__file__).resolve().parents[2]
ROOT=JOURNAL_ROOT.parent/'Audit SI'
SOURCE=ROOT/'Externals/COBIT_2019_Framework_Governance.pdf'
CACHE=(JOURNAL_ROOT/'tmp/cobit-explorer/cache');CACHE.mkdir(parents=True,exist_ok=True)
DOCUMENT=fitz.open(SOURCE)
OBJECTIVE=re.compile(r'(?:Governance|Management) Objective:\s*((?:EDM|APO|BAI|DSS|MEA)\d{2})\s*[\u2014\u2013-]\s*(.*?)\s*Focus Area:',re.S|re.I)
COMPONENT=re.compile(r'^([A-G])\.\s*Component:')
PRACTICE=re.compile(r'^((?:EDM|APO|BAI|DSS|MEA)\d{2}\.\d{2})\s+(.+)',re.S)
def clean(text):
    return unicodedata.normalize('NFKC',text or '').replace('\x00','').replace('\u00ad','')
def line(text):return ' '.join(clean(text).split())
def cache_page(index):
    target=CACHE/f'{index+1:03}.json'
    if target.exists():return json.loads(target.read_text(encoding='utf-8'))
    page=DOCUMENT[index];tables=[]
    for table in page.find_tables().tables:
        content=table.extract();rows=[]
        ys=sorted({round(v,2) for c in table.cells if c for v in [c[1],c[3]]})
        xs=sorted({round(v,2) for c in table.cells if c for v in [c[0],c[2]]})
        nearest=lambda values,value:min(range(len(values)),key=lambda n:abs(values[n]-value))
        for i,row in enumerate(table.rows):
            cells=[]
            for j,box in enumerate(row.cells):
                if not box:continue
                cells.append({'c':j,'text':clean(content[i][j]),'colspan':max(1,nearest(xs,box[2])-nearest(xs,box[0])),'rowspan':max(1,nearest(ys,box[3])-nearest(ys,box[1]))})
            rows.append({'cells':cells,'values':[clean(v) if v is not None else None for v in content[i]]})
        tables.append({'rows':rows,'bbox':list(table.bbox),'columns':table.col_count})
    headings=[]
    for block in page.get_text('dict')['blocks']:
        for item in block.get('lines',[]):
            text=clean(''.join(s['text'] for s in item['spans']))
            m=COMPONENT.match(text)
            if m:headings.append({'key':m[1],'text':text,'top':item['bbox'][1]-3,'bottom':item['bbox'][3]})
    headings.sort(key=lambda h:h['top'])
    data={'tables':tables,'headings':headings}
    target.write_text(json.dumps(data,ensure_ascii=False),encoding='utf-8')
    return data

starts=[]
for index,page in enumerate(DOCUMENT):
    match=OBJECTIVE.search(clean(page.get_text()))
    if match:starts.append({'id':match[1],'name':line(match[2]),'page':index+1,'index':index})
assert len(starts)==40,[(s['id'],s['page']) for s in starts]
data=[]
for oi,start in enumerate(starts):
    end=starts[oi+1]['index'] if oi+1<len(starts) else 302
    # MEA04 ends before the appendices. Component headers below delimit actual content.
    objective={k:start[k] for k in ['id','name','page']};objective['domain']=start['id'][:3]
    objective['components']={key:{'tables':[],'readings':[],'pages':[]} for key in 'ABCDEFG'}
    objective['overview']=[];active=None
    for index in range(start['index'],end):
        page=DOCUMENT[index];text=clean(page.get_text())
        if index>start['index'] and re.search(r'CHAPTER\s+5|5\.1\s+Appendix\s+A',text[:1200],re.I):break
        if 'Page intentionally left blank' in text:continue
        source=cache_page(index)
        for table in source['tables']:
            chunk=[];chunk_key=active
            def flush():
                if not chunk:return
                record={'page':index+1,'columns':table['columns'],'rows':list(chunk)}
                if chunk_key:objective['components'][chunk_key]['tables'].append(record)
                else:objective['overview'].append(record)
            for row in table['rows']:
                first=next((v for v in row['values'] if v),'')
                match=COMPONENT.match(first)
                if match:
                    flush();chunk=[];active=match[1];chunk_key=active
                chunk.append(row)
            flush()
        # Capture unboxed content too, especially services/infrastructure (component G).
        current=next((h['key'] for h in reversed(source['headings'])) ,active)
        boundaries=source['headings']
        if boundaries:
            for hi,head in enumerate(boundaries):
                bottom=boundaries[hi+1]['top'] if hi+1<len(boundaries) else 737
                raw=clean(page.get_text(clip=fitz.Rect(35,head['top'],578,bottom),sort=True)).strip()
                comp=objective['components'][head['key']]
                comp['readings'].append({'page':index+1,'text':raw})
            active=current
        elif active:
            raw=clean(page.get_text(clip=fitz.Rect(35,79,578,737),sort=True)).strip()
            objective['components'][active]['readings'].append({'page':index+1,'text':raw})
    # Description and purpose from cells, preserving complete wording.
    for table in objective['overview']:
        label=None
        for row in table['rows']:
            cells=[v for v in row['values'] if v]
            if not cells:continue
            if cells[0] in ['Description','Purpose']:label=cells[0].lower();continue
            if label:objective[label]=line(cells[0]);label=None
    practices=[];current=None;mode=None;level=None;cap_column=None
    for table in objective['components']['A']['tables']:
        for row in table['rows']:
            values=row['values'];first=values[0] or ''
            match=PRACTICE.match(first)
            if match and match[1].startswith(objective['id']+'.'):
                rest=clean(match[2]);split=re.match(r'(.+?\.)(?:\s+|$)(.*)',rest,re.S)
                current={'id':match[1],'name':line(split[1] if split else rest.split('\n')[0]).rstrip('.'),'description':line(split[2]) if split else '', 'metrics':clean(next((v for v in values[1:] if v),'')),'page':table['page'],'activities':[]}
                practices.append(current);mode=None;level=None;continue
            if first=='Activities':
                mode='activities';cap_column=next((i for i,v in enumerate(values) if v and 'Capability Level' in v),len(values)-1);continue
            if first.startswith(('Related Guidance','Governance Practice','Management Practice')):mode=None;continue
            if mode=='activities' and current and first and not COMPONENT.match(first):
                value=values[cap_column] if cap_column is not None and cap_column<len(values) else None
                if value and value.strip() in ['1','2','3','4','5']:level=int(value.strip())
                activity=re.match(r'^(\d+)\s*(?:\.\s*|\s+)(.*)',first,re.S)
                if activity:current['activities'].append({'number':int(activity[1]),'text':line(activity[2]),'level':level,'page':table['page']})
                elif current['activities']:current['activities'][-1]['text']+=' '+line(first)
    objective['practices']=practices
    for key,comp in objective['components'].items():
        comp['pages']=sorted({t['page'] for t in comp['tables']}|{t['page'] for t in comp['readings']})
    objective['endPage']=max(p for c in objective['components'].values() for p in c['pages'])
    data.append(objective)
    print(start['id'],len(practices),sum(len(p['activities']) for p in practices),flush=True)

report={'objectives':len(data),'domains':{d:sum(o['domain']==d for o in data) for d in ['EDM','APO','BAI','DSS','MEA']},'practices':sum(len(o['practices']) for o in data),'activities':sum(len(p['activities']) for o in data for p in o['practices']), 'issues':[]}
for obj in data:
    for key,c in obj['components'].items():
        if not c['readings']:report['issues'].append([obj['id'],key,'missing component'])
    if not obj.get('description') or not obj.get('purpose'):report['issues'].append([obj['id'],'overview','missing description/purpose'])
    raw='\n'.join(x['text'] for x in obj['components']['A']['readings'])
    expected=set(re.findall(r'\b'+obj['id']+r'\.\d{2}\b',raw))
    found={p['id'] for p in obj['practices']}
    if expected!=found:report['issues'].append([obj['id'],'practice coverage',sorted(expected-found),sorted(found-expected)])
    for p in obj['practices']:
        nums=[a['number'] for a in p['activities']]
        if not nums or nums!=list(range(1,max(nums)+1)):report['issues'].append([p['id'],'activity numbering',nums])
        if any(a['level'] is None for a in p['activities']):report['issues'].append([p['id'],'missing capability level'])
payload={'version':'COBIT 2019','source':'COBIT 2019 Framework: Governance and Management Objectives','copyright':'© 2018 ISACA. All rights reserved.','sourceSha256':hashlib.sha256(SOURCE.read_bytes()).hexdigest(),'objectives':data,'stats':{k:report[k] for k in ['objectives','domains','practices','activities']}}
(JOURNAL_ROOT/'tmp/cobit-explorer/data.json').write_text(json.dumps(payload,ensure_ascii=False),encoding='utf-8')
(JOURNAL_ROOT/'tmp/cobit-explorer/extraction-report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(report,ensure_ascii=False,indent=2))
assert not report['issues'],report['issues']
template=Path(__file__).with_name('cobit_core_explorer.template.html')
if template.exists():
    text=template.read_text(encoding='utf-8').replace('/*__COBIT_DATA__*/',json.dumps(payload,ensure_ascii=False).replace('</','<\\/'))
    target=ROOT/'Externals/cobit-2019-core-model-explorer.html';target.write_text(text,encoding='utf-8');print('WROTE',target,target.stat().st_size)
