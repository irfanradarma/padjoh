const fs=require('node:fs');
const {execFileSync}=require('node:child_process');
const crypto=require('node:crypto');
const assert=require('node:assert/strict');
const {chromium}=require('playwright-core');

function query(sql){
  const out=execFileSync(process.execPath,['C:/Program Files/nodejs/node_modules/supabase/dist/supabase.js','db','query','--linked',sql],{encoding:'utf8',maxBuffer:1024*1024,stdio:['ignore','pipe','pipe']});
  return JSON.parse(out.slice(out.indexOf('{'))).rows;
}
const testNpm='998'+String(Date.now()).slice(-7);
const email=testNpm+'@npm.app';
const password=crypto.randomBytes(24).toString('base64url');
let browser;
(async()=>{
  query(`insert into public.npm_whitelist(npm,full_name,class) values ('${testNpm}','PORTAL LOGIN TEST','PORTAL-LOGIN-TEST');`);
  try{
    browser=await chromium.launch({executablePath:'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true});
    const page=await browser.newPage();
    const errors=[];page.on('pageerror',e=>errors.push(e.message));
    await page.goto('https://audit-si.irfanradarma.my.id/',{waitUntil:'networkidle'});
    await page.locator('#portal-login').click();
    await page.locator('#portal-npm').fill(testNpm);
    await page.locator('#auth-submit').click();
    await page.locator('#portal-confirm').waitFor({state:'visible'});
    await page.locator('#portal-password').fill(password);
    await page.locator('#portal-confirm').fill(password);
    await page.locator('#auth-submit').click();
    await page.locator('#portal-name').waitFor({state:'visible',timeout:30000});
    assert.equal(await page.locator('#portal-name').innerText(),'PORTAL LOGIN TEST');
    assert.equal(new URL(page.url()).hostname,'audit-si.irfanradarma.my.id');
    const profile=query(`select npm,name,class,is_admin from profiles where npm='${testNpm}'`);
    assert.equal(profile.length,1);assert.equal(profile[0].class,'PORTAL-LOGIN-TEST');assert.equal(profile[0].is_admin,false);
    await page.reload();await page.locator('#portal-name').waitFor({state:'visible'});
    await page.locator('#portal-logout').click();await page.locator('#portal-login').waitFor({state:'visible'});
    await page.locator('#portal-login').click();await page.locator('#portal-npm').fill(testNpm);await page.locator('#auth-submit').click();
    await page.locator('#portal-password').waitFor({state:'visible'});assert.equal(await page.locator('#confirm-fields').isVisible(),false);
    await page.locator('#portal-password').fill(password);await page.locator('#auth-submit').click();await page.locator('#portal-name').waitFor({state:'visible'});
    await page.locator('#portal-logout').click();await page.locator('#portal-login').waitFor({state:'visible'});
    // Check a real incoming student's registration gate without creating that student's account.
    await page.locator('#portal-login').click();await page.locator('#portal-npm').fill('4131230054');await page.locator('#auth-submit').click();await page.locator('#portal-confirm').waitFor({state:'visible'});
    await page.locator('#auth-back').click();await page.locator('#portal-npm').fill('99999999999999999999');await page.locator('#auth-submit').click();await page.getByText('NPM belum terdaftar.',{exact:false}).waitFor();
    assert.deepEqual(errors,[]);
    console.log(JSON.stringify({liveSignup:true,profileAndClass:true,nameInPortal:true,sessionRestore:true,logout:true,returningLogin:true,newStudentRegistrationGate:true,unknownNpmBlocked:true,errors}));
  }finally{
    if(browser)await browser.close();
    query(`begin; delete from auth.users where email='${email}'; delete from public.npm_whitelist where npm='${testNpm}' and full_name='PORTAL LOGIN TEST'; commit;`);
    const rows=query(`select (select count(*) from auth.users where email='${email}') auth_rows,(select count(*) from npm_whitelist where npm='${testNpm}') whitelist_rows,(select count(*) from profiles where npm='${testNpm}') profile_rows`);
    assert.deepEqual(rows,[{auth_rows:0,profile_rows:0,whitelist_rows:0}]);
    console.log('Temporary test account removed; no student passwords were set.');
  }
})().catch(error=>{console.error(error.message);process.exitCode=1;});
