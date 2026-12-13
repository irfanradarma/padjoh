// Opt-in real Storage test. All identities/data are temporary QA fixtures.
import {createClient} from '@supabase/supabase-js'
import {execFileSync} from 'node:child_process'
import {randomBytes,randomUUID,createHash} from 'node:crypto'
import {readFile} from 'node:fs/promises'
import path from 'node:path'
import {fileURLToPath,pathToFileURL} from 'node:url'
import assert from 'node:assert/strict'
if(!process.argv.includes('--allow-fixtures'))throw Error('Review this live fixture test and opt in with --allow-fixtures.')
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),portal=path.resolve(root,'../Audit SI')
const {authConfig}=await import(pathToFileURL(path.join(portal,'portal-auth-config.js')))
const cli='C:/Program Files/nodejs/node_modules/supabase/dist/supabase.js'
function query(sql){const raw=execFileSync(process.execPath,[cli,'db','query','--linked',sql],{cwd:root,encoding:'utf8',stdio:['ignore','pipe','pipe'],maxBuffer:3e6});return JSON.parse(raw.slice(raw.indexOf('{'))).rows}
const nonce=Date.now().toString().slice(-6),npms=[1,2,3].map(n=>'997'+nonce+n),cls='PORTAL-TEAM-QA-'+nonce,id=randomUUID(),team=randomUUID(),otherTeam=randomUUID(),keys=[]
const clients=npms.map(()=>createClient(authConfig.url,authConfig.anonKey,{auth:{persistSession:false,autoRefreshToken:false}})),[a,b,c]=clients
let problem,cleanupProblem
try{
 query(`begin; insert into npm_whitelist(npm,full_name,class) values ${npms.map((npm,n)=>`('${npm}','TEAM QA TEMP ${n+1}','${cls}')`).join(',')}; insert into portal_assignments(id,slug,title,description,classes,due_at,published,submission_mode) values('${id}','__team_qa_${nonce}','TEMPORARY TEAM TEST','Fixture',array['${cls}'],now()+interval '1 hour',true,'team'); insert into portal_assignment_cases select '${id}',v,'QA case','[{"heading":"Fixture","body":"Not teaching content"}]'::jsonb from generate_series(1,5)v; insert into portal_assignment_teams(id,assignment_id,class,number,variant) values('${team}','${id}','${cls}',1,3),('${otherTeam}','${id}','${cls}',2,4); insert into portal_assignment_team_members(team_id,assignment_id,npm) values('${team}','${id}','${npms[0]}'),('${team}','${id}','${npms[1]}'),('${otherTeam}','${id}','${npms[2]}'); commit;`)
 async function signup(i){const {data,error}=await clients[i].auth.signUp({email:npms[i]+'@npm.app',password:randomBytes(28).toString('base64url')});if(error)throw error;assert.ok(data.session)}
 await signup(0);await signup(2); // Member B has not registered yet.
 const task=async client=>{const r=await client.rpc('portal_assignment_list');if(r.error)throw r.error;return r.data.tasks.find(t=>t.id===id)}
 assert.equal((await task(a)).team.id,team);assert.equal((await task(c)).team.id,otherTeam)
 const detailA=await a.rpc('portal_assignment_detail',{p_assignment_id:id,p_variant:null});assert.equal(detailA.data.variant,3)
 const pdf=await readFile(path.join(portal,'Externals/assignments/contoh-laporan-it-governance.pdf')),excel=await readFile(path.join(portal,'Externals/COBIT-2019-Design-Toolkit.xlsx'))
 async function upload(client,ext,bytes){const key=`teams/${team}/${randomUUID()}.${ext}`;const r=await client.storage.from('portal-assignment-reports').upload(key,bytes,{contentType:ext==='pdf'?'application/pdf':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',upsert:false});if(r.error)throw r.error;keys.push(key);return key}
 const args=(p,x,rev)=>({p_assignment_id:id,p_team_id:team,p_pdf_path:p,p_pdf_name:'qa-report.pdf',p_excel_path:x,p_excel_name:'qa-toolkit.xlsx',p_expected_revision:rev})
 const p1=await upload(a,'pdf',pdf),missing=`teams/${team}/${randomUUID()}.xlsx`
 assert.ok((await a.rpc('portal_assignment_team_submit',args(p1,missing,0))).error);assert.equal((await task(a)).submission,null)
 const x1=await upload(a,'xlsx',excel),first=await a.rpc('portal_assignment_team_submit',args(p1,x1,0));if(first.error)throw first.error;assert.equal(first.data.submission.revision,1)
 await signup(1); // A new account inherits its already-submitted team's package.
 const teammate=await task(b);assert.equal(teammate.team.id,team);assert.equal(teammate.submission.pdf_path,p1);assert.equal(teammate.submission.excel_path,x1)
 const detailB=await b.rpc('portal_assignment_detail',{p_assignment_id:id,p_variant:5});assert.deepEqual(detailA.data,detailB.data)
 async function download(client,key,expected){const signed=await client.storage.from('portal-assignment-reports').createSignedUrl(key,60);if(signed.error)throw signed.error;const r=await fetch(signed.data.signedUrl,{signal:AbortSignal.timeout(20000)});assert.ok(r.ok);const hash=v=>createHash('sha256').update(v).digest('hex');assert.equal(hash(Buffer.from(await r.arrayBuffer())),hash(expected))}
 await download(b,p1,pdf);await download(b,x1,excel)
 assert.ok((await c.storage.from('portal-assignment-reports').createSignedUrl(p1,60)).error);assert.ok((await c.storage.from('portal-assignment-reports').createSignedUrl(x1,60)).error)
 assert.ok((await c.rpc('portal_assignment_team_submit',args(p1,x1,1))).error)
 const p2=await upload(b,'pdf',pdf),x2=await upload(b,'xlsx',excel)
 assert.ok((await b.rpc('portal_assignment_team_submit',args(p2,x2,0))).error);assert.equal((await task(a)).submission.revision,1)
 const replaced=await b.rpc('portal_assignment_team_submit',args(p2,x2,1));if(replaced.error)throw replaced.error;assert.equal(replaced.data.submission.revision,2)
 assert.equal((await task(a)).submission.excel_path,x2);await download(a,p2,pdf);await download(a,x2,excel)
 const old=await b.storage.from('portal-assignment-reports').remove([p1,x1]);if(old.error)throw old.error
 query(`update portal_assignments set due_at=now()-interval '1 minute' where id='${id}'`)
 const late=await a.storage.from('portal-assignment-reports').upload(`teams/${team}/${randomUUID()}.xlsx`,excel,{contentType:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'});assert.ok(late.error)
 const confirmed=await b.rpc('portal_assignment_team_submit',args(p2,x2,1));if(confirmed.error)throw confirmed.error;assert.equal(confirmed.data.submission.revision,2)
 console.log(JSON.stringify({ok:true,realPdfAndExcelUpload:true,partialPackageRejected:true,sharedStatus:true,memberJoiningAfterSubmitInherits:true,teammateDownloadsBothHashMatch:true,otherGroupDenied:true,staleWriteRejected:true,sharedReplacement:true,serverDeadline:true,retryIdempotent:true}))
}catch(error){problem=error}finally{
 try{
  query(`delete from portal_assignment_team_submissions where team_id in ('${team}','${otherTeam}');`)
  if(keys.length){const r=await a.storage.from('portal-assignment-reports').remove(keys);if(r.error)throw r.error}
  query(`begin; delete from portal_assignment_teams where assignment_id='${id}'; delete from portal_assignments where id='${id}'; delete from auth.users where email in (${npms.map(n=>`'${n}@npm.app'`).join(',')}); delete from npm_whitelist where class='${cls}' and npm in (${npms.map(n=>`'${n}'`).join(',')}); commit;`)
  const checks=query(`select (select count(*) from portal_assignments where id='${id}')+(select count(*) from storage.objects where bucket_id='portal-assignment-reports' and split_part(name,'/',2) in ('${team}','${otherTeam}'))+(select count(*) from npm_whitelist where class='${cls}') count`)
  assert.equal(Number(checks[0].count),0);console.log('All temporary team, account, roster, and binary Storage fixtures removed.')
 }catch(error){cleanupProblem=error}
 await Promise.allSettled(clients.map(client=>client.auth.signOut({scope:'local'})))
}
if(cleanupProblem)throw Error('Team fixture cleanup failed: '+cleanupProblem.message,{cause:cleanupProblem})
if(problem)throw problem
