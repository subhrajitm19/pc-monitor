/* Pairing, encryption and phone-list screens of the app. The PC page has its own: pc-page.cjs. Run after generating
   app/assets/index.html. Requires Playwright and Chromium. No real PC is contacted. SHOTS=folder saves pictures. */
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const {data}=require('./fixture.cjs');
const OLD='testfixture123456';
let failed=0;
async function check(name,fn){try{await fn();console.log('PASS',name)}catch(e){failed++;console.error('FAIL',name,'\n    '+String(e.message).split('\n').slice(0,12).join('\n    '))}}
const shot=async(p,name)=>{if(process.env.SHOTS)await p.screenshot({path:path.join(process.env.SHOTS,name+'.png')})};
async function app(b,secure,key,host='192.168.1.10'){
 const p=await b.newPage({viewport:{width:412,height:915}});p.errors=[];p.on('pageerror',e=>p.errors.push(e.message));
 const page=f=>pathToFileURL(path.resolve(__dirname,f)).href;
 // Written once from another page of the same origin: a setup script that runs at every load can find the storage empty.
 await p.goto(page('blank.html'));await p.evaluate(([key,host])=>localStorage.setItem('cfg3',JSON.stringify({mode:'lan',ts:{host:'',key},lan:{host,key},every:'1000',warn:75,hot:88,awake:true,vibrate:false,accent:'teal',design13:true,win:'120'})),[key,host]);
 await p.addInitScript(secure=>{
  window.calls=[];window.sec=secure;const log=n=>(...a)=>{calls.push([n,...a])};
  window.Native={fetch:log('fetch'),post:log('post'),scan:log('scan'),pair:log('pair'),pairConfirm:log('confirm'),pairCancel:log('cancel'),identify:log('identify'),setup:log('setup'),forget:log('forget'),keepAwake(){},tailscaleOn:()=>true,secure:()=>JSON.stringify(window.sec),adopt:k=>{calls.push(['adopt',k]);return true}};
  window.enc=v=>btoa(unescape(encodeURIComponent(typeof v==='string'?v:JSON.stringify(v))));
 },secure);
 await p.goto(page('../app/assets/index.html'));
 return p;
}
const text=p=>p.locator('#main').textContent(),calls=(p,n)=>p.evaluate(n=>calls.filter(c=>c[0]===n),n);
(async()=>{
 const b=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH||undefined,args:['--no-sandbox']});
 try{
  await check('An update hands the old key to Android and erases it from the page',async()=>{
   const p=await app(b,{state:'old',move:''},OLD);
   assert.deepEqual(await calls(p,'adopt'),[['adopt',OLD]]);
   assert.equal(await p.evaluate(k=>JSON.stringify({...localStorage}).includes(k),OLD),false);
   assert.equal((await p.evaluate(()=>JSON.stringify(calls.filter(c=>c[0]!=='adopt')))).includes(OLD),false,'and never passes it on');
   assert((await calls(p,'fetch')).some(c=>c[2]==='192.168.1.10'&&c[3]==='/sensors'),'it still connects');
   await p.evaluate(d=>onData('s:'+gen,200,enc(d)),data.sensors);
   await p.evaluate(()=>{sec={state:'on',key:'android',why:''};onSecure()});
   assert.match(await p.locator('#toast').textContent(),/Connection is now encrypted/);
   await p.reload();assert.equal((await calls(p,'adopt')).length,0,'only once');assert.deepEqual(p.errors,[]);
  });
  await check('While the connection is not encrypted, the home screen says so and why',async()=>{
   for(const [move,why,want] of [['oldhelper','',/Run Install\.bat from version 16\.5/],['failed','Port <b>8088</b>: test',/Port <b>8088<\/b>: test/],['full','',/10 phones/]]){
    const p=await app(b,{state:'old',move,why},'kept');await p.evaluate(d=>onData('s:'+gen,200,enc(d)),data.sensors);
    assert.match(await p.locator('#notsecure').textContent(),want);await shot(p,'app-not-encrypted-'+move);await p.close();
   }
   const p=await app(b,{state:'on',key:'android'},'kept');await p.evaluate(d=>onData('s:'+gen,200,enc(d)),data.sensors);
   assert.equal(await p.locator('#notsecure').count(),0);
  });
  await check('Pairing asks for "Codes match" and then for Yes on the PC',async()=>{
   const p=await app(b,{state:'none'},'','');
   await p.evaluate(()=>onScan(enc([{host:'192.168.1.10',name:'GAMING-PC'}])));
   await p.evaluate(()=>onPair(enc({state:'code',code:'123456'})));
   assert.match(await text(p),/Does your PC show this code\?.*123 456/);await shot(p,'app-pair-1-code');
   assert.equal((await calls(p,'confirm')).length,0);
   await p.getByText('Codes match',{exact:true}).click();
   assert.equal((await calls(p,'confirm')).length,1);
   assert.match(await text(p),/Now click Yes on your PC.*123 456/);await shot(p,'app-pair-2-yes');
   await p.evaluate(()=>{sec={state:'on',key:'android'};onPair(enc({state:'ok',ts:'100.64.0.10',lan:'192.168.1.10'}))});
   assert((await calls(p,'fetch')).some(c=>c[3]==='/sensors'));
   assert.equal(await p.evaluate(()=>cfg.lan.key),'kept');assert.deepEqual(p.errors,[]);
  });
  await check('"They are different" stops the pairing',async()=>{
   const p=await app(b,{state:'none'},'','');
   await p.evaluate(()=>{onScan(enc([{host:'192.168.1.10'}]));onPair(enc({state:'code',code:'123456'}))});
   await p.getByText('They are different',{exact:true}).click();
   assert.equal((await calls(p,'cancel')).length,1);assert.equal((await calls(p,'confirm')).length,0);
   await p.evaluate(()=>onPair(enc({state:'cancelled'})));assert.match(await text(p),/Click No on your PC.*Nothing was connected/);
  });
  await check('Failures are explained on the screen',async()=>{
   const p=await app(b,{state:'on',key:'android'},'kept');
   const say=async(code,body)=>{await p.evaluate(([c,t])=>onData('s:'+gen,c,enc(t)),[code,body]);return text(p)};
   assert.match(await say(496,'Handshake <i>failed</i>'),/encrypted connection failed.*Install\.bat.*Handshake <i>failed<\/i>/);await shot(p,'app-encryption-failed');
   assert.match(await say(495,''),/not the PC you paired with.*Nothing was sent/);
   assert.match(await say(401,{why:'unknown-phone'}),/removed on the PC/);
   await p.evaluate(()=>connect());assert.match(await say(401,{why:'keylost'}),/Pair this phone again/);
   await p.evaluate(()=>connect());assert.match(await say(401,{why:'clock'}),/Check the time/);
   await p.evaluate(()=>{flow={s:'search'};onScan(enc([{host:'192.168.1.10'}]));pairBusy=false;startPair('192.168.1.10');onPair(enc({state:'insecure',why:'detail here'}))});
   assert.match(await text(p),/encrypted connection failed.*detail here/i);assert.deepEqual(p.errors,[]);
  });
  await check('Settings show the state, and Forget this PC asks first',async()=>{
   const p=await app(b,{state:'on',key:'app',why:'KeyStoreException: test'},'kept');
   await p.evaluate(()=>go('set'));
   assert.match(await p.locator('#secure').textContent(),/Encrypted.*private storage.*KeyStoreException: test/);
   await p.getByText('Forget this PC',{exact:true}).click();await shot(p,'app-forget');
   assert.equal((await calls(p,'forget')).length,0);
   await p.locator('#sheet').getByText('Forget',{exact:true}).click();
   assert.deepEqual(await calls(p,'forget'),[['forget','192.168.1.10']]);
   await p.evaluate(()=>onForget(enc({told:true})));assert.match(await text(p),/Connect your PC/);assert.deepEqual(p.errors,[]);
  });
 }finally{await b.close()}
 if(failed)process.exitCode=1;
})().catch(e=>{console.error(e);process.exitCode=1});
