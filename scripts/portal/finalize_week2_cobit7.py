"""Graft new native slides into the pristine deck; keep existing slide XML/styles intact."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from lxml import etree as E
import json, posixpath, re

WORK=Path(__file__).resolve().parents[2]/'tmp/cobit-week2'
P='http://schemas.openxmlformats.org/presentationml/2006/main'
R='http://schemas.openxmlformats.org/officeDocument/2006/relationships'
REL='http://schemas.openxmlformats.org/package/2006/relationships'
CT='http://schemas.openxmlformats.org/package/2006/content-types'
A='http://schemas.openxmlformats.org/drawingml/2006/main'
def xml(data):return E.fromstring(data)
def dump(node):return E.tostring(node,encoding='UTF-8',xml_declaration=True,standalone=True)
def relationship_part(part):return posixpath.join(posixpath.dirname(part),'_rels',posixpath.basename(part)+'.rels')
def order(pkg):
    rel={r.get('Id'):r.get('Target') for r in xml(pkg['ppt/_rels/presentation.xml.rels'])}
    return [(s, posixpath.normpath('ppt/'+rel[s.get('{'+R+'}id')])) for s in xml(pkg['ppt/presentation.xml']).find('{'+P+'}sldIdLst')]
with ZipFile(WORK/'source.pptx') as z:src={n:z.read(n) for n in z.namelist()}
with ZipFile(WORK/'candidate.pptx') as z:cand={n:z.read(n) for n in z.namelist()}
out=dict(src);mapped={};imported=[]

def import_part(part,force_new=False):
    if part in mapped:return mapped[part]
    if part in src and not force_new and (not part.startswith('ppt/media/') or cand[part]==src[part]):
        mapped[part]=part;return part
    dest=part
    if dest in out:
        dest=posixpath.join(posixpath.dirname(part),'cobit7-'+posixpath.basename(part))
    mapped[part]=dest
    out[dest]=cand[part];imported.append((part,dest))
    relpart=relationship_part(part)
    if relpart in cand:
        root=xml(cand[relpart])
        for r in root:
            if r.get('TargetMode')=='External':continue
            target=r.get('Target')
            absolute=target.lstrip('/') if target.startswith('/') else posixpath.normpath(posixpath.join(posixpath.dirname(part),target))
            target_dest=import_part(absolute)
            r.set('Target',posixpath.relpath(target_dest,posixpath.dirname(dest)))
        out[relationship_part(dest)]=dump(root)
    return dest

original=order(src);candidate=order(cand)
assert len(original)==61 and len(candidate)==69
new=[import_part(p,force_new=True) for _,p in candidate[20:28]]
presentation=xml(src['ppt/presentation.xml']);sldlist=presentation.find('{'+P+'}sldIdLst')
rels=xml(src['ppt/_rels/presentation.xml.rels'])
rid=max(int(r.get('Id')[3:]) for r in rels if re.fullmatch(r'rId\d+',r.get('Id')))+1
sid=max(int(s.get('id')) for s in sldlist)+1
for i,part in enumerate(new):
    relationship=E.SubElement(rels,'{'+REL+'}Relationship',Id=f'rId{rid+i}',Type=R+'/slide',Target=posixpath.relpath(part,'ppt'))
    slide=E.Element('{'+P+'}sldId',id=str(sid+i));slide.set('{'+R+'}id',f'rId{rid+i}')
    sldlist.insert(20+i,slide)
out['ppt/presentation.xml']=dump(presentation);out['ppt/_rels/presentation.xml.rels']=dump(rels)

types=xml(src['[Content_Types].xml']);candidate_types=xml(cand['[Content_Types].xml'])
overrides={e.get('PartName'):e.get('ContentType') for e in candidate_types if E.QName(e).localname=='Override'}
existing={e.get('PartName') for e in types if E.QName(e).localname=='Override'}
for part,dest in imported:
    content_type=overrides.get('/'+part)
    if content_type and '/'+dest not in existing:
        E.SubElement(types,'{'+CT+'}Override',PartName='/'+dest,ContentType=content_type);existing.add('/'+dest)
extensions={e.get('Extension') for e in types if E.QName(e).localname=='Default'}
for e in candidate_types:
    if E.QName(e).localname=='Default' and e.get('Extension') not in extensions:
        types.append(e);extensions.add(e.get('Extension'))
out['[Content_Types].xml']=dump(types)

# PowerPoint may recreate a vacant title placeholder when inserting a full-slide picture.
for part in new:
    root=xml(out[part])
    for shape in root.findall('.//{'+P+'}sp'):
        ph=shape.find('.//{'+P+'}ph')
        if ph is not None and ph.get('type')=='title' and not shape.xpath('.//a:t/text()',namespaces={'a':A}):
            shape.getparent().remove(shape)
    out[part]=dump(root)

# Update only native page-field cache values, leaving all original type and geometry untouched.
for number,(_,part) in enumerate(order(out),1):
    out[part]=re.sub(rb'(<a:fld\b[^>]*type="slidenum"[^>]*>.*?<a:t>)\d+(</a:t>)',lambda m:m[1]+str(number).encode()+m[2],out[part],flags=re.S)
if 'docProps/app.xml' in out:out['docProps/app.xml']=re.sub(rb'<Slides>\d+</Slides>',b'<Slides>69</Slides>',out['docProps/app.xml'])

def normalized_page(data):return re.sub(rb'(<a:fld\b[^>]*type="slidenum"[^>]*>.*?<a:t>)\d+(</a:t>)',rb'\1[PAGE]\2',data,flags=re.S)
for i,(_,part) in enumerate(original):
    current=order(out)[i if i<20 else i+8][1]
    assert normalized_page(src[part])==normalized_page(out[current]),(i+1,current)
for name in src:
    if name.startswith(('ppt/slideMasters/','ppt/slideLayouts/','ppt/theme/','ppt/media/')):assert src[name]==out[name],name
with ZipFile(WORK/'final.pptx','w',ZIP_DEFLATED) as z:
    for name,data in out.items():z.writestr(name,data)
with ZipFile(WORK/'final.pptx') as z:assert z.testzip() is None
report={'slides':69,'inserted_after':20,'inserted_range':[21,28],'original_slide_xml_preserved_except_page_fields':61,'original_masters_layouts_themes_media_unchanged':True,'imported_parts':len(imported)}
(WORK/'preservation-report.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
