// Explicit opt-in: isolated temporary class/users/assignment; cleanup in finally.
import {createClient} from '@supabase/supabase-js'
import {execFileSync} from 'node:child_process'
import {randomBytes,randomUUID,createHash} from 'node:crypto'
import {readFile} from 'node:fs/promises'
import path from 'node:path'
import {fileURLToPath,pathToFileURL} from 'node:url'
import assert from 'node:assert/strict'
if(!process.argv.includes('--allow-fixtures'))throw Error('This integration test creates temporary live fixtures. Review it, then opt in with --allow-fixtures.')
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..')
const {authConfig}=await import(pathToFileURL(path.resolve(root,'../Audit SI/portal-auth-config.js')))
const cli='C:/Program Files/nodejs/node_modules/supabase/dist/supabase.js'
function query(sql){const out=execFileSync(process.execPath,[cli,'db','query','--linked',sql],{cwd:root,encoding:'utf8',maxBuffer:3e6,stdio:['ignore','pipe','pipe']});return JSON.parse(out.slice(out.indexOf('{'))).rows}
const nonce=Date.now().toString().slice(-6),npmA='998'+nonce+'1',npmB='998'+nonce+'2',cls='PORTAL-TASK-QA-'+nonce,id=randomUUID(),paths=[]
const a=createClient(authConfig.url,authConfig.anonKey,{auth:{persistSession:false,autoRefreshToken:false}}),b=createClient(authConfig.url,authConfig.anonKey,{auth:{persistSession:false,autoRefreshToken:false}})
let uidA,uidB,problem,cleanupProblem
try{
 query(`begin; insert into npm_whitelist(npm,full_name,class) values('${npmA}','TASK QA TEMP A','${cls}'),('${npmB}','TASK QA TEMP B','${cls}'); insert into portal_assignments(id,slug,title,description,classes,due_at,published) values('${id}','__qa_${nonce}','TEMPORARY TEST','Integration fixture',array['${cls}'],now()+interval '1 hour',true); insert into portal_assignment_cases(assignment_id,variant,title,sections) select '${id}',v,'QA case','[{"heading":"Fixture","body":"Not teaching content"}]'::jsonb from generate_series(1,5) v; commit;`)
 for(const [client,npm] of [[a,npmA],[b,npmB]]){const {data,error}=await client.auth.signUp({email:npm+'@npm.app',password:randomBytes(28).toString('base64url')});if(error)throw error;assert.ok(data.session);if(client===a)uidA=data.user.id;else uidB=data.user.id}
 const listed=await a.rpc('portal_assignment_list');if(listed.error)throw listed.error;assert.equal(listed.data.tasks.length,1)
 const original=await a.rpc('portal_assignment_detail',{p_assignment_id:id,p_variant:null});if(original.error)throw original.error
 const attempted=await a.rpc('portal_assignment_detail',{p_assignment_id:id,p_variant:original.data.variant%5+1});assert.deepEqual(attempted.data,original.data)
 const bytes=await readFile(path.resolve(root,'../Audit SI/Externals/assignments/contoh-laporan-it-governance.pdf'))
 async function upload(){const key=`${uidA}/${id}/${randomUUID()}.pdf`;const result=await a.storage.from('portal-assignment-reports').upload(key,bytes,{contentType:'application/pdf',upsert:false});if(result.error)throw result.error;paths.push(key);return key}
 const key1=await upload();const submitted=await a.rpc('portal_assignment_submit',{p_assignment_id:id,p_path:key1,p_file_name:'qa-report.pdf'});if(submitted.error)throw submitted.error;assert.equal(submitted.data.submission.revision,1)
 assert.equal((await a.rpc('portal_assignment_submit',{p_assignment_id:id,p_path:key1,p_file_name:'qa-report.pdf'})).data.submission.revision,1)
 const signed=await a.storage.from('portal-assignment-reports').createSignedUrl(key1,60);if(signed.error)throw signed.error
 const downloaded=await fetch(signed.data.signedUrl,{signal:AbortSignal.timeout(20000)});assert.ok(downloaded.ok);const hash=x=>createHash('sha256').update(x).digest('hex');assert.equal(hash(Buffer.from(await downloaded.arrayBuffer())),hash(bytes))
 assert.ok((await b.storage.from('portal-assignment-reports').createSignedUrl(key1,60)).error,'Peer must not get signed URL')
 assert.ok((await b.rpc('portal_assignment_submit',{p_assignment_id:id,p_path:key1,p_file_name:'stolen.pdf'})).error)
 assert.equal((await b.rpc('portal_assignment_list')).data.tasks[0].submission,null)
 const key2=await upload();const replacement=await a.rpc('portal_assignment_submit',{p_assignment_id:id,p_path:key2,p_file_name:'qa-replacement.pdf'});if(replacement.error)throw replacement.error;assert.equal(replacement.data.submission.revision,2)
 const removed=await a.storage.from('portal-assignment-reports').remove([key1]);if(removed.error)throw removed.error
 query(`update portal_assignments set due_at=now()-interval '1 minute' where id='${id}';`)
 const lateKey=`${uidA}/${id}/${randomUUID()}.pdf`;const late=await a.storage.from('portal-assignment-reports').upload(lateKey,bytes,{contentType:'application/pdf',upsert:false});assert.ok(late.error,'Server deadline must reject new upload')
 const confirmed=await a.rpc('portal_assignment_submit',{p_assignment_id:id,p_path:key2,p_file_name:'qa-replacement.pdf'});if(confirmed.error)throw confirmed.error;assert.equal(confirmed.data.submission.revision,2)
 console.log(JSON.stringify({ok:true,realStorageUpload:true,downloadHashMatches:true,peerPdfDenied:true,peerSubmissionDenied:true,stableCase:true,replacement:true,retryIdempotent:true,lateUploadDenied:true}))
}catch(error){problem=error}finally{
 try{
  query(`begin; delete from portal_assignment_submissions where assignment_id='${id}'; delete from portal_assignment_allocations where assignment_id='${id}'; delete from portal_assignments where id='${id}'; commit;`)
  if(paths.length){const removed=await a.storage.from('portal-assignment-reports').remove(paths);if(removed.error)throw removed.error}
  query(`begin; delete from auth.users where email in ('${npmA}@npm.app','${npmB}@npm.app'); delete from npm_whitelist where npm in ('${npmA}','${npmB}') and class='${cls}'; commit;`)
  const remaining=query(`select (select count(*) from storage.objects where bucket_id='portal-assignment-reports' and name like '%/${id}/%')+(select count(*) from portal_assignments where id='${id}')+(select count(*) from npm_whitelist where class='${cls}') count`)
  assert.equal(Number(remaining[0].count),0);console.log('All temporary assignment, auth, roster, and storage fixtures removed.')
 }catch(error){cleanupProblem=error}
 await a.auth.signOut({scope:'local'});await b.auth.signOut({scope:'local'})
}
if(cleanupProblem)throw new Error('Fixture cleanup failed; inspect integration test IDs before retrying: '+cleanupProblem.message,{cause:cleanupProblem})
if(problem)throw problem
