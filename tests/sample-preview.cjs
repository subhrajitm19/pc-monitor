/* Render real production UI with synthetic PC data. No actual PC contacted.
   SCREENSHOT_DIR and CHROMIUM_PATH may be set in the environment. */
const {chromium}=require('playwright');
const {pathToFileURL}=require('node:url');
const assert=require('node:assert/strict');
const path=require('node:path');
const fs=require('node:fs');
const fixture=require('./fixture.cjs');
const dest=process.env.SCREENSHOT_DIR||path.resolve(__dirname,'../preview');fs.mkdirSync(dest,{recursive:true});
const snap=(p,n,fullPage=false)=>p.screenshot({path:path.join(dest,'PC Monitor 19.0 - '+n+'.png'),fullPage});
const settle=(p,ms=350)=>p.waitForTimeout(ms);
const errors=[];
const previewSamples=fixture.samples.filter((x,i)=>i<25||i>30).map((x,i)=>({...x,gpu:i>=42&&i<=46?null:x.gpu}));
const previewData={...fixture.data,history:{...fixture.data.history,samples:previewSamples}};
const mobileURL=pathToFileURL(path.resolve(__dirname,'../app/assets/index.html')).href;
async function mobile(b,width,height,scale=2){
 const p=await b.newPage({viewport:{width,height},deviceScaleFactor:scale});
 p.on('pageerror',e=>errors.push(String(e)));
 await p.addInitScript(({data,samples})=>{
  localStorage.clear();
  if(!localStorage.getItem('home1'))localStorage.setItem('home1',JSON.stringify({v:1,v2:true,auto:false}));localStorage.setItem('cfg3',JSON.stringify({mode:'auto',ts:{host:'100.64.0.10',key:'samplefixture1234'},lan:{host:'192.168.1.10',key:'samplefixture1234'},every:'1000',warn:75,hot:88,awake:true,vibrate:false,black:false,accent:'steel',design13:true,win:'120',notify:true}));
  window.mockCalls=[];window.mockOffline=false;window.mockData=data;window.mockHistory=samples;
  const encode=x=>btoa(unescape(encodeURIComponent(JSON.stringify(x))));
  window.Native={fetch:(tag,host,path)=>{const url='https://'+host+path;const k=new URL(url).pathname.slice(1);mockCalls.push({method:'GET',k,tag});setTimeout(()=>onData(tag,mockOffline?0:200,mockOffline?'':encode(mockData[k])),30)},post:(tag,host,path)=>{const url='https://'+host+path;mockCalls.push({method:'POST',url,tag});if(tag.startsWith('c:')){const u=new URL(url);for(const [k,v] of u.searchParams)mockData.settings[k]=k==='notify'?v==='1':Number(v);setTimeout(()=>onData(tag,200,encode(mockData.settings)),25)}},setup(){},keepAwake(){},tailscaleOn:()=>true,scan(){},identify(){},pair(){}};
 },{data:previewData,samples:fixture.samples});
 await p.goto(mobileURL);
 await p.waitForFunction(()=>typeof sensors!=='undefined'&&sensors.length>20&&procInfo!==null);
 await p.evaluate(()=>{
   const ks={'CPU Total':'cpu','GPU Core':'gpu','Memory':'ram','Core (Tctl/Tdie)':'cpuTemp'};
   sensors.forEach(s=>{
     const k=s.type==='Temperature'&&s.name==='GPU Core'?'gpuTemp':ks[s.name];
     const network=s.type==='Throughput'&&/Download Speed|Upload Speed/.test(s.name);
     if(!k&&!network)return;
     const h=network?mockHistory.map((x,i)=>Math.max(0,s.n*(.66+.22*Math.sin(i*.15)+.12*Math.cos(i*1.27)))):mockHistory.map(x=>x[k]);
     // Populate the real trend buffer, with the current 10-second load average matching the demo reading.
     for(let i=h.length-10;i<h.length;i++)h[i]=s.n;
     const a=stats[s.id]||(stats[s.id]={});
     a.h=h;a.t=h.map((_,i)=>Math.floor(Date.now()/1000)-(h.length-1-i));a.sum=h.reduce((x,y)=>x+y,0);a.count=h.length;
   });
   render();
 });
 await p.evaluate(async()=>{await document.fonts.ready;render()});
 await settle(p);
 return p;
}
async function noOverflow(p,label){
 const width=await p.evaluate(()=>({scroll:document.documentElement.scrollWidth,viewport:innerWidth}));
 assert(width.scroll<=width.viewport+2,label+' horizontal overflow '+JSON.stringify(width));
}
(async()=>{
 const b=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH||'/usr/bin/chromium',args:['--no-sandbox']});
 try{
  const p=await mobile(b,440,956);
  await noOverflow(p,'phone overview');await snap(p,'Android Overview');
  await p.locator('[data-act=home-view][data-view=glance]').click();await settle(p);await snap(p,'Android Glance');
  await p.locator('[data-act=home-view][data-view=detail]').click();await settle(p);
  await p.locator('#main').evaluate(e=>{const x=[...e.querySelectorAll('h2')].find(x=>x.textContent==='Storage');e.scrollTop=x?x.getBoundingClientRect().top-e.getBoundingClientRect().top+e.scrollTop-8:Math.floor(e.clientHeight*.85)});await settle(p,150);await snap(p,'Android Hardware');
  await p.locator('nav button[data-t="proc"]').click();await settle(p);await noOverflow(p,'phone programs');await snap(p,'Android Programs');
  await p.locator('nav button[data-t="act"]').click();await settle(p,500);await noOverflow(p,'phone history');await snap(p,'Android Activity');
  await p.locator('[data-act=history-kind][data-kind=temp]').click();await settle(p);await snap(p,'Android Temperatures');
  await p.locator('nav button[data-t="all"]').click();await settle(p);await noOverflow(p,'phone sensors');await snap(p,'Android Sensors');
  await p.locator('nav button[data-t="set"]').click();await settle(p,500);await noOverflow(p,'phone settings');await snap(p,'Android Settings');
  await p.locator('#main').evaluate(e=>{const el=e.querySelector('#pcset');e.scrollTop=el?el.getBoundingClientRect().top-e.getBoundingClientRect().top+e.scrollTop-8:e.scrollHeight});await settle(p,180);await snap(p,'Android Alert Settings');
  await p.locator('nav button[data-t="dash"]').click();await settle(p);
  await p.evaluate(()=>{mockOffline=true;paused=false;lostAt=1;onData('s:'+gen,0,'')});await settle(p,150);await snap(p,'Android Offline');
  await p.close();
  const narrow=await mobile(b,360,800,1);await noOverflow(narrow,'narrow phone');await narrow.close();
  // The tablet, sideways and upright, and three phone screens that need more made-up data.
  const {open,still,SCREENS}=require('./tablet-page.cjs'),shot=async(w,h,dpr,screen,name)=>{const q=await open(b,{w,h,dpr});await SCREENS.find(x=>x[0]===screen)[1](q);await still(q);await noOverflow(q,name);await snap(q,name);errors.push(...q.errors);await q.close()};
  for(const n of ['Home','Gaming','Program','Alerts','Games','Trends week','Settings'])await shot(1280,800,1,n,'Android Tablet '+n);
  for(const n of ['Home','Program','Alerts'])await shot(800,1280,1,n,'Android Tablet Upright '+n);
  for(const [n,to] of [['Alerts','Android Alerts'],['Alert','Android Alert'],['Trends week','Android Trends']])await shot(412,915,1,n,to);
  assert.deepEqual(errors,[],'Browser errors');
  console.log('PASS: phone rendering, multiple widths, navigation and screenshots; '+dest);
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
