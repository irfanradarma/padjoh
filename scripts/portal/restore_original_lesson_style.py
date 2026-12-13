"""Preserve original OOXML package; change only agenda text on slide 7."""
from pathlib import Path
from zipfile import ZipFile
from html import escape

ROOT = Path('../Audit SI')
SOURCE = ROOT / 'Slides/2026/01 - IT Governance Concept.pptx'
TARGET = ROOT / 'Slides/ganjil2026/01 - IT Governance Concept.pptx'
changes = {
    'IT Governance: Concept': 'Audit SI, Governance & Standards',
    'IT Governance: Audit Program': 'Audit Process & Governance Audit',
    'IS Acquisition, Development & Implementation I': 'IS Acquisition, Development & Implementation',
    'IS Acquisition, Development & Implementation II': 'Case Study: IS Acquisition & Implementation',
    'Basic of Data Analysis': 'Data Import, Export & Validation',
    'Risk and Control': 'Application Controls',
    'Parallel Simulation': 'Parallel Simulation & Reconciliation',
    'Substantive Testing': 'Substantive Testing: Sales Cycle',
    'Intro to SQL': 'SQL for Auditing',
    'Auditing with SQL': 'Electronic Workpapers & Audit Report',
}
with ZipFile(SOURCE) as src, ZipFile(TARGET, 'w') as dst:
    for member in src.infolist():
        payload = src.read(member.filename)
        if member.filename == 'ppt/slides/slide7.xml':
            for old, new in changes.items():
                before = ('<a:t>' + escape(old) + '</a:t>').encode()
                after = ('<a:t>' + escape(new) + '</a:t>').encode()
                assert payload.count(before) == 1, old
                payload = payload.replace(before, after)
        dst.writestr(member, payload)

with ZipFile(SOURCE) as src, ZipFile(TARGET) as dst:
    assert src.namelist() == dst.namelist()
    changed = [name for name in src.namelist() if src.read(name) != dst.read(name)]
    assert changed == ['ppt/slides/slide7.xml'], changed
    assert dst.testzip() is None
print({'output': str(TARGET), 'changed_parts': changed, 'other_parts_identical': len(src.namelist()) - 1})
