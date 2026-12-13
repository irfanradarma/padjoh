const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process'),{pathToFileURL}=require('node:url'),{chromium}=require('playwright-core');
function query(sql){const out=execFileSync(process.execPath,['C:/Program Files/nodejs/node_modules/supabase/dist/supabase.js','db','query','--linked',sql],{encoding:'utf8',maxBuffer:5e6,stdio:['ignore','pipe','pipe']});return JSON.parse(out.slice(out.indexOf('{'))).rows;}
const root=path.resolve(__dirname, '../../../Audit SI'),nonce=Date.now(),adminId='staradmin'+nonce,aId='stara'+nonce,bId='starb'+nonce,pendingId='starp'+nonce,classA='STAR-QA-A-'+nonce,classB='STAR-QA-B-'+nonce;
const password=crypto.randomBytes(24).toString('base64url');let browser,server;
(async()=>{
 const {authConfig:c}=await import(pathToFileURL(path.join(root,'portal-auth-config.js')).href);
 const rpc=async(name,args,token)=>{const r=await fetch(c.url+'/rest/v1/rpc/'+name,{method:'POST',headers:{apikey:c.anonKey,'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},body:JSON.stringify(args||{})});const body=await r.text();return {status:r.status,body:body?JSON.parse(body):null};};
 const signup=async npm=>{const r=await fetch(c.url+'/auth/v1/signup',{method:'POST',headers:{apikey:c.anonKey,'Content-Type':'application/json'},body:JSON.stringify({email:npm+'@npm.app',password})});const d=await r.json();assert.ok(r.ok,JSON.stringify(d));return d;};
 const legacy=query('select count(*) n from public.stars')[0].n;
 query(`insert into npm_whitelist(npm,full_name,class) values('${adminId}','STAR ADMIN TEST','admin'),('${aId}','STAR STUDENT A','${classA}'),('${bId}','STAR STUDENT B','${classB}'),('${pendingId}','STAR UNREGISTERED TEST','${classA}');`);
 try{
  const ad=await signup(adminId),a=await signup(aId),b=await signup(bId);
  for(const [name,args] of [['admin_portal_activity',{p_class:classA}],['admin_portal_set_stars',{p_class:classA,p_npm:aId,p_meeting:2,p_stars:3}]]){
   assert.ok((await rpc(name,args)).status>=400);assert.ok((await rpc(name,args,a.access_token)).status>=400);
  }
  assert.ok((await rpc('portal_my_stars')).status>=400);
  for(const args of [{p_class:classB,p_npm:aId,p_meeting:1,p_stars:1},{p_class:classA,p_npm:aId,p_meeting:17,p_stars:1},{p_class:classA,p_npm:aId,p_meeting:1,p_stars:4},{p_class:classA,p_npm:aId,p_meeting:0,p_stars:1}])assert.ok((await rpc('admin_portal_set_stars',args,ad.access_token)).status>=400);
  assert.equal((await rpc('admin_portal_set_stars',{p_class:classA,p_npm:pendingId,p_meeting:2,p_stars:2},ad.access_token)).status,204);
  query(`update profiles set npm='${pendingId}' where id='${a.user.id}';`);assert.deepEqual((await rpc('portal_my_stars',{},a.access_token)).body,{});query(`update profiles set npm='${aId}' where id='${a.user.id}';`);
  const pre=await signup(pendingId);assert.deepEqual((await rpc('portal_my_stars',{},pre.access_token)).body,{'2':2});
  assert.deepEqual((await rpc('portal_my_stars',{},b.access_token)).body,{});
  const direct=await fetch(c.url+'/rest/v1/portal_meeting_stars?select=*',{headers:{apikey:c.anonKey,Authorization:'Bearer '+a.access_token}});assert.ok(direct.status>=400);
  server=http.createServer((req,res)=>{const p=new URL(req.url,'http://localhost').pathname;const file=path.join(root,decodeURIComponent(p==='/'?'/index.html':p));fs.readFile(file,(err,data)=>{if(err){res.writeHead(404).end();return;}res.setHeader('Content-Type',file.endsWith('.js')?'text/javascript':file.endsWith('.css')?'text/css':file.endsWith('.html')?'text/html':'application/octet-stream');res.end(data);});});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));const base=process.env.PORTAL_TEST_URL||'http://127.0.0.1:'+server.address().port+'/index.html';
  browser=await chromium.launch({executablePath:'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true});
  const errors=[],admin=await browser.newPage({viewport:{width:1440,height:960}});admin.on('pageerror',e=>errors.push(e.message));
  async function login(page,npm){await page.goto(base,{waitUntil:'networkidle'});await page.locator('#portal-login').click();await page.locator('#portal-npm').fill(npm);await page.locator('#auth-submit').click();await page.locator('#portal-password').waitFor({state:'visible'});await page.locator('#portal-password').fill(password);await page.locator('#auth-submit').click();await page.locator('#portal-name').waitFor({state:'visible'});}
  await login(admin,adminId);
  assert.equal(await admin.evaluate(()=>JSON.stringify(GANJIL_2026[1].praktikum)===JSON.stringify(GENAP_2026[1].praktikum)&&GENAP_2026[1].lain.every(item=>GANJIL_2026[1].lain.some(current=>current.href===item.href))),true);
  assert.equal(await admin.evaluate(()=>new URL(GANJIL_2026[1].slides[0].href).pathname.endsWith('/Slides/ganjil2026/02%20-%20IT%20Governance%20Audit.pptx')&&GENAP_2026[1].slides[0].href.includes('/Slides/2026/')),true);
  assert.equal(await admin.evaluate(()=>GANJIL_2026.filter(w=>w.num>2&&!w.exam).every(w=>!(w.slides?.length||w.praktikum?.length||w.lain?.length))),true);
  assert.ok((await admin.locator('#content-ganjil2026 tr[data-week="2"]').innerText()).includes('COBIT 2019 Design Toolkit'));
  await admin.locator('#admin-menu-toggle').click();await admin.locator('[data-view=activity]').click();await admin.locator('#activity-class option').filter({hasText:classA}).waitFor({state:'attached'});await admin.locator('#activity-class').selectOption(classA);await admin.locator('.activity-table').waitFor();
  assert.equal(await admin.locator('.activity-table tbody tr').count(),2);assert.equal(await admin.locator('.activity-table thead th').count(),18);
  async function setStars(n,v){const select=admin.locator(`select[data-npm="${aId}"][data-meeting="${n}"]`);await select.selectOption(String(v));await select.waitFor({state:'visible'});await admin.waitForFunction(()=>document.getElementById('activity-status').textContent.startsWith('Tersimpan'));assert.equal(await select.isDisabled(),false);}
  await setStars(2,1);await setStars(2,2);await setStars(2,3);await setStars(1,1);await setStars(16,2);
  assert.deepEqual((await rpc('portal_my_stars',{},a.access_token)).body,{'1':1,'2':3,'16':2});
  await admin.screenshot({path:'tmp/portal-activity-light.png'});
  await admin.getByRole('button',{name:'Ganti tema',exact:true}).click();await admin.waitForTimeout(650);await admin.screenshot({path:'tmp/portal-activity-dark.png'});await admin.getByRole('button',{name:'Ganti tema',exact:true}).click();
  await admin.locator('#activity-reload').click();await admin.locator('select[data-npm="'+aId+'"][data-meeting="2"]').waitFor();assert.equal(await admin.locator('select[data-npm="'+aId+'"][data-meeting="2"]').inputValue(),'3');
  await admin.locator('#activity-class').selectOption(classB);await admin.locator('tr[data-student="'+bId+'"]').waitFor();assert.equal(await admin.locator('tr[data-student="'+aId+'"]').count(),0);assert.equal(await admin.locator('.activity-table tbody tr').count(),1);
  await admin.locator('#activity-class').selectOption(classA);await admin.locator('tr[data-student="'+aId+'"]').waitFor();
  await admin.route('**/rest/v1/rpc/admin_portal_set_stars',r=>r.fulfill({status:500,contentType:'application/json',body:JSON.stringify({message:'QA save failure'})}),{times:1});
  await admin.locator('select[data-npm="'+aId+'"][data-meeting="2"]').selectOption('1');await admin.getByText('Gagal menyimpan: QA save failure',{exact:true}).waitFor();assert.equal(await admin.locator('select[data-npm="'+aId+'"][data-meeting="2"]').inputValue(),'3');
  const learner=await browser.newPage({viewport:{width:1366,height:900}});learner.on('pageerror',e=>errors.push(e.message));await login(learner,aId);
  await learner.locator('#content-ganjil2026 tr[data-week="2"] .portal-stars-badge').waitFor();assert.equal(await learner.locator('#content-ganjil2026 tr[data-week="2"] .portal-stars-badge').innerText(),'★★★');assert.equal(await learner.locator('#content-ganjil2026 tr[data-week="16"] .portal-stars-badge').innerText(),'★★');await learner.locator('#content-ganjil2026 tr[data-week="2"]').scrollIntoViewIfNeeded();await learner.screenshot({path:'tmp/portal-student-stars.png'});
  await learner.getByText('COBIT 2019 Design Toolkit',{exact:true}).first().waitFor();await learner.evaluate(()=>switchSemester('genap2026'));assert.equal(await learner.locator('#content-genap2026 .portal-stars-badge').count(),0);await learner.evaluate(()=>switchSemester('ganjil2026'));assert.equal(await learner.locator('#content-ganjil2026 tr[data-week="2"] .portal-stars-badge').innerText(),'★★★');
  await learner.setViewportSize({width:390,height:844});assert.equal(await learner.locator('#content-ganjil2026 .week-card[data-week="2"] .portal-stars-badge').innerText(),'★★★');await learner.locator('#content-ganjil2026 .week-card[data-week="2"]').scrollIntoViewIfNeeded();await learner.screenshot({path:'tmp/portal-student-stars-mobile.png'});
  await setStars(2,0);await learner.reload();await learner.locator('#content-ganjil2026 tr[data-week="1"] .portal-stars-badge').waitFor({state:'attached'});assert.equal(await learner.locator('#content-ganjil2026 [data-week="2"] .portal-stars-badge').count(),0);
  await learner.evaluate(()=>location.hash='/admin/activity');assert.equal(await learner.locator('#activity-workspace').isVisible(),false);
  await learner.locator('#portal-logout').click();await learner.locator('#portal-login').waitFor();assert.equal(await learner.locator('.portal-stars-badge').count(),0);
  await admin.setViewportSize({width:390,height:844});assert.equal(await admin.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true);await admin.evaluate(()=>scrollTo(0,0));await admin.screenshot({path:'tmp/portal-activity-mobile.png'});
  await admin.locator('#admin-menu-toggle').click();await admin.locator('[data-view=users]').click();await admin.locator('#admin-title').filter({hasText:'Manajemen Pengguna'}).waitFor();assert.equal(await admin.locator('#activity-workspace').isVisible(),false);
  assert.equal(query('select count(*) n from public.stars')[0].n,legacy);assert.deepEqual(errors,[]);
  console.log(JSON.stringify({materialsExact:true,futureWeeksHidden:true,adminOnly:true,ownStarsOnly:true,classIsolation:true,beforeSignupAward:true,rangeValidation:true,oneTwoThreeStars:true,deleteStars:true,persisted:true,failedSaveReverted:true,studentDesktop:true,studentMobile:true,archiveUnaffected:true,logoutClears:true,legacyStarsUnchanged:true,pageErrors:errors}));
 }finally{if(browser)await browser.close();if(server)server.close();query(`begin;delete from auth.users where email in ('${adminId}@npm.app','${aId}@npm.app','${bId}@npm.app','${pendingId}@npm.app');delete from npm_whitelist where npm in ('${adminId}','${aId}','${bId}','${pendingId}');commit;`);console.log('Temporary activity test data removed.');}
})().catch(e=>{console.error(e.stack||e.message);process.exitCode=1;});
