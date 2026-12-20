import {createClient} from '@supabase/supabase-js';
import {execFileSync} from 'node:child_process';
import {randomUUID,randomBytes} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
import {chromium} from 'playwright-core';
import {authConfig} from '../../../Audit SI/portal-auth-config.js';
if(!process.argv.includes('--allow-fixtures'))throw Error('Use --allow-fixtures to create and remove temporary QA records.');
const cli='C:/Program Files/nodejs/node_modules/supabase/dist/supabase.js';
function query(sql){const raw=execFileSync(process.execPath,[cli,'db','query','--linked',sql],{encoding:'utf8',stdio:['ignore','pipe','pipe'],maxBuffer:3e6});return JSON.parse(raw.slice(raw.indexOf('{'))).rows;}
const nonce=Date.now().toString().slice(-6),npms=[1,2,3,4].map(n=>'996'+nonce+n),cls='RESUME-QA-'+nonce,id=randomUUID();
const outline=JSON.parse(await readFile('../Audit SI/tmp/cisa-resume/outline.json','utf8')).domains.flatMap(d=>d.chapters.flatMap(c=>c.sections.map(s=>s.id)));
const clients=npms.map(()=>createClient(authConfig.url,authConfig.anonKey,{auth:{persistSession:false,autoRefreshToken:false}}));
let users=[],problem;const passwords=npms.map(()=>randomBytes(28).toString('base64url'));
async function load(client,target){const r=await client.rpc('portal_resume_load',{p_assignment_id:id,...(target?{p_student_id:target}:{})});if(r.error)throw r.error;return r.data;}
async function save(client,revision,sections,images={},mutation=randomUUID()){
 const r=await client.functions.invoke('portal-resume',{body:{assignment_id:id,revision,mutation_id:mutation,sections,images}});
 if(r.error){let detail;try{detail=await r.error.context?.json();}catch{}return {error:detail?.error||r.error.message};}return {...r.data,mutation};
}
try{
 query(`begin; insert into npm_whitelist(npm,full_name,class) values ${npms.map((n,i)=>`('${n}','TEMP RESUME QA ${i}','${i===2?cls+'-OTHER':cls}')`).join(',')}; insert into portal_assignments(id,slug,title,description,classes,due_at,published,kind,resume_outline) values('${id}','__resume_qa_${nonce}','TEMP RESUME QA','Temporary fixture',array['${cls}'],now()+interval '1 hour',true,'resume','${JSON.stringify(outline)}'); commit;`);
 for(let i=0;i<clients.length;i++){const r=await clients[i].auth.signUp({email:npms[i]+'@npm.app',password:passwords[i]});if(r.error)throw r.error;assert.ok(r.data.session);users.push(r.data.user.id);}
 query(`begin; update profiles set is_admin=true where id='${users[3]}'; update npm_whitelist set class='admin' where npm='${npms[3]}'; commit;`);
 const[a,b,outsider,admin]=clients;
 assert.equal((await load(a)).revision,0);assert.deepEqual((await load(a)).sections,{});
 const listed=await a.rpc('portal_assignment_list');if(listed.error)throw listed.error;assert.equal(listed.data.tasks.find(t=>t.id===id).kind,'resume');
 assert.equal((await a.rpc('portal_assignment_can_submit',{p_assignment:id})).data,false);
 assert.ok((await b.rpc('portal_resume_load',{p_assignment_id:id,p_student_id:users[0]})).error);
 assert.ok((await outsider.rpc('portal_resume_load',{p_assignment_id:id})).error);
 assert.ok((await a.from('portal_resume_documents').select('*')).error);
 assert.ok((await a.rpc('portal_resume_save_internal',{p_assignment_id:id,p_student_id:users[1],p_revision:0,p_mutation:randomUUID(),p_sections:{},p_images:{},p_used_images:[]})).error);
 const first=await save(a,0,{'1.1.1':{html:'<p>Konsep audit <b>penting</b>.</p><script>window.BAD=1</script>'}});assert.equal(first.revision,1,first.error);
 const stored=await load(a);assert.match(stored.sections['1.1.1'].html,/<b>penting<\/b>/);assert.doesNotMatch(stored.sections['1.1.1'].html,/script|window.BAD/);
 assert.deepEqual((await load(b)).sections,{});
 assert.match((await save(a,0,{'1.1.1':{html:'<p>Stale</p>'}})).error,/CONFLICT/);
 assert.match((await save(a,1,{'1.1.1':{html:'A'.repeat(1001)}})).error,/1.000/);
 assert.match((await save(a,1,{'9.9.9':{html:'unknown'}})).error,/Subbab/);
 assert.equal((await load(a)).revision,1);
 const emoji=await save(a,1,{'1.1.1':{html:'<p>'+'👩‍💻'.repeat(1000)+'</p>'}});assert.equal(emoji.revision,2,emoji.error);
 const tiny=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=','base64');
 const image=n=>{const bytes=Buffer.concat([tiny,Buffer.alloc(n-tiny.length)]);return {mime:'image/png',bytes:1,dataUrl:'data:image/png;base64,'+bytes.toString('base64')};};
 const ids=[randomUUID(),randomUUID(),randomUUID()],images=Object.fromEntries(ids.map(i=>[i,image(1000000)]));const sections={'1.1.1':{html:'<p>Diagram audit</p>'+ids.map(i=>`<p><img data-image-id="${i}" data-width="50" data-align="right" onerror="window.BAD=1"></p>`).join('')}};
 const pictures=await save(a,2,sections,images);assert.equal(pictures.revision,3,pictures.error);
 const afterImages=await load(a);assert.equal(Object.values(afterImages.images).reduce((n,i)=>n+i.bytes,0),3000000);assert.doesNotMatch(afterImages.sections['1.1.1'].html,/onerror|window.BAD/);
 const extra=randomUUID(),extraSections={'1.1.1':{html:sections['1.1.1'].html+`<img data-image-id="${extra}">`}};
 assert.match((await save(a,3,extraSections,{[extra]:image(tiny.length)})).error,/3 MB/);
 assert.equal((await load(a)).revision,3);assert.equal(Object.keys((await load(a)).images).length,3);
 assert.match((await save(a,3,extraSections,{[extra]:image(1000001)})).error,/1 MB/);
 assert.ok((await outsider.functions.invoke('portal-resume',{body:{assignment_id:id,revision:0,mutation_id:randomUUID(),sections:{},images:{}}})).error);
 const progress=await admin.rpc('admin_portal_resume_progress',{p_assignment_id:id,p_class:cls});if(progress.error)throw progress.error;assert.equal(progress.data.students.find(s=>s.npm===npms[0]).filled,1);assert.equal(progress.data.students.find(s=>s.npm===npms[1]).filled,0);
 assert.equal((await load(admin,users[0])).revision,3);assert.equal((await load(admin,users[0])).read_only,true);
 // A genuine retry remains idempotent, including after the deadline.
 const retried=await save(a,2,sections,images,pictures.mutation);assert.equal(retried.revision,3,retried.error);
 query(`update portal_assignments set due_at=clock_timestamp()-interval '1 minute' where id='${id}';`);
 assert.equal((await load(a)).read_only,true);assert.match((await save(a,3,{'1.1.1':{html:'Late'}})).error,/DEADLINE/);
 const lateRetry=await save(a,2,sections,images,pictures.mutation);assert.equal(lateRetry.revision,3,lateRetry.error);
 assert.equal((await load(a)).revision,3);
 if(process.argv.includes('--ui')){
  const browser=await chromium.launch({executablePath:'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true});
  try{
   const page=await browser.newPage({viewport:{width:1440,height:1000}});page.setDefaultTimeout(30000);const errors=[];page.on('pageerror',e=>errors.push(e.message));
   const portalUrl=process.env.PORTAL_RESUME_LIVE_URL||'https://audit-si.irfanradarma.my.id';
   await page.goto(portalUrl+'/?resume-qa='+nonce);await page.locator('#portal-login').click();await page.locator('#portal-npm').fill(npms[0]);await page.locator('#auth-submit').click();await page.locator('#portal-password').waitFor({state:'visible'});await page.locator('#portal-password').fill(passwords[0]);await page.locator('#auth-submit').click();await page.locator('#portal-name').waitFor({state:'visible'});await page.locator('#portal-tasks').click();
   const card=page.locator(`[data-task="${id}"]`);await card.locator('summary').click();await card.getByRole('tab',{name:'Kerjakan resume'}).click();const frame=page.frameLocator('.resume-frame');await frame.locator('#preview').waitFor({state:'visible'});assert.match(await frame.locator('#preview').innerText(),/Diagram audit/);assert.equal(await frame.locator('#preview img').count(),3);assert.equal(await frame.locator('#editor').getAttribute('contenteditable'),'false');
   // Reopen only this temporary fixture to exercise actual browser -> parent -> Edge -> DB saves.
   query(`update portal_assignments set due_at=clock_timestamp()+interval '1 hour' where id='${id}';`);
   await frame.locator('#edit-view').click();await frame.locator('button').filter({hasText:'Muat ulang versi server'}).click();await frame.locator('#editor[contenteditable=true]').waitFor();await frame.locator('#editor').fill('Real live browser autosave QA.');await frame.locator('#message').filter({hasText:'Tersimpan di server'}).waitFor();assert.equal((await load(a)).sections['1.1.1'].text,'Real live browser autosave QA.');assert.equal(Object.keys((await load(a)).images).length,0);assert.deepEqual(errors,[]);
   console.log('Real live portal browser: login, task accordion, account-bound iframe, saved images, deadline read-only and Edge autosave passed.');
  }finally{await browser.close();}
 }
 const anon=createClient(authConfig.url,authConfig.anonKey,{auth:{persistSession:false}});assert.ok((await anon.functions.invoke('portal-resume',{body:{assignment_id:id}})).error);
 console.log(JSON.stringify({ok:true,realEdgeAndDb:true,authAndClassIsolation:true,noCrossStudentReads:true,internalWritesDenied:true,autosave:true,serverSanitization:true,graphemeLimit1000:true,optimisticConflict:true,images1MB3MBAtomic:true,adminProgressAndReadOnly:true,serverDeadline:true,retryAfterDeadlineIdempotent:true}));
}catch(error){problem=error;}finally{
 query(`begin; delete from portal_assignments where id='${id}'; delete from auth.users where email in (${npms.map(n=>`'${n}@npm.app'`).join(',')}); delete from npm_whitelist where npm in (${npms.map(n=>`'${n}'`).join(',')}); commit;`);
 assert.equal(Number(query(`select count(*) from portal_assignments where id='${id}'`)[0].count),0);console.log('Temporary resume assignment, accounts, images and documents removed.');
 await Promise.allSettled(clients.map(c=>c.auth.signOut({scope:'local'})));
}
if(problem)throw problem;
