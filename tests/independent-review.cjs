/* Independent browser QA. All data, native bridge actions and helper responses are mocked.
   No Windows process, notification, power or pairing operations are executed. */
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const {state,data,tree,samples,events}=require('./fixture.cjs');
const root=path.resolve(__dirname,'..'), screenshots=process.env.REVIEW_SCREENSHOTS||'/tmp/pcm14-review';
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
 localStorage.clear();if(paired)if(!localStorage.getItem('home1'))localStorage.setItem('home1',JSON.stringify({v:1,v2:true,auto:false}));localStorage.setItem('cfg3',JSON.stringify({mode:'auto',ts:{host:'100.64.0.10',key:'reviewfixture'},lan:{host:'192.168.1.10',key:'reviewfixture'},every:'1000',warn:75,hot:88,awake:true,vibrate:false,black:false,accent:'steel',design13:true,win:'120',notify:true}));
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
 {
  const p=await mobile(b);
  await check('Android overview identity, usage, detailed sensors, semantic state',async()=>{
    const txt=fmt(await p.locator('#main').innerText());
    for(const x of ['GAMING-PC','42','96','56','64','72','17.9','14.1','4050','1540'])assert(txt.includes(x),'Missing '+x);
    assert(/GPU|Graphics/.test(txt));assert(!/Total power draw/i.test(txt),'May mislabel component power as system power.');
    assert(/High utilization|Check this|Needs attention|warning|attention/i.test(txt),'No explicit semantic status');
    await width(p,'440 phone');await capture(p,'android-440-home');
  });
  await check('Android sensor search, filter, detail and pin',async()=>{
    await mnav(p,'all');const search=p.locator('#search');await search.fill('GPU Fan');await wait(p);
    const matches=p.locator('#main [data-id]');
    assert(await matches.count()>0,'No matches');assert.match(fmt(await p.locator('#main').innerText()),/GPU Fan/i);
    await matches.first().click();await wait(p);
    assert(await p.locator('#sheet').isVisible());assert.match(fmt(await p.locator('#sheet').innerText()),/1540/);
    await p.locator('#sheet [data-act="pin"]').click();await wait(p);
    assert(await p.evaluate(()=>home.pins.length>0));await p.evaluate(()=>close());
    await mnav(p,'dash');assert.match(fmt(await p.locator('#main').innerText()),/Pinned/i);
  });
  await check('Android process search/sort and cancellation does not post',async()=>{
    await mnav(p,'proc');await p.locator('[data-sort=GPU]').click();assert.equal(await p.evaluate(()=>sort),'GPU');await p.locator('#search').fill('SleepingDogs');await wait(p);
    const row=p.locator('#main [data-proc]').first();assert.equal(await p.locator('#main [data-proc]').count(),1);
    await row.click();await wait(p);assert.match(fmt(await p.locator('#sheet').innerText()),/Sleeping ?Dogs/);
    const n=await postCount(p);await p.locator('#sheet [data-act="endgroup"]').click();await wait(p);
    assert.match(fmt(await p.locator('#sheet').innerText()),/Unsaved|End/i);
    await p.locator('#sheet [data-act="close"]').click();await wait(p);assert.equal(await postCount(p),n);
  });
  await check('Android power cancellation does not post',async()=>{
    await mnav(p,'dash');const n=await postCount(p);await p.locator('[data-act="power"][data-p="shutdown"]').click();await wait(p);
    assert.match(fmt(await p.locator('#sheet').innerText()),/Shut down the PC/);
    await p.locator('#sheet [data-act="close"]').click();assert.equal(await postCount(p),n);
  });
  await check('Android activity range and populated history',async()=>{
    await mnav(p,'act');assert(await p.locator('canvas').count()>=2);
    assert.match(fmt(await p.locator('#main').innerText()),/Graphics|GPU/);await p.locator('[data-act=range][data-v="21600"]').click();assert.equal(await p.evaluate(()=>range),21600);await p.locator('[data-act=range][data-v="3600"]').click();await capture(p,'android-440-activity');
  });
  await check('Android local threshold ordering; reject invalid values',async()=>{
    await mnav(p,'set');await p.locator('input[name="warn"]').fill('95');
    await p.locator('input[name="hot"]').fill('80');
    await p.locator('button[form="form"], #form button[type="submit"]').last().click();await wait(p);
    assert.equal(await p.evaluate(()=>tab),'set','Invalid ordered thresholds were saved and navigation left settings');
    assert.equal(await p.evaluate(()=>Number(cfg.warn)),75,'Changed invalid local warning');
    await p.locator('input[name="warn"]').fill('75');await p.locator('input[name="hot"]').fill('88');
  });
  await check('Android PC alert ranges reject invalid and send explicit valid save',async()=>{
    if(await p.evaluate(()=>tab)!=='set')await mnav(p,'set');
    const field=p.locator('#pc_gpuTemp');await field.waitFor();
    const n=await postCount(p);
    await field.fill('20');await p.locator('[data-act="pcsave"]').click();await wait(p);
    assert.equal(await postCount(p),n,'Invalid 20°C setting posted');
    await field.fill('86');await p.locator('[data-act="pcsave"]').click();await wait(p,400);
    assert.equal(await postCount(p),n+1);
    assert.match(await p.evaluate(()=>mock.post.at(-1).url),/gpuTemp=86/);
    await capture(p,'android-440-settings');
  });
  await check('Android failed PC save preserves draft and local address format rejects invalid',async()=>{
    const field=p.locator('#pc_gpuTemp');await field.fill('87');await p.evaluate(()=>mock.failSave=true);await p.locator('[data-act="pcsave"]').click();await wait(p,300);
    assert.equal(await field.inputValue(),'87');assert(await field.isEnabled(),'Field stays locked after failure');
    await p.evaluate(()=>mock.failSave=false);await p.locator('[data-act="pcdiscard"]').click();await wait(p,200);
    const address=p.locator('input[name="lan.host"]');await address.fill('999.10.1.2');await p.locator('button[form="form"], #form button[type="submit"]').click();await wait(p);
    assert.equal(await p.evaluate(()=>cfg.lan.host),'192.168.1.10');assert(await p.locator('#form-errors').innerText());
    await address.fill('192.168.1.10');
  });
  await check('Android pause and resume distinguish connection state',async()=>{
    await mnav(p,'dash');await p.locator('#pause').click();await wait(p);
    assert.equal(await p.evaluate(()=>paused),true);assert.match(await p.locator('#host').innerText(),/Paused/i);
    await p.locator('#pause').click();await wait(p,400);assert.equal(await p.evaluate(()=>paused),false);assert.match(await p.locator('#host').innerText(),/Live/i);
  });
  await check('Android failed live data does not show stale readings as live',async()=>{
    await mnav(p,'dash');await p.evaluate(()=>{mock.offline=true;paused=false;lostAt=1;onData('s:'+gen,0,'')});await wait(p,150);
    assert.match(fmt(await p.locator('#main').innerText()),/Last seen|Last successful/);
    assert(!/\bLive\b/.test(await p.locator('#host').innerText()),'Offline still labeled live');await capture(p,'android-offline');
  });
  await p.close();
  for(const [w,h] of [[360,800],[800,360],[800,1100]]){
   const a=await mobile(b,w,h);
   await check('Android layout '+w+'x'+h+' overview/settings/programs',async()=>{
    await width(a,'overview');await capture(a,'android-'+w+'x'+h);
    await mnav(a,'proc');await width(a,'programs');
    await mnav(a,'set');await width(a,'settings');
    const save=a.locator('button[form="form"], #form button[type="submit"]').last();await save.scrollIntoViewIfNeeded();assert(await save.isVisible());
   });
   await a.close();
  }
  const missing=structuredClone(data);missing.sensors.Children[0].Children=missing.sensors.Children[0].Children.filter(x=>x.Text.includes('Ryzen'));
  missing.sensors.Children[0].Children[0].Children=missing.sensors.Children[0].Children[0].Children.filter(x=>x.Text==='Load');
  const z=await mobile(b,360,800,missing);
  await check('Android missing GPU/RAM readings show unavailable, not 0%',async()=>{
   const txt=fmt(await z.locator('#main').innerText());
   assert.match(txt,/GPU/);assert.match(txt,/—|Unavailable|No sensor reported/);
   assert(!/GPU\s*No sensor reported\s*0%/i.test(txt));await capture(z,'android-missing')
  });await z.close();
 }
 await check('No JavaScript page errors',async()=>assert.deepEqual(errors,[]));
 }finally{await b.close();fs.writeFileSync(path.join(screenshots,'report.json'),JSON.stringify({report,errors},null,2));console.log(JSON.stringify(report));if(report.some(x=>!x.pass))process.exitCode=1}
})().catch(e=>{console.error(e);process.exitCode=1});
