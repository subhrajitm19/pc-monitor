/* Opens the app with made-up data and a clock that stands still, for tablet.cjs and phones-same.cjs. No real PC is contacted. */
process.env.TZ='UTC';const NOW=Date.UTC(2026,5,17,15,20,0);Date.now=()=>NOW;
const path=require('node:path'),fs=require('node:fs'),{pathToFileURL}=require('node:url');
const f=require('./fixture.cjs'),{make}=require('./trends-fixture.cjs'),APP=path.resolve(__dirname,'../app/assets/index.html');
const calm='*,*:before,*:after{animation:none!important;transition:none!important;caret-color:transparent!important}';
async function open(b,{w,h,app=APP,kind='full',home={},data={},paired=true,native={},css=calm,dpr=1}){const m=make(kind,NOW/1000),p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:dpr,reducedMotion:'reduce'});p.errors=[];
 p.on('pageerror',e=>p.errors.push(e.stack));p.on('console',x=>{if(x.type()==='error')p.errors.push(x.text())});
 await p.addInitScript(now=>{const D=Date;window.clockAdd=0;window.Date=class extends D{constructor(...a){a.length?super(...a):super(now+clockAdd)}static now(){return now+clockAdd}}},NOW);
 await p.addInitScript(({d,m,home,paired,native,css})=>{const k=paired?'kept':'';localStorage.setItem('cfg3',JSON.stringify({mode:'lan',design13:true,ts:{host:'',key:''},lan:{host:paired?'192.168.1.10':'',key:k},every:'1000',warn:75,hot:88,awake:true,vibrate:false,black:false,accent:'teal',win:'120'}));localStorage.setItem('home1',JSON.stringify({v:1,v2:true,auto:false,...home}));
  const enc=x=>btoa(unescape(encodeURIComponent(JSON.stringify(x))));window.asked=[];window.helper={'/sensors':d.sensors,'/processes':{...d.processes,gaming:d.gaming,alerts:m.brief},'/history':{...d.history,samples:d.long},'/games':d.games,'/settings':{...d.settings,...m.settings},'/trends':m.trends,'/alerts':m.alerts};
  const answer=(t,q)=>{const r=helper[q.split('?')[0]],v=+(q.match(/[?&]v=(\d+)/)||[])[1];setTimeout(()=>window.offline?onData(t,0,''):onData(t,r?200:404,r?enc(v&&v===r.v?{same:true,v}:r):''),5)};
  window.Native={scan(){},pair(){},identify(){},secure:()=>JSON.stringify({state:'on',key:'android'}),fetch(t,h,q){asked.push(q);answer(t,q)},post(t,h,q){asked.push('POST '+q);if(!window.mute)answer(t,q)},setup(){},keepAwake(){},tailscaleOn:()=>true};
  if(native.textScale)Native.textScale=()=>native.textScale;if(css)addEventListener('DOMContentLoaded',()=>{const s=document.createElement('style');s.textContent=css;document.head.append(s)})},{d:{...f.data,gaming:f.gaming,long:f.longSamples,...data},m,home,paired,native,css});
 await p.goto(pathToFileURL(app).href);if(paired)await p.waitForFunction(()=>sensors.length>20&&procInfo&&hist);await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(150);return p}
/** Stops the readings, so that a picture does not depend on when it is taken. */
const still=async p=>{await p.waitForTimeout(120);await p.evaluate(()=>{clearInterval(sTimer);clearInterval(pTimer);clearInterval(hTimer)});await p.waitForTimeout(60);await p.evaluate(()=>{for(const k in stats){const a=stats[k],v=a.h.at(-1);a.h=[v,v,v];a.t=[1,2,3].map(i=>Date.now()/1000-4+i);a.sum=v*3;a.count=3}if(tab!=='set')render();if(sheetId||procKey)sheet()});await p.waitForTimeout(60)};
const go=async(p,t)=>{await p.click(`nav [data-t=${t}]`);await p.waitForTimeout(150)};
/** Every screen of the app: name and how to get there from Home. */
const SCREENS=[['Home',async()=>{}],['Glance',p=>p.click('[data-view=glance]')],['Gaming',p=>p.click('[data-view=gaming]')],
 ...['cpu','gpu','ram','net','disk'].map(k=>['Page '+k,p=>p.evaluate(k=>openPage(k),k)]),
 ['Programs',p=>go(p,'proc')],['Selecting',async p=>{await go(p,'proc');await p.click('[data-select]');await p.click('#main [data-proc] >> nth=1')}],['Program',async p=>{await go(p,'proc');await p.click('#main [data-proc] >> nth=0')}],
 ['Program processes',async p=>{await go(p,'proc');await p.click('#main [data-proc="gchrome"]');await p.click('[data-act=show-procs]')}],['End question',async p=>{await go(p,'proc');await p.click('#main [data-proc="gchrome"]');await p.click('[data-act=endgroup]')}],['Games',async p=>{await go(p,'proc');await p.click('[data-act=ptab][data-v=games]');await p.waitForTimeout(100)}],
 ['Alerts',async p=>{await go(p,'act');await p.click('[data-t="atab:alerts"]:visible')}],['Alert',async p=>{await go(p,'act');await p.click('[data-t="atab:alerts"]:visible');await p.click('#main .t-row >> nth=2')}],['Alert settings',async p=>{await go(p,'act');await p.click('[data-t="atab:alerts"]:visible');await p.click('[data-t="settings:"]');await p.waitForTimeout(100)}],
 ...['day','week','month'].map(k=>['Trends '+k,async p=>{await go(p,'act');await p.click('[data-t="atab:trends"]:visible');await p.click(`[data-t="per:${k}"]`);await p.waitForTimeout(100)}]),
 ['Sensors',p=>go(p,'all')],['Sensor',async p=>{await go(p,'all');await p.click('#main [data-id] >> nth=0')}],['Settings',p=>go(p,'set')],['Edit',p=>p.click('[data-act=edit]')],['Game settings',async p=>{await go(p,'proc');await p.click('[data-act=ptab][data-v=games]');await p.waitForTimeout(100);await p.click('.line-open[data-act=game] >> nth=0')}],
 ['Offline',p=>p.evaluate(()=>{offline=true;lostAt=1;onData('s:'+gen,0,'')})]];
module.exports={open,still,go,SCREENS,NOW,APP,f,make,calm};
