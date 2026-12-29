/* A reply can be hostile: a phone still on the old unencrypted connection can be sent anything, and so can one whose PC is compromised. This checks that
   nothing in a reply can become part of the page or run in it. Run after generating app/assets/index.html.
   Requires Playwright and Chromium. No real PC is contacted. */
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const {data}=require('./fixture.cjs'),{make}=require('./trends-fixture.cjs');
const PAYLOAD='<img class="slipped" src="x" onerror="window.PWN=1">';
// The second still reads as a number, which is how sensor values are recognised.
const PAYLOADS=[PAYLOAD,'55 % '+PAYLOAD];
let failed=0;
async function check(name,fn){try{await fn();console.log('PASS',name)}catch(e){failed++;console.error('FAIL',name,'\n    '+String(e.message).split('\n').slice(0,12).join('\n    '))}}
async function open(b){
 const p=await b.newPage({viewport:{width:412,height:915}});p.errors=[];p.on('pageerror',e=>p.errors.push(e.message));
 await p.addInitScript(()=>{
  localStorage.setItem('cfg3',JSON.stringify({mode:'lan',ts:{host:'',key:''},lan:{host:'192.168.1.10',key:'testfixture123456'},every:'1000',warn:75,hot:88,awake:true,vibrate:false,accent:'steel',design13:true,win:'120'}));
  window.blocked=[];document.addEventListener('securitypolicyviolation',e=>blocked.push(e.violatedDirective));
  window.sent=[];window.Native={fetch(){},post:(tag,host,path)=>sent.push(path),scan(){},pair(){},identify(){},setup(){},keepAwake(){},tailscaleOn:()=>true};
 });
 await p.goto(pathToFileURL(path.resolve(__dirname,'../app/assets/index.html')).href);
 // Feeds one set of replies through the app and opens every screen and sheet that shows them.
 await p.evaluate(()=>{window.walk=(d,sheets=true)=>{
  const enc=v=>btoa(unescape(encodeURIComponent(JSON.stringify(v)))),found=[];
  const look=where=>{if(document.querySelector('.slipped'))found.push(where)};
  const step=(where,fn)=>{try{fn()}catch(e){/* a reply that makes no sense may be dropped */}look(where)};
  sensors=[];procs=[];procInfo=null;hist=null;pc=null;asking=procKey=sheetId=null;home.view='detail';page=null;ptab='programs';gl=null;home.act=1;allEvents=true;showProcs=true;home.gaming=true;home.auto=false;grouped=true;down=false;error='';
  step('home',()=>{go('dash');onData('s:'+gen,200,enc(d.sensors));onData('p:'+gen,200,enc(d.processes));onData('h:'+gen,200,enc(d.history));onData('s:'+gen,200,enc(d.sensors));render()});
  for(const k of ['cpu','gpu','ram','net','disk'])for(const m of k==='gpu'?['','temp']:[''])step('page '+k,()=>{openPage(k);pageOpt.m=m;render();closePage()});
  step('game list',()=>{ptab='games';go('proc');onData('p:'+gen,200,enc(d.processes));onData('g:'+gen+':'+gSeq,200,enc(d.games));render();gl&&gl.games.forEach(g=>{editGame(g.exe);look('game sheet');stopEdit()});setGame({exe:procs[0].name},true);look('toast');ptab='programs'});
  step('game question',()=>{go('dash');home.view='detail';onData('p:'+gen,200,enc({...d.processes,gaming:{...d.processes.gaming,now:null,ask:d.processes.ask}}));render()});
  step('home details',()=>{sensors.forEach(s=>{moreHardware.add(s.dev);if(!pinOf(s.id))home.pins.push(pinFrom(s))});render()});
  step('glance',()=>{home.view='glance';render()});
  step('gaming',()=>{home.view='gaming';render();editGame();look('game settings');stopEdit();home.view='detail';home.seen=0;onData('p:'+gen,200,enc({...d.processes,gaming:{...d.processes.gaming,now:null}}));render();look('game summary');home.view='gaming';render()});
  step('edit',()=>{home.view='detail';edit();look('edit');editing.pick=true;paintEdit();look('pick');stopEdit()});
  for(const by of [true,false])for(const s of ['CPU','Memory','GPU','Disk','Name'])step('programs '+s,()=>{go('proc');grouped=by;sort=s;onData('p:'+gen,200,enc(d.processes));render()});
  step('all sensors',()=>{go('all');render()});
  step('activity',()=>{go('act');onData('h:'+gen,200,enc(d.history));render()});
  step('trends and alerts',()=>{home.atab='trends';home.per='week';onData('t:'+gen,200,enc(d.trends));onData('a:'+gen,200,enc(d.alerts));onData('p:'+gen,200,enc({...d.processes,alerts:d.brief}));for(const r of ['day','week','month']){home.per=r;render();look('trends '+r)}home.atab='alerts';render();look('alerts');for(const a of (alerts?alerts.alerts:[])){openAlert(a.id);look('alert '+a.k);sub=null}onData('b:'+gen,200,enc({...d.settings,...d.smart}));openSub({k:'set'});look('alert settings');sub=null;go('dash');render()});
  step('settings',()=>{go('set');onData('c:'+gen,200,enc(d.settings))});
  step('result',()=>{onData('k:suspend:'+gen,200,enc(d.results));look('result');onData('k:low:'+gen,200,enc(d.results))});
  if(sheets){
   step('program sheets',()=>{go('proc');grouped=true;onData('p:'+gen,200,enc(d.processes));groups().forEach(g=>{procKey=g.key;sheet();look('program sheet')})});
   step('end and pause questions',()=>['end','suspend'].forEach(v=>{ask(procs,v);look(v+' question');asking.withKids=true;confirmSheet();look(v+' question')}));
   asking=procKey=null;
   step('sensor sheets',()=>{sensors.forEach(s=>{sheetId=s.id;sheet();look('sensor sheet')});sheetId=null});
  }
  return [...new Set(found)];
 }});
 return p;
}
const replies=()=>{const d=structuredClone(data);d.processes.power={a:'sleep',in:20};{const m=make('full');Object.assign(d,{trends:{...m.trends,hours:m.trends.hours.slice(-30),busy:m.trends.busy.slice(-30),days:m.trends.days.slice(-9)},alerts:m.alerts,brief:m.brief,smart:m.settings})}const t=Math.floor(Date.now()/1000);d.processes.gaming={on:true,locked:false,gpuTemp:85,cpuTemp:85,now:{exe:'SleepingDogs',name:'Sleeping Dogs',since:t-2880,secs:2880,gpuMax:79,cpuMax:71,gpuTemp:88,cpuTemp:null},last:{exe:'SleepingDogs',name:'Sleeping Dogs',start:t-9000,end:t-6000,gpuMax:79,cpuMax:71}};d.processes.ask={exe:'blender',name:'Blender'};d.results={results:[{ok:true,pid:1,name:'a',error:''},{ok:false,pid:2,name:'b',error:'Windows refused'}]};
 Object.assign(d.processes.processes[0],{file:'scene.blend',parent:'explorer'});return d};
