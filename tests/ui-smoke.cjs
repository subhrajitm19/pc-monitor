/* Run after generating app/assets/index.html. Requires Playwright and Chromium.
   No real PC requests or process/power actions are performed. */
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
(async()=>{
 const browser=await chromium.launch({headless:true, executablePath:process.env.CHROMIUM_PATH||undefined,args:['--no-sandbox']});
 try {
  const page=await browser.newPage({viewport:{width:412,height:915}});
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  await page.addInitScript(()=>{
   window.calls=[];
   window.Native={scan:()=>calls.push(['scan']),pair:h=>calls.push(['pair',h]),identify:(...a)=>calls.push(['identify',...a]),fetch:(...a)=>calls.push(['fetch',...a]),post:(...a)=>calls.push(['post',...a]),setup(){},keepAwake(){},tailscaleOn:()=>true};
  });
  await page.goto(pathToFileURL(path.resolve(__dirname,'../app/assets/index.html')).href);
  await page.getByText('Looking for your PC',{exact:true}).waitFor();
  assert(await page.evaluate(()=>calls.some(c=>c[0]==='scan')));
  await page.evaluate(()=>{onScan(btoa(JSON.stringify([{host:'192.168.1.10'}])));});
  assert(await page.evaluate(()=>calls.some(c=>c[0]==='pair'&&c[1]==='192.168.1.10')));
  await page.evaluate(()=>onPair(btoa(JSON.stringify({state:'ok',key:'testfixture123456',lan:'192.168.1.10',ts:'100.64.0.10'}))));
  await page.evaluate(()=>{
   const data={Children:[{Children:[{Text:'Test CPU',Children:[{Text:'Load',Children:[{Text:'CPU Total',SensorId:'/amdcpu/0/load/0',Type:'Load',Value:'42 %'}]},{Text:'Temperature',Children:[{Text:'CPU Package',SensorId:'/amdcpu/0/temperature/0',Type:'Temperature',Value:'50 C'}]}]}]}]};
   onData('s:'+gen,200,btoa(JSON.stringify(data)));
  });
  assert.match(await page.locator('#host').textContent(),/Home Wi-Fi.*Live/);
  assert.match(await page.locator('#main').textContent(),/42%/);
  const seen=await page.evaluate(()=>lastSeen.t);
  const shown=()=>page.locator('#main').textContent(),line=()=>page.locator('#host').textContent();
  // For ten seconds the last readings stay, dimmed. After that a card says so, and it goes on trying.
  await page.evaluate(()=>onData('s:'+gen,0,''));
  assert.match(await line(),/Reconnecting/);assert.match(await shown(),/42%/);assert(await page.evaluate(()=>document.body.classList.contains('stale')));
  await page.evaluate(()=>{lostAt-=10000;onData('s:'+gen,0,'')});
  assert.match(await shown(),/Last seen/);
  assert.equal(await page.evaluate(()=>lastSeen.t),seen);
  assert.match(await shown(),/Processor 42%/);
  // Both known routes are asked at once, on new connections, and the one that answers is used.
  const before=await page.evaluate(()=>calls.length);await page.waitForFunction(n=>calls.slice(n).filter(c=>c[0]==='fetch').length>=2,before);
  assert.deepEqual(await page.evaluate(n=>calls.slice(n).filter(c=>c[0]==='fetch').slice(0,2).map(c=>c[2]).sort(),before),['100.64.0.10','192.168.1.10']);
  await page.evaluate(()=>{onData('s:'+gen+':'+attempt+':lan',0,'');onData('s:'+gen+':'+attempt+':ts',200,btoa(JSON.stringify({Children:[{Children:[{Text:'Test CPU',Children:[{Text:'Load',Children:[{Text:'CPU Total',SensorId:'/amdcpu/0/load/0',Type:'Load',Value:'43 %'}]}]}]}]})))});
  assert.equal(await page.evaluate(()=>active),'ts');assert.match(await line(),/Tailscale.*Live/);assert.match(await shown(),/43%/);
  await page.evaluate(()=>{findPc();onScan(btoa(JSON.stringify([{host:'192.168.1.11'}])));onIdentify(btoa(JSON.stringify({who:'user',list:[{host:'192.168.1.11',state:'no'}]})))});
  assert.match(await page.locator('#main').textContent(),/Choose a PC only if you want to pair again/);
  assert.equal(await page.evaluate(()=>calls.filter(c=>c[0]==='pair').length),1,'no silent re-pairing');
  assert.deepEqual(errors,[]);
  console.log('PASS: onboarding, pairing mock, live sensor display, offline cached readings, both routes at once, explicit re-pair choice, no page errors');
 } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
