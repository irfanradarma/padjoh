import assert from 'node:assert/strict'
import {validatePdf,dueIsClosed} from '../../../Audit SI/portal-assignments.js'
const file=(name,text)=>({name,size:text.length,slice:(a,b)=>new Blob([text.slice(a,b)])})
await validatePdf(file('laporan.PDF','%PDF-1.7\nreport'))
await assert.rejects(()=>validatePdf(null),/Pilih satu/)
await assert.rejects(()=>validatePdf(file('report.docx','%PDF-1.7')),/Pilih satu/)
await assert.rejects(()=>validatePdf(file('report.pdf','not-a-pdf')),/bukan PDF/)
await assert.rejects(()=>validatePdf(file('report.pdf','')),/bukan PDF/)
await assert.rejects(()=>validatePdf({name:'large.pdf',size:20971521}),/20 MB/)
assert.equal(dueIsClosed({due_at:null},0),false)
const due='2026-12-18T16:59:59Z'
assert.equal(dueIsClosed({due_at:due},Date.parse('2026-12-18T16:59:58Z')),false)
assert.equal(dueIsClosed({due_at:due},Date.parse(due)),false)
assert.equal(dueIsClosed({due_at:due},Date.parse(due)+1),true)
console.log('Portal assignment checks passed: PDF name, size, signature, and WIB deadline boundary.')