(async()=>{
 const b=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH||undefined,args:['--no-sandbox']});
 try{
  await check('Normal replies: every screen works, and the page policy blocks nothing the app needs',async()=>{
   const p=await open(b);
   assert.deepEqual(await p.evaluate(d=>walk(d),replies()),[]);
   await p.evaluate(()=>{close();go('dash');render()});
   assert.match(await p.locator('#main').textContent(),/GAMING-PC/);
   assert(await p.evaluate(()=>document.fonts.load('16px Inter').then(l=>l.length===1&&l[0].status==='loaded')),'the bundled font did not load');
   assert(await p.evaluate(()=>[...document.querySelectorAll('.gauge i')].some(e=>e.getBoundingClientRect().width>5)),'the bars lost their size');
   assert.deepEqual(await p.evaluate(()=>blocked),[]);assert.deepEqual(p.errors,[]);
  });
  await check('No field of any reply can add anything to the page',async()=>{
   const pages=await Promise.all([0,1,2,3].map(()=>open(b))),fields=[],leaves=(v,at,seen)=>{if(v&&typeof v==='object'){for(const k of Object.keys(v))leaves(v[k],at.concat(k),seen)}else{
     // one of each kind of field is enough: list positions do not matter
     const kind=at.map(k=>/^\d+$/.test(k)?'*':k).join('.');if(!seen.has(kind)){seen.add(kind);fields.push({kind,at})}}};
   leaves(replies(),[],new Set());
   assert(fields.length>50,'only '+fields.length+' fields were tried');
   const bad=[];
   const todo=PAYLOADS.flatMap(payload=>fields.map(f=>({payload,...f})));
   await Promise.all(pages.map(async p=>{for(let x;x=todo.pop();){const {payload,kind,at}=x,d=replies(),last=at.at(-1);
    // The sensor tree and the lists are changed everywhere at once, so that the field is hostile wherever it is shown.
    const set=(v,rest)=>{if(rest.length===1){v[last]=payload;return}const k=rest[0];if(/^\d+$/.test(k))v.forEach(x=>{try{set(x,rest.slice(1))}catch(e){}});else if(v[k])set(v[k],rest.slice(1))};
    set(d,at);const where=await p.evaluate(d=>walk(d),d);if(where.length)bad.push(kind+' ('+where.join(', ')+')');
    await p.evaluate(()=>{document.querySelectorAll('.slipped').forEach(e=>e.remove());moreHardware.clear();home.pins=[]});
   }}));
   assert.deepEqual(bad,[]);
   for(const p of pages){await p.waitForTimeout(200);assert.equal(await p.evaluate(()=>window.PWN),undefined,'code from a reply ran')}
   console.log('     '+fields.length+' fields tried');
  });
  await check('Even if something slipped into the page, the page policy would not let it run or send anything',async()=>{
   const p=await open(b);
   const r=await p.evaluate(async html=>{
    const box=document.createElement('div');document.body.append(box);
    box.innerHTML=html+'<svg onload="window.PWN=2"></svg><a id="slip" href="javascript:window.PWN=3">x</a><iframe srcdoc="<script>parent.PWN=4<\/script>"></iframe>';document.getElementById('slip').click();
    const s=document.createElement('script');s.textContent='window.PWN=5';box.append(s);
    const far=document.createElement('script');far.src='data:text/javascript,window.PWN=6';box.append(far);
    setTimeout(()=>{(0,eval)('window.PWN=7')},0); // later, because the test tool itself may use eval
    setTimeout('window.PWN=8',0);
    let sent='refused';try{await fetch('data:text/plain,x');sent='allowed'}catch(e){}
    await new Promise(r=>setTimeout(r,500));return{ran:window.PWN,sent};
   },PAYLOAD);
   assert.deepEqual(r,{ran:undefined,sent:'refused'});
  });
 }finally{await b.close()}
 if(failed)process.exitCode=1;
})().catch(e=>{console.error(e);process.exitCode=1});
