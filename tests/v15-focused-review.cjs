/* Independent browser QA. All data, native bridge actions and helper responses are mocked.
   No Windows process, notification, power or pairing operations are executed. */
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const {state,data,tree,samples,events}=require('./fixture.cjs');
const root=path.resolve(__dirname,'..'), screenshots=process.env.REVIEW_SCREENSHOTS||'/tmp/pcm15-focused-review';
fs.mkdirSync(screenshots,{recursive:true});
const report=[],errors=[];
const wait=(p,ms=200)=>p.waitForTimeout(ms);
const fmt=s=>String(s).replace(/\s+/g,' ');
async function check(name,fn){
 try{await fn();report.push({name,pass:true});console.log('PASS',name)}
 catch(e){report.push({name,pass:false,reason:String(e)});console.error('FAIL',name,String(e))}
}
async function width(p,label){
 const v=await p.evaluate(()=>({width:innerWidth,doc:document.documentElement.scrollWidth,body:document.body.scrollWidth,main:document.querySelector('#main')?.scrollWidth,mainClient:document.querySelector('#main')?.clientWidth}));
 assert(v.doc<=v.width+2&&v.body<=v.width+2&&(!v.mainClient||v.main<=v.mainClient+2),label+': '+JSON.stringify(v));
}
async function capture(p,name){await p.screenshot({path:path.join(screenshots,name+'.png')})}
function mobileMock({data,paired=true}){
 if(paired&&!localStorage.getItem('home1'))localStorage.setItem('home1',JSON.stringify({v:1,v2:true,auto:false}));
 if(paired&&!localStorage.getItem('cfg3'))localStorage.setItem('cfg3',JSON.stringify({mode:'auto',ts:{host:'100.64.0.10',key:'reviewfixture'},lan:{host:'192.168.1.10',key:'reviewfixture'},every:'1000',warn:75,hot:88,awake:true,vibrate:false,black:false,accent:'steel',design13:true,win:'120',notify:true}));
 window.mock={data,post:[],fetch:[],offline:false,scan:0,pairs:[],identify:[]};
 const b64=v=>btoa(unescape(encodeURIComponent(JSON.stringify(v))));
 window.Native={
  fetch:(tag,host,path)=>{const url='https://'+host+path;mock.fetch.push({tag,url});const k=new URL(url).pathname.slice(1);setTimeout(()=>onData(tag,mock.offline?0:200,mock.offline?'':b64(mock.data[k])),20)},
  post:(tag,host,path)=>{const url='https://'+host+path;mock.post.push({tag,url});if(tag.startsWith('c:')){if(mock.failSave){setTimeout(()=>onData(tag,500,''),20);return}const u=new URL(url);for(const [k,v] of u.searchParams)mock.data.settings[k]=k==='notify'?v==='1':Number(v);setTimeout(()=>onData(tag,200,b64(mock.data.settings)),20)}},
  scan:()=>mock.scan++,pair:(h,...args)=>mock.pairs.push(h),identify:(...a)=>mock.identify.push(a),setup(){},keepAwake(){},tailscaleOn:()=>true
 };
}
async function mobile(b,w=440,h=930,d=data,paired=true){
 const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:1});
 p.on('pageerror',e=>errors.push('Mobile '+e));
 await p.addInitScript(mobileMock,{data:d,paired});
 await p.goto(pathToFileURL(path.join(root,'app/assets/index.html')).href);
 if(paired)await p.waitForFunction(()=>typeof sensors!=='undefined'&&sensors.length>0&&procInfo!==null);
 await wait(p);
 return p;
}
const mnav=async(p,id)=>{await p.locator('nav button[data-t="'+id+'"]').click();await wait(p,400)};
const postCount=(p)=>p.evaluate(()=>mock.post.length);
(async()=>{
 const b=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/usr/bin/chromium',headless:true,args:['--no-sandbox']});
 try{
  const d=structuredClone(data), t=Math.floor(Date.now()/1000);
  const readings=[
    {t:t-360,cpu:10,gpu:50,ram:35,cpuTemp:20,gpuTemp:70},
    {t:t-330,cpu:null,gpu:0,ram:35,cpuTemp:25,gpuTemp:75},
    {t:t-300,cpu:80,gpu:null,ram:35,cpuTemp:30,gpuTemp:113},
    {t:t-30,cpu:100,gpu:90,ram:35,cpuTemp:40,gpuTemp:95}
  ];
  d.history.samples=readings;
  const p=await mobile(b,360,800,d);
  await check('Android Inter is loaded locally',async()=>{
    const f=await p.evaluate(async()=>{let result=await document.fonts.load('500 14px Inter');await document.fonts.ready;return {faces:result.length,family:getComputedStyle(document.body).fontFamily,loaded:result.every(f=>f.status==='loaded')}});
    assert(f.faces&&f.loaded&&f.family.includes('Inter'),JSON.stringify(f));
  });
  await check('Android Glance defaults to Detail, persists through reload',async()=>{
    const g=p.locator('[data-view=glance]'), a=p.locator('[data-view=detail]');
    assert.equal(await a.getAttribute('aria-pressed'),'true');await g.click();assert.equal(await g.getAttribute('aria-pressed'),'true');await p.reload();await p.waitForFunction(()=>document.querySelector('[data-view=glance]'));assert.equal(await g.getAttribute('aria-pressed'),'true');await width(p,'glance');
    await a.click();assert.equal(await a.getAttribute('aria-pressed'),'true');
  });
  await mnav(p,'act');
  await check('Android shared axes, ordered timestamps, missing not zero',async()=>{
    await p.waitForSelector('canvas[data-h=cpu]');const vals=await p.evaluate(()=>({load:historyDomain('cpu',since()),temps:historyDomain('cpuTemp',since()),gpuTemps:historyDomain('gpuTemp',since()),t:since().map(p=>p.t),gap:nearestSample(since(),since()[2].t+100,30),missing:sampleValue(since()[1].cpu)}));
    assert.deepEqual(vals.load,[0,100]);assert.deepEqual(vals.temps,vals.gpuTemps);assert(vals.temps[1]>=113);assert.deepEqual(vals.t,readings.map(s=>s.t));assert.equal(vals.gap,null);assert.equal(vals.missing,null);
  });
  await check('Android keyboard displays exact null vs true zero and Escape clears',async()=>{
    const cpu=p.locator('canvas[data-h=cpu]'),gpu=p.locator('canvas[data-h=gpu]');await cpu.focus();await cpu.press('Home');await cpu.press('ArrowRight');assert.match(await p.locator('#readout-cpu').innerText(),/No sample/);await gpu.focus();await gpu.press('Home');await gpu.press('ArrowRight');assert.match(await p.locator('#readout-gpu').innerText(),/0 %/);await gpu.press('Escape');assert.match(await p.locator('#readout-gpu').innerText(),/Touch the graph/);
  });
  await check('Android metric filters and 24-hour view preserve width',async()=>{
    await p.locator('[data-kind=temp]').click();assert.equal(await p.locator('canvas[data-h=cpu]').count(),0);assert.equal(await p.locator('canvas[data-h=cpuTemp]').count(),1);await p.locator('[data-act=range][data-v="86400"]').click();await width(p,'history');await p.locator('[data-kind=load]').click();assert.equal(await p.locator('canvas[data-h=gpuTemp]').count(),0);await width(p,'history load');assert.equal(await postCount(p),0)
  });await p.close();
  await check('No JavaScript page errors focused QA',async()=>assert.deepEqual(errors,[]));
 }finally{await b.close();fs.writeFileSync(path.join(screenshots,'report.json'),JSON.stringify({report,errors},null,2));if(report.some(r=>!r.pass))process.exitCode=1;}
})().catch(e=>{console.error(e);process.exitCode=1});
