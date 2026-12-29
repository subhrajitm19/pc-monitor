/* Coming back to the app: the real page, with a made-up network that can lose the PC, the route or an open connection.
   Run after build_ui.py. Requires Playwright and Chromium. */
const {chromium}=require('playwright');const assert=require('node:assert/strict');const path=require('node:path');const {pathToFileURL}=require('node:url');
const only=new RegExp(process.argv[2]||'.','i');let failed=0;
(async()=>{const browser=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH||undefined,args:['--no-sandbox']});
 const app=async(name,run,every='2000')=>{if(!only.test(name))return;const page=await browser.newPage({viewport:{width:412,height:915}}),errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.addInitScript(every=>{
   localStorage.setItem('cfg3',JSON.stringify({lan:{host:'192.168.1.10',key:'kept'},ts:{host:'100.64.0.10',key:'kept'},mode:'auto',every,win:'300000',accent:'teal'}));
   // up: which addresses answer. dead: connections opened before this moment never answer, as after a sleep.
   window.net={up:{'192.168.1.10':true,'100.64.0.10':true},delay:30,dead:false,link:0,log:[]};
   const tree=()=>({Children:[{Children:[{Text:'Test CPU',Children:[{Text:'Load',Children:[{Text:'CPU Total',SensorId:'/amdcpu/0/load/0',Type:'Load',Value:'42 %'}]}]}]}]}),enc=o=>btoa(JSON.stringify(o));
   window.Native={secure:()=>'{"state":"on"}',scan(){net.log.push('scan');if(!net.lostScan)setTimeout(()=>onScan(btoa(JSON.stringify(net.found||[]))),net.scanMs||50)},identify(h,who){setTimeout(()=>onIdentify(enc({who,list:h.split(',').map(host=>({host,state:net.up[host]?'ok':'down'}))})),50)},
    fresh(){net.link++;net.dead=false},setup(){},keepAwake(){},tailscaleOn:()=>true,post(){},
    fetch(tag,host,path){net.log.push([Math.round(performance.now()),tag,host,path]);const body=path==='/sensors'?tree():path.startsWith('/history')?{every:30,samples:[],events:[]}:{processes:[],gaming:null};
     if(net.dead)setTimeout(()=>onData(tag,0,''),6000);else if(net.up[host])setTimeout(()=>onData(tag,200,enc(body)),net.delay);else setTimeout(()=>onData(tag,0,''),net.refuse?20:3000)}};
   Object.defineProperty(document,'hidden',{get:()=>!!window.away});window.leave=()=>{away=true;document.dispatchEvent(new Event('visibilitychange'))};window.back=()=>{away=false;document.dispatchEvent(new Event('visibilitychange'));onWake()};
  },every);
  await page.goto(pathToFileURL(path.resolve(__dirname,'../app/assets/index.html')).href);
  const line=()=>page.locator('#host').textContent(),live=async(ms=2000)=>{const t=Date.now();await page.waitForFunction(()=>/Live/.test(document.querySelector('#host').textContent),null,{timeout:ms,polling:20});return Date.now()-t};
  try{await live(3000);await run(page,line,live);assert.deepEqual(errors,[]);console.log('ok   '+name)}catch(e){failed++;console.log('FAIL '+name+'\n     '+e.stack.split('\n').slice(0,6).join('\n     '))}await page.close()};

 await app('The connection died while the app was away: live again at once',async(p,line,live)=>{
  await p.evaluate(()=>{leave()});await p.waitForTimeout(300);await p.evaluate(()=>{net.dead=true;back()});const t=await live();assert(t<400,t+' ms');console.log('     '+t+' ms')});
 await app('The connection dies while the app is open: live again within 4 seconds, and the readings stay',async(p,line,live)=>{
  await p.evaluate(()=>{net.dead=true});await p.waitForFunction(()=>/Reconnecting/.test(document.querySelector('#host').textContent),null,{timeout:6000});
  assert.match(await p.locator('#main').textContent(),/42%/);const t=await live(4000);console.log('     '+t+' ms after it was noticed')},'1000');
 await app('Another route: both are asked at once, and the one that answers is used',async(p,line,live)=>{
  await p.evaluate(()=>{leave();net.up['192.168.1.10']=false;back()});const t=await live();assert.match(await line(),/Tailscale/);assert(t<400,t+' ms');
  await p.evaluate(()=>{net.up['192.168.1.10']=true;onNet()});await p.waitForFunction(()=>/Home Wi-Fi.*Live/.test(document.querySelector('#host').textContent),null,{timeout:1500})});
 await app('The helper has just started: the app says that it is loading, and shows no error',async(p,line,live)=>{
  await p.evaluate(()=>{const f=Native.fetch;Native.fetch=(tag,host,path)=>{if(net.starting&&(path==='/sensors'||path.startsWith('/processes')))setTimeout(()=>onData(tag,net.starting,btoa('{"why":"starting"}')),30);else f(tag,host,path)};net.starting=503;sensors=[];procs=[];procInfo=null;tab='dash';connect()});
  await p.waitForFunction(()=>/Loading readings/.test(document.querySelector('#main').textContent),null,{timeout:3000});await p.waitForTimeout(2500);assert.doesNotMatch(await p.locator('body').innerText(),/error 503|cannot read the sensors|Offline/i);
  await p.evaluate(()=>{tab='proc';render()});assert.match(await p.locator('#main').textContent(),/Loading programs…/);await p.evaluate(()=>{net.starting=0;tab='dash'});await live(3000);await p.waitForFunction(()=>/42%/.test(document.querySelector('#main').textContent),null,{timeout:3000});
  await p.evaluate(()=>{net.starting=502});await p.waitForFunction(()=>/The helper cannot read the sensors/.test(document.body.innerText),null,{timeout:5000})});
 await app('The PC answers after a while: it is noticed within two seconds, however long it was gone',async(p,line,live)=>{
  await p.evaluate(()=>{leave();net.refuse=true;net.up={};back()});assert.match(await line(),/Reconnecting/);await p.waitForTimeout(11500);
  assert.match(await line(),/Can.t reach PC/);assert.match(await p.locator('#main').textContent(),/Can.t reach your PC/);
  await p.evaluate(()=>{net.up={'192.168.1.10':true}});const t=await live(3500);console.log('     '+t+' ms');
  const tries=await p.evaluate(()=>net.log.filter(x=>x[3]==='/sensors').length);assert(tries<30,tries+' requests');});
 await app('Pause stops the readings and says so. Resume and coming back both start them',async(p,line,live)=>{
  await p.click('#pause');assert.match(await line(),/Paused/);assert(await p.locator('#pausebar').isVisible());const n=await p.evaluate(()=>net.log.length);await p.waitForTimeout(2500);assert.equal(await p.evaluate(()=>net.log.length),n);
  await p.click('#pausebar button');await live(600);assert(!await p.locator('#pausebar').isVisible());
  await p.click('#pause');await p.evaluate(()=>{leave()});await p.waitForTimeout(100);await p.evaluate(()=>{net.dead=true;back()});await live(600);assert.equal(await p.locator('#pause').getAttribute('aria-label'),'Pause readings')});
 await app('Replies from before the break are ignored',async(p,line,live)=>{
  await p.evaluate(()=>{net.delay=1200});await p.waitForTimeout(2100);const old=await p.evaluate(()=>gen);await p.evaluate(()=>{leave();back()});
  assert.notEqual(await p.evaluate(()=>gen),old);await p.evaluate(g=>onData('s:'+g+':1:lan',0,''),old);assert.match(await line(),/Reconnecting/);await live(2500)});
 await app('A slow answer is still used when a second try has started beside it',async(p,line,live)=>{
  await p.evaluate(()=>{leave();net.delay=3200;back()});const t=await live(4500);assert(t>3000&&t<3600,t+' ms')});
 await app('A new address: the search runs beside the tries, and the PC is used where it was found',async(p,line,live)=>{
  await p.evaluate(()=>{leave();net.up={'192.168.1.44':true};net.found=[{host:'192.168.1.44',name:'PC',helper:true}];net.scanMs=3000;back()});const t=await live(6000);assert(t<4900,t+' ms');
  const n=await p.evaluate(()=>({host:cfg.lan.host,key:cfg.lan.key,asked:net.log.filter(x=>x[3]==='/sensors'&&x[2]==='192.168.1.10').length}));assert.equal(n.host,'192.168.1.44');assert.equal(n.key,'kept');assert(n.asked>=3,'the saved address was asked '+n.asked+' times')});
 await app('Found at the same address: it is asked at once',async(p,line,live)=>{
  await p.evaluate(()=>{leave();net.refuse=true;net.up={};back()});await p.waitForTimeout(4000);
  const n=await p.evaluate(()=>{const n=attempt;onIdentify(btoa(JSON.stringify({who:'heal',list:[{host:'192.168.1.10',state:'ok'}]})));return[n,attempt]});assert.equal(n[1],n[0]+1)});
 await app('A search that never answers does not block the next one',async(p)=>{
  await p.evaluate(()=>{net.lostScan=true;scan('heal');findingAt-=31000;scan('heal')});assert.equal(await p.evaluate(()=>net.log.filter(x=>x==='scan').length),2)});
 await browser.close();if(failed)process.exitCode=1;else console.log('PASS')})().catch(e=>{console.error(e);process.exitCode=1});
