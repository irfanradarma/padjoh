"""Create SQL from private local case content. Does not connect to a database.

Usage: python scripts/operations/seed-portal-assignment-cases.py
Review tmp/portal-assignments/seed-cases.sql before applying it with the linked CLI.
The source narratives stay out of the public portal and Git repository.
"""
from pathlib import Path
import json

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'local-data/assignments/governance-improvement-cases.json'
OUTPUT=ROOT/'tmp/portal-assignments/seed-cases.sql'
ASSIGNMENT='61213000-0000-4000-8000-000000000001'
cases=json.loads(SOURCE.read_text(encoding='utf-8'))
assert sorted(c['variant'] for c in cases)==list(range(1,6))
def quote(value):return "'"+value.replace("'","''")+"'"
lines=['begin;']
for case in cases:
    assert len(case['sections'])>=5 and all(s.get('heading') and len(s.get('body',''))>100 for s in case['sections'])
    lines.append('insert into public.portal_assignment_cases(assignment_id,variant,title,sections) values ('+
      ','.join([quote(ASSIGNMENT),str(case['variant']),quote(case['title']),quote(json.dumps(case['sections'],ensure_ascii=False))+'::jsonb'])+
      ') on conflict(assignment_id,variant) do update set title=excluded.title,sections=excluded.sections;')
# Balanced initial distribution per class, including students not yet registered.
# Previously assigned cases never change when the roster changes.
lines.append(f"""insert into public.portal_assignment_allocations(assignment_id,npm,variant)
select '{ASSIGNMENT}',npm,(1+mod(row_number() over(partition by class order by npm)-1,5))::smallint
from public.npm_whitelist where class in ('7-Sisfo-2','7-Sisfo-4') on conflict do nothing;
update public.portal_assignments set published=true where id='{ASSIGNMENT}';
commit;""")
OUTPUT.parent.mkdir(parents=True,exist_ok=True)
OUTPUT.write_text('\n'.join(lines)+'\n',encoding='utf-8')
print(f'Prepared {len(cases)} variants; apply {OUTPUT.relative_to(ROOT)} deliberately.')
