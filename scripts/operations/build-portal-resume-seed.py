"""Seed only the public outline, with publication deliberately left off."""
import json
from pathlib import Path
root=Path(__file__).resolve().parents[2]
data=json.loads((root.parent/'Audit SI/tmp/cisa-resume/outline.json').read_text(encoding='utf-8'))
ids=[s['id'] for d in data['domains'] for c in d['chapters'] for s in c['sections']]
assert len(ids)==125 and len(set(ids))==125
sql="begin;\nupdate public.portal_assignments set resume_outline='"+json.dumps(ids)+"'::jsonb where id='61220000-0000-4000-8000-000000000002' and kind='resume';\ncommit;\n"
(root/'supabase/migrations/20261220011000_portal_cisa_resume_outline.sql').write_text(sql,encoding='utf-8')
print('Prepared 125 section IDs; assignment remains unpublished.')
