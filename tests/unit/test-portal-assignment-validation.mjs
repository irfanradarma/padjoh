import assert from 'node:assert/strict'
import {validatePdf,validateExcel,submissionFiles,dueIsClosed} from '../../../Audit SI/portal-assignments.js'
import {readFile} from 'node:fs/promises'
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
const workbook=await readFile(new URL('../../../Audit SI/Externals/COBIT-2019-Design-Toolkit.xlsx',import.meta.url))
await validateExcel({name:'toolkit.xlsx',size:workbook.length,arrayBuffer:async()=>workbook})
await assert.rejects(()=>validateExcel(null),/Excel .xlsx/)
await assert.rejects(()=>validateExcel({name:'toolkit.xlsx',size:20971521}),/20 MB/)
await assert.rejects(()=>validateExcel({name:'fake.xlsx',size:10,arrayBuffer:async()=>Buffer.from('not excel')}),/bukan workbook/)
assert.equal(submissionFiles({pdf_path:'report.pdf',pdf_name:'R.pdf',pdf_size:10,excel_path:'toolkit.xlsx',excel_name:'T.xlsx',excel_size:20}).length,2)
console.log('Portal assignment checks passed: PDF/XLSX validation, two-file package, and WIB deadline boundary.')
