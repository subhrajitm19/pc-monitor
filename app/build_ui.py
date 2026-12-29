cards=open('cards.js',encoding='utf-8').read()
pages=open('pages.js',encoding='utf-8').read()
shared=open('trends.js',encoding='utf-8').read()
activity_js=open('activity.js',encoding='utf-8').read()
tablet_js=open('tablet.js',encoding='utf-8').read()
css=r'''
:root{--bg:#0e0e10;--s1:#1c1c1e;--s2:#2c2c2e;--solid:#1c1c1e;--line:#38383a;--tx:#fff;--dim:#aeaeb2;--pri:#40d0c0;--pri2:#40d0c0;--onpri:#00201d;--warn:#ffb340;--hot:#ff6961}
body.violet{--pri:#c4b5fd;--pri2:#f0abfc;--onpri:#1e1338}body.blue{--pri:#93c5fd;--pri2:#818cf8;--onpri:#0b1a33}body.amber{--pri:#fcd34d;--pri2:#fb923c;--onpri:#2a1a02}
body.black{--bg:#000;--solid:#121214;--s1:#121214}
*{box-sizing:border-box;margin:0;padding:0;-webkit-tap-highlight-color:transparent}
html,body{height:100%}
body{background:var(--bg);color:var(--tx);font:14px/1.4 system-ui,Roboto,sans-serif;display:flex;flex-direction:column;overflow:hidden}
button,input,select{font:inherit;color:inherit}button{cursor:pointer}
header{padding:12px 16px 8px}
.top{display:flex;align-items:center;gap:10px}.top>div:first-child{flex:1;min-width:0}
h1{font-size:22px;font-weight:700;letter-spacing:-.4px}#host{color:var(--dim);font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pill{display:flex;align-items:center;gap:6px;background:var(--s2);border:1px solid var(--line);border-radius:99px;padding:6px 11px;font-size:12px;white-space:nowrap}
.pill:before{content:"";width:7px;height:7px;border-radius:50%;background:var(--dim)}.pill.ok:before{background:var(--pri);box-shadow:0 0 8px var(--pri)}.pill.bad:before{background:var(--hot)}
#pause{width:40px;height:40px;border-radius:50%;background:var(--s2);border:1px solid var(--line);font-size:13px}
.seg{display:flex;background:var(--s1);border:1px solid var(--line);border-radius:14px;padding:3px;margin-top:10px;gap:3px}
.seg button{flex:1;height:36px;border:0;border-radius:11px;background:none;color:var(--dim);font-size:13px;font-weight:600}
.seg button.on{background:linear-gradient(120deg,var(--pri),var(--pri2));color:var(--onpri)}
#tools{margin-top:8px}#search{width:100%;height:46px;border-radius:14px;border:1px solid var(--line);background:var(--s1);padding:0 16px;outline:0}
.chips{display:flex;gap:8px;overflow-x:auto;padding-top:8px;scrollbar-width:none}
.chip{flex:none;height:34px;padding:0 13px;border-radius:99px;border:1px solid var(--line);background:var(--s1);font-size:13px}
.chip.on{border-color:var(--pri);color:var(--pri)}
main{flex:1;overflow-y:auto;padding:12px 12px 20px;-webkit-mask-image:linear-gradient(transparent,#000 18px);mask-image:linear-gradient(transparent,#000 18px)}
nav{display:flex;background:var(--solid);border-top:1px solid var(--line);padding:7px 0 8px}
nav button{flex:1;background:none;border:0;color:var(--dim);font-size:11px;font-weight:600;display:grid;justify-items:center;gap:3px;min-height:50px}
nav i{display:grid;place-items:center;width:56px;height:30px;border-radius:15px}
nav svg{width:21px;height:21px;fill:none;stroke:currentColor;stroke-width:1.9;stroke-linecap:round;stroke-linejoin:round}
nav .on{color:var(--tx)}nav .on i{background:var(--s2);color:var(--pri)}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(330px,100%),1fr));gap:12px;align-items:start}
.card{background:linear-gradient(160deg,var(--s2),var(--s1));border:1px solid var(--line);border-radius:22px;padding:16px;min-width:0}
.wide{grid-column:1/-1}
.ch{display:flex;justify-content:space-between;align-items:center;gap:10px;margin-bottom:12px}
.ch b{font-size:16px;font-weight:700}.ch small{display:block;color:var(--dim);font-size:12px;overflow-wrap:anywhere}
.health{font-size:20px;font-weight:700;letter-spacing:-.3px}.issues{display:flex;flex-wrap:wrap;gap:6px;margin-top:8px}
.tag{font-size:12px;padding:4px 10px;border-radius:99px;background:var(--s2);border:1px solid currentColor}
.rings{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-top:14px;text-align:center}.rings .ring{width:100%;max-width:124px}.rings small{display:block;color:var(--dim);font-size:12px}
.hero{display:flex;gap:14px;align-items:center}
.ring{width:108px;flex:none}.ring text{fill:var(--tx);font-weight:700;font-size:25px}.ring .u{fill:var(--dim);font-size:12px;font-weight:500}
.spark{flex:1;min-width:0}.spark canvas{height:84px}canvas{width:100%;display:block}
.stats{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px;margin-top:12px}
.stat{background:var(--s1);border:1px solid var(--line);border-radius:14px;padding:8px 10px;min-height:54px;min-width:0}
.stat small{color:var(--dim);font-size:11px;display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.stat b{display:block;overflow:hidden;text-overflow:ellipsis;font-size:clamp(12px,3.9vw,15px);font-weight:650;white-space:nowrap;font-variant-numeric:tabular-nums}
.bar{height:5px;border-radius:3px;background:var(--line);overflow:hidden}.bar i{display:block;height:100%;background:linear-gradient(90deg,var(--pri),var(--pri2))}
.cores{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:8px 14px;margin-top:10px}
.cores div small{display:flex;justify-content:space-between;color:var(--dim);font-size:11px;margin-bottom:3px}
.link{background:none;border:0;color:var(--pri);font-size:13px;font-weight:600;min-height:44px;margin:4px 0 -10px}
.row{display:flex;align-items:center;gap:12px;min-height:56px;padding:8px 0;border-top:1px solid var(--line)}.row:first-of-type{border-top:0}
.row .n{flex:1;min-width:0;overflow-wrap:anywhere}.row .n small{display:block;color:var(--dim);font-size:11px}
.row .v{font-weight:650;white-space:nowrap;text-align:right;font-variant-numeric:tabular-nums}.row .v small{display:block;color:var(--dim);font-weight:400;font-size:11px}
.av{width:36px;height:36px;border-radius:12px;display:grid;place-items:center;font-weight:700;flex:none}
.group{padding:4px 16px}.gh{display:flex;justify-content:space-between;align-items:center;min-height:52px;font-weight:700;gap:8px}.gh span{color:var(--dim);font-weight:400;font-size:12px;white-space:nowrap}
.warn{color:var(--warn)!important;fill:var(--warn)!important}.hot{color:var(--hot)!important;fill:var(--hot)!important}
.empty{text-align:center;padding:32px 16px;color:var(--dim)}.empty b{display:block;color:var(--tx);font-size:18px;margin-bottom:8px}
.empty ol{text-align:left;margin:14px auto;max-width:320px;padding-left:20px;display:grid;gap:8px}
.btn{height:48px;border-radius:15px;border:0;background:linear-gradient(120deg,var(--pri),var(--pri2));color:var(--onpri);font-weight:700;padding:0 22px;width:100%}
.btn.alt{background:var(--s2);border:1px solid var(--line);color:var(--tx)}
label.f{display:block;color:var(--dim);font-size:12px;margin-bottom:10px}
.f input,.f select{display:block;width:100%;height:46px;margin-top:4px;background:var(--solid);border:1px solid var(--line);border-radius:12px;color:var(--tx);padding:0 13px}
.sw{display:flex;justify-content:space-between;align-items:center;min-height:48px}.sw input{width:22px;height:22px;accent-color:var(--pri)}
#scrim{position:fixed;inset:0;background:#000a;z-index:5}
#sheet{position:fixed;left:0;right:0;bottom:0;max-width:640px;margin:auto;background:var(--solid);border:1px solid var(--line);border-radius:28px 28px 0 0;padding:20px 16px;z-index:6;max-height:86%;overflow:auto}
[hidden]{display:none!important}
#scrim{opacity:0;transition:opacity .22s}#scrim.in{opacity:1}
#sheet{transform:translateY(105%);transition:transform .28s cubic-bezier(.2,.8,.2,1)}#sheet.in{transform:none}
#scrim:not(.in),#sheet:not(.in){pointer-events:none}
.wait{height:4px;border-radius:2px;overflow:hidden;background:rgba(255,255,255,.08);margin:18px auto;max-width:220px}.wait i{display:block;height:100%;width:40%;background:var(--pri);animation:wait 1.2s ease-in-out infinite}@keyframes wait{from{transform:translateX(-100%)}to{transform:translateX(250%)}}
main.enter{animation:enter .24s ease-out}@keyframes enter{from{opacity:0;transform:translateY(10px)}}
.row[data-proc],.row[data-pid]{user-select:none;-webkit-user-select:none;border-radius:12px;transition:background .18s,opacity .25s,transform .25s}
.row.sel{background:color-mix(in srgb,var(--pri) 14%,transparent)}
.row .av{transition:transform .18s}.row.sel .av{transform:scale(.86);background:var(--pri)!important;color:var(--onpri)!important}
.row.pop .av{animation:pop .22s ease-out}@keyframes pop{50%{transform:scale(1.18)}}
.row.pending{opacity:.45}.row.gone{opacity:0;transform:translateX(70px)}
.end{flex:none;height:34px;padding:0 12px;border-radius:10px;border:1px solid var(--hot);background:none;color:var(--hot);font-size:12px;font-weight:700}
.btn.danger{background:var(--hot);color:#2b0309}.btn:active,.end:active,.chip:active{transform:scale(.96)}.btn,.end,.chip{transition:transform .1s}
.pair{display:flex;gap:8px;margin-top:14px}
.trio{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}.trio .btn{padding:0;font-size:13px}.job{margin-bottom:12px}.job small{display:flex;justify-content:space-between;color:var(--dim);font-size:12px;margin-top:4px}
#bar{position:fixed;left:12px;right:12px;bottom:84px;max-width:616px;margin:auto;display:flex;align-items:center;gap:8px;padding:10px 10px 10px 16px;background:var(--solid);border:1px solid var(--line);border-radius:20px;box-shadow:0 12px 32px #0009;z-index:4;transform:translateY(160%);visibility:hidden;transition:transform .25s cubic-bezier(.2,.8,.2,1),visibility .25s}
#bar.in{transform:none;visibility:visible}#bar .btn{padding:0 12px!important}#bar b{flex:1;font-size:13px;font-variant-numeric:tabular-nums}#bar .btn{width:auto;height:40px;padding:0 16px}
#toast{position:fixed;left:16px;right:16px;bottom:88px;max-width:500px;margin:auto;padding:13px 16px;border-radius:14px;background:var(--tx);color:#0b0f17;font-weight:600;z-index:8;opacity:0;transform:translateY(16px);pointer-events:none;transition:.25s}#toast.in{opacity:1;transform:none}body:has(#sheet.in) #toast{bottom:auto;top:24px}#sheet .trio,#sheet .pair:last-child{position:sticky;background:var(--solid);z-index:1}#sheet .pair:last-child{bottom:-20px;padding:8px 0 20px;margin-bottom:-20px}#sheet .trio{position:static}
body.selecting main{padding-bottom:110px}

/* Flat, grouped look: one accent, no gradients, hairline rows. */
header{padding:16px 16px 8px}h1{font-size:28px;line-height:34px;font-weight:700;letter-spacing:-.4px}
#status{display:none}#pause{border:0;background:var(--s1);width:48px;height:48px}
#host{display:flex;align-items:center;gap:6px;background:none;border:0;padding:0;min-height:32px;font-size:14px;color:var(--dim);max-width:100%}
#host:before{content:"";width:8px;height:8px;flex:none;border-radius:50%;background:var(--dim)}#host.ok:before{background:var(--pri)}#host.bad:before{background:var(--hot)}#host.off:before{background:var(--warn)}
#host.tap:after{content:"";width:6px;height:6px;border:solid currentColor;border-width:0 1.5px 1.5px 0;transform:rotate(45deg);margin:-3px 0 0 2px}
.seg{border:0;background:var(--s1);border-radius:12px;padding:2px;gap:2px}.seg button{height:44px;border-radius:10px;font-size:14px}.seg button.on{background:var(--pri);color:var(--onpri)}
#search{border:0;border-radius:12px}.chip{height:40px;border:0;font-size:14px}.chip.on{background:var(--pri);color:var(--onpri);font-weight:600}
main{padding:8px 16px 24px}nav{background:var(--bg)}nav button{font-size:12px}nav i{height:28px}nav .on,nav .on i{color:var(--pri);background:none}
.card{background:var(--s1);border:0;border-radius:16px}.ch b{font-size:17px}.ch small,.rings small,.row .n small,.row .v small,.gh span{font-size:12px}
.stats{gap:0;border-top:1px solid var(--line);padding-top:10px}.stat{background:none;border:0;border-radius:0;padding:2px 8px 2px 0;min-height:44px}.stat small{font-size:12px}.stat b{font-size:clamp(13px,4vw,17px)}
.health{font-size:22px}.issues{display:block;margin-top:8px}
.tag{display:flex;width:100%;align-items:center;gap:10px;min-height:48px;padding:6px 0;background:none;border:0;border-top:1px solid var(--line);border-radius:0;text-align:left;font-size:15px}
.tag i{flex:none;width:22px;height:22px;border-radius:50%;border:1.5px solid currentColor;display:grid;place-items:center;font:700 13px/1 system-ui}.tag span{flex:1;color:var(--tx)}.tag small{display:block;color:var(--dim);font-size:12px}.tag em{font-style:normal;color:var(--dim);font-size:20px}
.tag.busy{color:var(--pri)}
.btn{border-radius:12px;background:var(--pri);font-size:16px;font-weight:600}.btn.alt{background:var(--s2);border:0}.btn.danger{background:var(--hot)}.empty .btn.alt{background:none;color:var(--pri)}
.gh{min-height:52px}.row{border-color:var(--line)}.av{border-radius:10px;background:var(--s2)!important;color:var(--tx)!important}
.end{height:44px;border-radius:10px}
#sheet{border:0;border-radius:24px 24px 0 0}#bar{border-radius:16px;box-shadow:none}
/* Settings as grouped rows with switches */
label.f{display:flex;align-items:center;justify-content:space-between;gap:12px;min-height:52px;margin:0;border-top:1px solid var(--line);color:var(--tx);font-size:15px}
.f input,.f select{width:52%;flex:none;height:40px;margin:0;border:0;background:var(--s2);text-align:right;text-align-last:right;border-radius:10px}.f input[type=number]{width:84px}
div.f{display:block;color:var(--dim);font-size:13px;margin:0}div.f .btn{margin-top:8px}
.sw{gap:12px;border-top:1px solid var(--line);min-height:52px;font-size:15px}
.sw input{appearance:none;-webkit-appearance:none;flex:none;width:52px;height:32px;border-radius:16px;background:#48484a;position:relative;transition:background .2s}
.sw input:after{content:"";position:absolute;top:2px;left:2px;width:28px;height:28px;border-radius:50%;background:#fff;transition:transform .2s}
.sw input:checked{background:var(--pri)}.sw input:checked:after{transform:translateX(20px)}
#form .card>.btn{margin-top:8px}.row[data-proc],.row[data-pid]{border-radius:0}
.seen{margin-top:14px;font-size:13px}
@media(prefers-reduced-motion:reduce){*{transition:none!important;animation:none!important}}
@media(min-width:900px){body{padding-left:92px}nav{position:fixed;left:0;top:0;bottom:0;width:92px;flex-direction:column;justify-content:center;gap:10px;border-top:0;border-right:1px solid var(--line)}nav button{flex:none}}
'''
css += open('theme.css',encoding='utf-8').read()+open('trends.css',encoding='utf-8').read()+open('tablet.css',encoding='utf-8').read()
body=r'''
<header><div class="top"><button id="back" type="button" aria-label="Back" data-act="back" hidden><svg viewBox="0 0 24 24"><path d="m15 5-7 7 7 7"/></svg></button><div><h1 id="head">PC Monitor</h1><button id="host" type="button"></button><p id="device" hidden></p></div><div id="status" class="pill">Connecting</div><button id="pause" aria-label="Pause">❚❚</button></div>
<div class="seg" id="seg"><button data-m="auto">Auto</button><button data-m="ts">Tailscale</button><button data-m="lan">Home Wi-Fi</button></div>
<div id="tools" hidden><div id="ptab"></div><input id="search" type="search" aria-label="Search programs or sensors" placeholder="Search"><div class="chips" id="chips"></div></div></header>
<div id="pausebar" role="status" hidden><span>Paused. Readings are not updating.</span><button type="button">Resume</button></div><main id="main"></main><section id="side" aria-label="Details" hidden></section>
<div id="phone-actions" hidden><p id="form-errors" class="form-errors" role="alert"></p><button class="btn" type="submit" form="form">Save phone settings</button></div>
<nav>
<button data-t="dash"><i><svg viewBox="0 0 24 24"><path d="M4 4h7v9H4zM13 4h7v5h-7zM13 11h7v9h-7zM4 15h7v5H4z"/></svg></i>Home</button>
<button data-t="proc"><i><svg viewBox="0 0 24 24"><path d="M3 12h4l3-8 4 16 3-8h4"/></svg></i>Programs</button>
<button data-t="act"><i><svg viewBox="0 0 24 24"><path d="M12 7v5l3 2M21 12a9 9 0 1 1-9-9 9 9 0 0 1 9 9z"/></svg></i>Activity</button>
<button data-t="all"><i><svg viewBox="0 0 24 24"><path d="M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01"/></svg></i>Sensors</button>
<button data-t="set"><i><svg viewBox="0 0 24 24"><path d="M4 7h10M18 7h2M4 17h2M10 17h10M16 4v6M8 14v6"/></svg></i>Settings</button>
</nav>
<div id="bar"><b id="count"></b><button class="btn alt" data-act="selall">All</button><button class="btn alt" data-act="selnone">Cancel</button><button class="btn alt" data-act="pausesel">Pause</button><button class="btn danger" data-act="endsel">End</button></div>
<div id="toast" role="status"></div><div id="scrim"></div><div id="sheet"></div>
'''
head_js=r'''
const $=s=>document.querySelector(s),main=$('#main');
const esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const load=(k,d)=>{try{return JSON.parse(localStorage.getItem(k))||d}catch(e){return d}};
const save=(k,v)=>{try{localStorage.setItem(k,JSON.stringify(v))}catch(e){}};
// What this device is called in the texts. The layout depends on the window, this on the whole screen.
const DEV=Math.min(screen.width,screen.height)>=600?'tablet':'phone';
const NAMES={ts:'Tailscale',lan:'Home Wi-Fi'};
// Android keeps the key. The page only remembers that there is one.
const KEPT='kept';
const blank=h=>({host:h,port:'8085',user:'',pass:'',key:''});
let cfg=load('cfg3',null);const hadApp=!!(cfg||load('cfg',null));
if(!cfg){const o=load('cfg',{});cfg={mode:'auto',ts:blank(''),lan:blank(''),every:o.every||'1000',warn:o.warn&&+o.warn!==70?o.warn:75,hot:o.hot&&+o.hot!==85?o.hot:88,awake:o.awake!==false,vibrate:true,black:false,accent:'teal',design13:true,win:'120'};
 if(o.host){const p=o.host.startsWith('100.')?cfg.ts:cfg.lan;p.host=o.host;p.port=o.port||'8085';p.user=o.user||'';p.pass=o.pass||''}save('cfg3',cfg)}
if(!cfg.design13){if(cfg.accent==='teal'||!cfg.accent)cfg.accent='steel';cfg.design13=true;save('cfg3',cfg)}
if(!['steel','teal','violet','blue','amber'].includes(cfg.accent))cfg.accent='teal';
let sensors=[],byId={},stats={},tab='dash',filter='All',collapsed=new Set(),showCores=false,sheetId=null,touching=false,error='',paused=false;
let hist=null,histError='',range=3600,hBusy=0,hTimer,historyKind='all',historyCursor=null;
let popped=null,sel=new Set(),selecting=false,asking=null,pending=new Set(),animating=false,pressed=false,held=[],pressTimer,toastTimer,
    pLast=0,procs=[],procInfo=null,procError='',sort='CPU',grouped=true,procKey=null;
let active=cfg.mode==='lan'?'lan':cfg.mode==='ts'?'ts':'lan',gen=0,sBusy=0,pBusy=0,sTimer,pTimer,lastBuzz=0;
const cap=()=>Math.min(900,Math.round(+cfg.win/(+cfg.every/1000)));
'''
app_js=r'''
// Replies from the PC travel over plain HTTP, so someone on the network could change them. Everything in them is
// turned into a plain number, yes/no or text here, before the app uses it, and text is escaped where it is shown.
const list=v=>[].concat(v===undefined||v===null?[]:v).filter(x=>x&&typeof x==='object'),text=v=>v===undefined||v===null||typeof v==='object'?'':String(v),
 orNull=v=>(typeof v==='number'||typeof v==='string'&&v.trim()!=='')&&Number.isFinite(+v)?+v:null,whole=v=>orNull(v)||0;
const cleanProcess=p=>({pid:whole(p.pid),name:text(p.name)||'Unknown',cpu:whole(p.cpu),mem:whole(p.mem),gpu:whole(p.gpu),vram:whole(p.vram),io:whole(p.io),threads:whole(p.threads),start:whole(p.start),ppid:whole(p.ppid),up:whole(p.up),parent:text(p.parent),file:text(p.file),low:!!p.low,watched:!!p.watched,paused:!!p.paused,self:!!p.self,conn:orNull(p.conn),win:!!p.win});
const cleanPower=p=>p&&Object.keys(PW).includes(p.a)?{a:p.a,in:whole(p.in)}:null;
const cleanSession=g=>g&&typeof g==='object'?{exe:text(g.exe),name:text(g.name)||'Game',since:whole(g.since),start:whole(g.start),end:whole(g.end),secs:whole(g.secs),gpuMax:orNull(g.gpuMax),cpuMax:orNull(g.cpuMax),gpuTemp:orNull(g.gpuTemp),cpuTemp:orNull(g.cpuTemp)}:null;
const cleanGaming=g=>g&&typeof g==='object'?{on:!!g.on,locked:!!g.locked,gpuTemp:orNull(g.gpuTemp),cpuTemp:orNull(g.cpuTemp),now:g.on?cleanSession(g.now):null,last:g.on?cleanSession(g.last):null,ask:g.on&&g.ask&&text(g.ask.exe)?{exe:text(g.ask.exe),name:text(g.ask.name)||text(g.ask.exe)}:null}:null;
const cleanInfo=j=>({gaming:cleanGaming(j.gaming),host:text(j.host),os:text(j.os),uptime:orNull(j.uptime),power:j.power===undefined?undefined:cleanPower(j.power),alerts:Trend.cleanBrief(j.alerts)});
const cleanHistory=j=>({every:whole(j.every)>0?whole(j.every):30,alerts:!!j.alerts,samples:list(j.samples).map(s=>{const o={t:orNull(s.t)};for(const k of HKEYS)o[k]=orNull(s[k]);return o}),sessions:list(j.sessions).map(cleanSession),events:list(j.events).map(e=>({t:whole(e.t),level:text(e.level),text:text(e.text),a:whole(e.a)}))});
const cleanSettings=j=>({notify:!!j.notify,allowEnd:!!j.allowEnd,allowPower:!!j.allowPower,gpuTemp:orNull(j.gpuTemp),cpuTemp:orNull(j.cpuTemp),ramPercent:orNull(j.ramPercent),diskPercent:orNull(j.diskPercent)});
const cleanResults=j=>list(j&&j.results).map(x=>({ok:!!x.ok,pid:whole(x.pid),name:text(x.name),error:text(x.error)}));
const GB=b=>b>=1073741824?(b/1073741824).toFixed(1)+' GB':Math.round(b/1048576)+' MB';
const rate=b=>b>=1048576?(b/1048576).toFixed(1)+' MB/s':Math.round(b/1024)+' KB/s';
const ago=s=>s>=86400?Math.floor(s/86400)+'d '+Math.floor(s%86400/3600)+'h':s>=3600?Math.floor(s/3600)+'h '+Math.floor(s%3600/60)+'m':Math.floor(s/60)+'m';
const hue=n=>[...n].reduce((a,c)=>(a*31+c.charCodeAt(0))%360,7);
const groupFor=k=>groups(k[0]==='g').find(g=>g.key===k);
// Many parts of a screen ask for the same list, so the sums are made once for each reply.
let summed={};
function groups(force){if(summed.of===procs&&(grouped||force))return summed.list.slice();if(!grouped&&!force)return procs.map(p=>Object.assign({key:'p'+p.pid,count:1,list:[p]},p));
 const m=new Map();procs.forEach(p=>{let g=m.get(p.name);if(!g)m.set(p.name,g={key:'g'+p.name,name:p.name,cpu:0,mem:0,gpu:0,vram:0,io:0,threads:0,conn:null,count:0,list:[]});
  ['cpu','mem','gpu','vram','io','threads'].forEach(k=>g[k]+=p[k]);if(p.conn!==null)g.conn=(g.conn||0)+p.conn;g.count++;g.list.push(p)});summed={of:procs,list:[...m.values()],most:{}};return summed.list.slice()}
const by={CPU:(a,b)=>b.cpu-a.cpu||b.mem-a.mem,Memory:(a,b)=>b.mem-a.mem,GPU:(a,b)=>b.gpu-a.gpu||b.vram-a.vram,Disk:(a,b)=>b.io-a.io,VRAM:(a,b)=>b.vram-a.vram,Connections:(a,b)=>(b.conn||0)-(a.conn||0),Name:(a,b)=>a.name.localeCompare(b.name)};
const tid=p=>Number(p.pid)+'-'+Number(p.start||0);
const can=g=>g.list.filter(p=>!p.self);
const picked=g=>{const c=can(g);return c.length>0&&c.every(p=>sel.has(tid(p)))};
const valueOf=(g,mode)=>({CPU:g.cpu.toFixed(g.cpu<10?1:0)+'%',Memory:GB(g.mem),GPU:Math.min(100,g.gpu).toFixed(0)+'%',VRAM:GB(g.vram),Disk:rate(g.io),Connections:String(g.conn===null?'—':g.conn),Name:GB(g.mem)})[mode];
/** One program: what it uses, a bar to compare with the others, and what is set for it. */
function procRow(g,mode){const here=inSide()&&(g.key===procKey||!grouped&&'g'+g.name===procKey),on=selecting&&picked(g),wait=g.list.some(p=>pending.has(tid(p))),state=wait?'Working…':g.list.some(p=>p.paused)?'Paused':g.list.some(p=>p.watched)?'Watching':g.list.some(p=>p.low)?'Low priority':g.list.every(p=>p.self)?'Monitor helper':'';
 const most=k=>{const all=groups(true);return summed.most[k]||(summed.most[k]=Math.max(1,...all.map(x=>x[k]||0)))},share={CPU:g.cpu,GPU:g.gpu,Memory:g.mem/most('mem')*100,Name:g.mem/most('mem')*100,VRAM:g.vram/most('vram')*100,Disk:g.io/most('io')*100,Connections:(g.conn||0)/most('conn')*100}[mode],color={CPU:'cpu',GPU:'gpu',VRAM:'gpu',Memory:'ram',Name:'ram'}[mode]||'net';
 const more={CPU:GB(g.mem),GPU:GB(g.vram)+' VRAM',Memory:'CPU '+valueOf(g,'CPU'),Name:'CPU '+valueOf(g,'CPU'),VRAM:'GPU '+valueOf(g,'GPU'),Disk:'CPU '+valueOf(g,'CPU'),Connections:g.conn===1?'connection':'connections'}[mode];
 return `<div class="row process-row${on?' sel':''}${here?' cur':''}${popped===g.key?' pop':''}${wait?' pending':''}" data-proc="${esc(g.key)}"${here?' aria-current="true"':''} role="button" tabindex="0" aria-label="${esc(nice(g.name))}, open details">${on?'<div class="av">✓</div>':avatar(g.name)}<div class="n"><span class="pname">${esc(nice(g.name))}</span>${g.count>1?' <span class="proc-count">'+Number(g.count)+'</span>':g.key[0]==='p'?' <span class="proc-count">PID '+Number(g.pid)+'</span>':''}${state?' <span class="proc-state">'+esc(state)+'</span>':''}<span class="gauge ${color}"><i style="width:${Math.max(0,Math.min(100,share)).toFixed(1)}%"></i></span></div><div class="v">${valueOf(g,mode)}<small>${more}</small></div></div>`}
function noProc(){return `<div class="empty"><b>${esc(procError||'Loading programs…')}</b>Check that the PC Monitor helper is running on the PC.</div>`}
function summaryCard(){const sum=k=>procs.reduce((a,p)=>a+(Number.isFinite(+p[k])?+p[k]:0),0);
 return `<section class="card process-summary"><div class="summary-grid"><div><small>Processes</small><b>${procs.length}</b></div><div><small>Combined CPU</small><b>${Math.min(100,sum('cpu')).toFixed(0)}%</b></div><div><small>Private memory</small><b>${GB(sum('mem'))}</b></div></div></section>`}
function processes(){if(ptab==='games'&&cfg[active].key)return gamesView();if(!procInfo||!cfg[active].key)return noProc();
 const q=$('#search').value.trim().toLowerCase(),l=groups().filter(g=>g.name.toLowerCase().includes(q)||g.list.some(p=>String(p.pid)===q)).sort(by[sort]);
 if(selecting){const at=k=>{const i=held.indexOf(k);return i<0?1e9:i};l.sort((a,b)=>at(a.key)-at(b.key))}held=l.map(g=>g.key);
 return `${two()?'':summaryCard()}<div class="section-label proc-heading"><h2>${grouped?'Programs':'Processes'} <small>${l.length}</small></h2><button type="button" class="plain" data-act="by-pid">${grouped?'Show each process':'Group by program'}</button></div><section class="card group process-list">${l.length?l.map(g=>procRow(g,sort)).join(''):'<div class="empty">Nothing matches.</div>'}</section>`}
// Load readings can swing between 0 and 99 from one second to the next, so the headline uses a 10 s average.
// --- Home: which view is shown, the order of its cards and the pinned sensors. Kept on this phone only. The keys that
// 16.5 used (pins, cfg.glance) are read once and left alone, so that going back still works.
const CARDS={detail:[['cpu','CPU'],['gpu','GPU'],['ram','RAM'],['disk','Storage'],['net','Network'],['other','Cooling'],['programs','Top programs'],['power','Power']],
 glance:[['cpu','CPU'],['gpu','GPU'],['ram','RAM']],
 gaming:[['gpuTemp','GPU temperature'],['gpuLoad','GPU load'],['cpuTemp','CPU temperature'],['cpuLoad','CPU load'],['vram','Graphics memory'],['ramLoad','RAM'],['gpuHot','GPU hot spot'],['gpuFan','GPU fan']]};
const HIDDEN={detail:[],glance:[],gaming:['gpuHot','gpuFan']},VIEWS={detail:'Detail',glance:'Glance',gaming:'Gaming'},MAXPINS=8;
const freshView=v=>({order:CARDS[v].map(c=>c[0]),hidden:HIDDEN[v].slice()});
function cleanHome(h){h=h&&typeof h==='object'&&!Array.isArray(h)?h:{};const out={v:1,view:VIEWS[h.view]?h.view:'detail',gaming:h.v2===true?h.gaming!==false:true,v2:true,act:whole(h.act)||Math.floor(Date.now()/1000),auto:h.auto!==false,back:VIEWS[h.back]?h.back:'',game:text(h.game),seen:whole(h.seen),teal:h.teal===true,atab:h.atab==='alerts'?'alerts':'trends',per:['day','week','month'].includes(h.per)?h.per:'day',tm:text(h.tm)||'gpuTemp',seenAlerts:(Array.isArray(h.seenAlerts)?h.seenAlerts:[]).map(whole).filter(Boolean).slice(-200),views:{},pins:[]};
 for(const v in CARDS){const all=CARDS[v].map(c=>c[0]),w=h.views&&h.views[v],ok=w&&Array.isArray(w.order)&&Array.isArray(w.hidden),order=ok?[...new Set(w.order.filter(c=>all.includes(c)))]:[];
  // Cards that this version adds go to the end. A new one that starts hidden stays hidden.
  const added=all.filter(c=>!order.includes(c));out.views[v]=ok?{order:order.concat(added),hidden:all.filter(c=>w.hidden.includes(c)||(added.includes(c)&&HIDDEN[v].includes(c)))}:freshView(v)}
 const ids=new Set();for(const p of Array.isArray(h.pins)?h.pins:[]){const id=text(p&&p.id);if(id&&!ids.has(id)){ids.add(id);out.pins.push({id,type:text(p.type),name:text(p.name),hw:text(p.hw)})}}
 if(out.view==='gaming'&&!out.gaming)out.view='detail';return out}
function firstHome(){const old=load('pins',[]);return cleanHome({view:cfg.glance?'glance':'detail',pins:(Array.isArray(old)?old:[]).map(id=>({id})),teal:hadApp&&cfg.accent!=='teal'})}
let home=load('home1',null);home=home&&typeof home==='object'&&home.v===1?cleanHome(home):firstHome();
const saveHome=()=>save('home1',home);saveHome();
// A sensor's id holds position numbers, which new hardware or a driver can change. Then the only sensor with the same
// name, type and hardware is used. With two of them nothing is guessed.
// Numbers move when a drive or card is added, so the name has to match too.
function pinSensor(p){const at=byId[p.id];if(!p.name)return at||null;const same=s=>s.type===p.type&&s.name===p.name&&s.hw===p.hw;if(at&&same(at))return at;const l=sensors.filter(same);return l.length===1?l[0]:null}
const pinOf=id=>home.pins.find(p=>{const s=pinSensor(p);return s&&s.id===id});
const pinFrom=s=>({id:s.id,type:s.type,name:s.name,hw:s.hw});
function learnPins(){let change=false;for(const p of home.pins){const s=byId[p.id];if(s&&!p.name){Object.assign(p,pinFrom(s));change=true}}if(change)saveHome()}
function togglePin(id){const s=byId[id],p=pinOf(id);if(p)home.pins=home.pins.filter(x=>x!==p);else if(home.pins.length>=MAXPINS){toast('Home holds '+MAXPINS+' pinned sensors. Remove one with Edit first.');return}else if(s)home.pins.push(pinFrom(s));saveHome()}
// Short names say too little on a tile: "Temperature" becomes "SSD temperature" from the hardware it belongs to.
const pinName=p=>!p.name?'Pinned sensor':/^(temperature|used space|fan|control)$/i.test(p.name)?(/^\/(nvme|ssd|hdd|ata|storage|scsi)/.test(p.id)?'Drive ':'')+p.name.toLowerCase():p.name;

// --- Games. The PC notices them; this phone only shows what the PC says. home.gaming is what the PC said last.
const gaming=()=>procInfo&&procInfo.gaming,gameNow=()=>home.gaming&&gaming()&&gaming().now||null;
const inGaming=()=>home.view==='gaming';
function gameChange(){if(!procInfo)return;const g=gaming();
 if(g&&home.gaming!==g.on){home.gaming=g.on;if(!g.on){if(home.view==='gaming')home.view='detail';home.game=home.back='';gl=null}saveHome();if(tab==='proc')chips()}
 if(!home.gaming)return;const n=g&&g.now,key=n?n.exe+' '+n.since:'';if(key===home.game)return;
 if(n){if(home.auto&&home.view!=='gaming'){home.back=home.view;home.view='gaming';if(tab==='dash')main.scrollTop=0}}
 else{if(home.back&&home.view==='gaming')home.view=home.back;home.back=''}
 home.game=key;saveHome()}
function setView(v){if(!VIEWS[v])return;home.view=v;home.back='';saveHome();main.scrollTop=0;render()}
const levels=()=>{const g=gaming(),n=gameNow();return g?{gpu:n&&n.gpuTemp!==null?n.gpuTemp:g.gpuTemp,cpu:n&&n.cpuTemp!==null?n.cpuTemp:g.cpuTemp}:{gpu:null,cpu:null}};
const near=(s,at)=>!finite(s)?'':at===null?level(s):s.n>=at?'hot':s.n>=at-5?'warn':'';
const played=s=>s>=3600?Math.floor(s/3600)+' h '+Math.floor(s%3600/60)+' min':Math.max(1,Math.floor(s/60))+' min';
const peak=n=>n===null?'—':Math.round(n)+' °C';
const sessionLine=g=>'Highest GPU '+peak(g.gpuMax)+' · Highest CPU '+peak(g.cpuMax);
function steady(s){const a=s&&stats[s.id];if(!a||!a.h.length)return s;const l=a.h.slice(-Math.max(1,Math.round(10000/+cfg.every))).filter(Number.isFinite);if(!finite(s)||!l.length)return s;const n=l.reduce((x,y)=>x+y,0)/l.length;return Object.assign({},s,{n,value:n.toFixed(1)+' %'})}
function main3(){const d=devices(),of=k=>d.find(x=>x.kind===k);const c=of('cpu'),g=of('gpu'),r=of('ram');
 return{d,cl:c&&steady(find(c.list,'load','total')),ct:c&&(find(c.list,'temperature','tctl|tdie|package')||find(c.list,'temperature','.')),gl:g&&(find(g.list,'load','gpu core')||find(g.list,'load','d3d 3d')),gt:g&&find(g.list,'temperature','gpu core'),
 vu:g&&(find(g.list,'smalldata|data','gpu memory used')||find(g.list,'smalldata|data','dedicated memory used')),vt:g&&find(g.list,'smalldata|data','gpu memory total'),rl:r&&find(r.list,'load','^memory$')}}
function issues(m){const out=[];
 const most=(f,k)=>{const g=procs.length&&cfg[active].key&&groups(true).sort(by[f])[0];return g&&g[k]>0?'Most: '+nice(g.name)+' ('+valueOf(g,f)+')':''};
 const add=(l,text,who,go)=>out.push([l,text,who,go]),part=s=>{const d=m.d.find(x=>x.list.includes(s)),k=d&&d.kind;return['cpu','gpu','disk'].includes(k)?k+(k==='disk'?'':':temp')+'|'+d.list[0].dev:''};
 const lv=levels(),mark=s=>inGaming()&&s===m.gt?near(s,lv.gpu):inGaming()&&s===m.ct?near(s,lv.cpu):level(s);
 const temps=sensors.filter(s=>/^temperature$/i.test(s.type)&&mark(s));if(temps.length){const w=temps.sort((a,b)=>Number(mark(b)==='hot')-Number(mark(a)==='hot')||b.n-a.n)[0];out.push([mark(w),w.name+' is '+tidy(w.value),'',part(w),w.id])}
 if(m.gl&&m.gl.n>=95&&!gameNow())add('busy','Graphics card fully used',most('GPU','gpu'),'gpu');
 if(m.vu&&m.vt&&memoryAmount(m.vu)/memoryAmount(m.vt)>=.9)add('warn','Graphics memory almost full',most('VRAM','vram'),'gpu:vram');
 if(m.cl&&m.cl.n>=90)add('busy','Processor very busy',most('CPU','cpu'),'cpu');
 if(m.rl&&m.rl.n>=85)add(m.rl.n>=95?'hot':'warn','Memory running low',most('Memory','mem'),'ram');
 sensors.filter(s=>/^load$/i.test(s.type)&&/used space/i.test(s.name)&&s.n>=90).forEach(s=>out.push(['warn','Drive '+Math.round(s.n)+'% full',s.hw,part(s)]));
 return out}
function small(label,l,t){return l?`<div data-id="${esc(l.id)}">${ring(l)}<small>${label}</small><b class="${level(t)}">${t?esc(t.value):'&nbsp;'}</b></div>`:''}
const dur=s=>s>=3600?Math.floor(s/3600)+'h '+Math.floor(s%3600/60)+'m':s>=60?Math.ceil(s/60)+' min':s+' s';
const PW={sleep:'Sleep',restart:'Restart',shutdown:'Shut down'};
function powerCard(){if(!cfg[active].key||!procInfo||procInfo.power===undefined)return'';const p=procInfo.power;
 return `<section class="card">${head('Power','')}${p?`<p class="warn" style="margin-bottom:10px;font-weight:600">${PW[p.a]} in ${Number(p.in)} s</p><button class="btn danger" data-act="pcancel">Cancel</button>`:
 `<div class="trio">${Object.keys(PW).map(k=>`<button class="btn alt" data-act="power" data-p="${k}">${PW[k]}</button>`).join('')}</div>`}</section>`}
// Overview puts the live readings and their hardware context together, without duplicate summary cards.
const finite=s=>!!s&&s.n!==null&&Number.isFinite(s.n);
const tidy=v=>short(v).replace(/^([\d.,]+?)(?:[.,]0)? ?%$/,'$1%').replace(/[.,]0 °C$/,' °C'),sensorText=s=>finite(s)?esc(tidy(s.value)):'—';
const memoryAmount=s=>{if(!finite(s))return NaN;const unit=String(s.value).match(/\b([kmgt]?i?b|bytes?)$/i);if(!unit)return NaN;const u=unit[1].toLowerCase();return s.n*({kb:1024,kib:1024,mb:1048576,mib:1048576,gb:1073741824,gib:1073741824,tb:1099511627776,tib:1099511627776}[u]||1)};
const gauge=(s,kind)=>`<div class="gauge ${kind}" aria-hidden="true"><i style="width:${finite(s)?Math.max(0,Math.min(100,s.n)):0}%"></i></div>`;
const instrumentTitle=(name,device,kind,still)=>`<div class="instrument-title"><span class="instrument-glyph ${kind}" aria-hidden="true">${{cpu:'<svg viewBox="0 0 24 24"><rect x="6" y="6" width="12" height="12" rx="2"/><path d="M9 3v3m6-3v3M9 18v3m6-3v3M3 9h3m-3 6h3m12-6h3m-3 6h3"/><rect x="9" y="9" width="6" height="6" rx="1"/></svg>',gpu:'<svg viewBox="0 0 24 24"><rect x="4" y="5" width="16" height="13" rx="2"/><circle cx="11" cy="11" r="3"/><path d="M7 18v3m3-3v3m3-3v3m4-16V3m-1 8h2m-2 3h2"/></svg>',ram:'<svg viewBox="0 0 24 24"><rect x="3" y="6" width="18" height="11" rx="2"/><path d="M6 17v3m4-3v3m4-3v3m4-3v3M7 10h2m3 0h2m3 0h1M7 13h2m3 0h2m3 0h1"/></svg>',disk:'<svg viewBox="0 0 24 24"><rect x="4" y="5" width="16" height="14" rx="3"/><path d="M4 14h16m-4 2h.01m-3 0h.01"/></svg>',net:'<svg viewBox="0 0 24 24"><path d="M8 20V4L4 8m4-4 4 4m4-4v16l4-4m-4 4-4-4"/></svg>',fan:'<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="2"/><path d="M12 10c0-4 4-5 4-2s-4 2-4 2m2 2c4 0 5 4 2 4s-2-4-2-4m-2 2c0 4-4 5-4 2s4-2 4-2m-2-2c-4 0-5-4-2-4s2 4 2 4"/></svg>'}[kind]||''}</span><div><h2>${name}</h2><p>${esc(device||'No sensor reported')}</p></div>${still||!device?'':CHEV}</div>`;
const trend=(s,kind,saved=SPARK[kind])=>finite(s)?`<div class="mini-trend ${kind}"><canvas data-g="${esc(s.id)}" data-s="${saved||''}" data-color="${kind}" aria-hidden="true"></canvas></div>`:'<div class="mini-trend unavailable">Unavailable</div>';
const viewBar=()=>`<div class="viewbar"><div class="view-control" role="group" aria-label="Home view">${Object.keys(VIEWS).filter(v=>v!=='gaming'||home.gaming).map(v=>`<button type="button" data-act="home-view" data-view="${v}" aria-pressed="${home.view===v}">${VIEWS[v]}</button>`).join('')}</div><button type="button" class="edit" data-act="edit" aria-label="Edit ${VIEWS[home.view]}">Edit</button></div>`;
const phoneWindow=()=>{const seconds=Math.max(1,Math.round((cap()-1)*Number(cfg.every)/1000));return seconds>=60?Math.round(seconds/60)+' min':seconds+' s'};
const moreHardware=new Set();
const tile=(id,label,value,sub,mark,extra='',big)=>`<button type="button" class="tile${big?' big':''}" ${!id?'disabled':id[0]==='@'?`data-act="page" data-p="${id.slice(1)}"`:`data-id="${esc(id)}"`}><span>${esc(label)}</span><strong class="${mark||''}">${value}</strong>${sub?`<em>${esc(sub)}</em>`:''}${extra}</button>`;
const bigText=s=>{if(!finite(s))return'—';const v=short(s.value),m=v.match(/^(-?[\d.,]+)\s*(.*)$/);if(!m)return esc(v);return (/°C|^%$/.test(m[2])?Math.round(s.n):esc(m[1]))+`<small>${esc(m[2])}</small>`};
function pinTiles(){if(!home.pins.length)return'';return `<div class="lab">Pinned</div><div class="tiles pins">${home.pins.map((p,i)=>{const s=pinSensor(p);return s?tile(s.id,pinName(p),bigText(s),'',level(s)):`<div class="tile"><span>${esc(pinName(p))}</span><strong class="gone">Not reported</strong><button type="button" class="plain" data-act="unpin" data-i="${i}" aria-label="Remove ${esc(pinName(p))}">Remove</button></div>`}).join('')}</div>`}
const tealCard=()=>home.teal&&cfg.accent!=='teal'?`<section class="card offer"><div><b>Try the new teal look</b><small>You can change it any time in Settings.</small></div><div class="offer-actions"><button type="button" class="btn alt" data-act="teal-no">Keep mine</button><button type="button" class="btn" data-act="teal-yes">Use teal</button></div></section>`:'';
// Shown once after a game, also when the app was closed meanwhile.
function endedCard(){const l=home.gaming&&gaming()&&gaming().last;if(!l||gameNow()||l.end<=home.seen||Date.now()/1000-l.end>43200)return'';
 const graph=hist&&hist.samples.filter(p=>p.t>=l.start&&p.t<=l.end&&p.gpuTemp!==null).length>2;
 return `<section class="card offer after-game"><div><b>${esc(l.name)} · ${played(l.end-l.start)}</b><small>${esc(sessionLine(l))}</small></div><div class="offer-actions"><button type="button" class="btn alt" data-act="ended" data-t="${l.end}">OK</button></div>${graph?`<button type="button" class="run" data-act="page" data-p="gpu:temp" aria-label="GPU temperature during this game. Open"><canvas data-run="${l.start}-${l.end}" data-color="gpu" aria-hidden="true"></canvas><span>GPU temperature</span></button>`:''}</section>`}
function gameTile(k,m){const lv=levels(),g=m.d.find(d=>d.kind==='gpu'),r=m.d.find(d=>d.kind==='ram'),graph=(s,c)=>finite(s)?`<canvas data-g="${esc(s.id)}" data-s="${{gpuTemp:'gpuTemp',cpuTemp:'cpuTemp',gpuLoad:'gpu',cpuLoad:'cpu',gpuHot:'hot'}[k]||''}" data-color="${c}" aria-hidden="true"></canvas>`:'',bar=(n,c)=>Number.isFinite(n)?`<div class="gauge ${c}"><i style="width:${Math.max(0,Math.min(100,n))}%"></i></div>`:'';
 const label=CARDS.gaming.find(c=>c[0]===k)[1],id=s=>finite(s)&&'@'+({gpuTemp:'gpu:temp',cpuTemp:'cpu:temp',cpuLoad:'cpu',vram:'gpu:vram',ramLoad:'ram'}[k]||'gpu'),at=n=>n===null?'':'Alert at '+n+' °C';
 if(k==='gpuTemp')return tile(id(m.gt),label,bigText(m.gt),at(lv.gpu),near(m.gt,lv.gpu),graph(m.gt,'gpu'),1);
 if(k==='cpuTemp')return tile(id(m.ct),label,bigText(m.ct),at(lv.cpu),near(m.ct,lv.cpu),graph(m.ct,'cpu'),1);
 if(k==='gpuLoad'){const c=g&&find(g.list,'clock','gpu core');return tile(id(m.gl),label,bigText(m.gl),finite(c)?short(c.value):'','',graph(m.gl,'gpu'),1)}
 if(k==='cpuLoad'){const c=topClock(m.d.find(d=>d.kind==='cpu'));return tile(id(m.cl),label,bigText(m.cl),finite(c)?short(c.value):'','',graph(m.cl,'cpu'),1)}
 if(k==='vram'){const x=memoryAmount(m.vu)/memoryAmount(m.vt);return tile(id(m.vu),label,bigText(m.vu),finite(m.vt)?'of '+short(m.vt.value):'',x>=.9?'warn':'',bar(x*100,'gpu'),1)}
 if(k==='ramLoad'){const u=r&&find(r.list,'data','memory used');return tile(id(m.rl),label,bigText(m.rl),finite(u)?short(u.value)+' used':'',level(m.rl),bar(m.rl?m.rl.n:NaN,'ram'),1)}
 if(k==='gpuHot'){const h=g&&find(g.list,'temperature','hot ?spot');return tile(id(h),label,bigText(h),'',level(h),graph(h,'gpu'),1)}
 const f=g&&find(g.list,'fan','.');return tile(id(f),label,bigText(f),'','',graph(f,'gpu'),1)}
const topClock=d=>d&&d.list.filter(s=>/^clock$/i.test(s.type)&&/core/i.test(s.name)&&!/effective|average/i.test(s.name)&&finite(s)).sort((a,b)=>b.n-a.n)[0];
function gamingView(m,cards){const g=gaming(),n=gameNow(),lv=levels(),stats=n?`<section class="card session"><div><small>Hottest GPU</small><b>${peak(n.gpuMax)}</b></div><div><small>Hottest CPU</small><b>${peak(n.cpuMax)}</b></div></section><button type="button" class="card gset" data-act="game"><span><b>Game settings</b><small>PC alerts at GPU ${lv.gpu} °C, CPU ${lv.cpu} °C</small></span>${CHEV}</button>`:'';
 const note=n?'':(g&&g.last?`<section class="card"><b>Last played: ${esc(g.last.name)}</b><p class="note">${played(g.last.end-g.last.start)} · ${esc(sessionLine(g.last))}</p></section>`:'')+'<button type="button" class="card gset" data-act="see-games"><span><b>Your games</b><small>Add one or change its alert levels</small></span>'+CHEV+'</button>';
 return `<div class="tiles game-tiles${cards.length>6?' many':''}">${cards.map(k=>gameTile(k,m)).join('')}</div>${stats}${note}`}
// Neighbouring cards share a grid. A CPU or GPU card without a partner takes the full width.
function detailCards(m,cards,top){const kinds=k=>m.d.filter(d=>k==='other'?!['cpu','gpu','ram','disk','net'].includes(d.kind):d.kind===k);
 const zone=k=>['cpu','gpu','ram'].includes(k)?'main':['disk','net','other'].includes(k)?'io':k,runs=[];
 for(const k of cards){const z=zone(k),last=runs[runs.length-1];if(last&&last.z===z)last.cards.push(k);else runs.push({z,cards:[k]})}
 return runs.map(({z,cards})=>{if(z==='programs')return top;if(z==='power')return powerCard();
  if(z==='main'){const all=cards.flatMap(k=>{const l=kinds(k);return(l.length?l:[null]).map(d=>[k,d])});let odd=0;
   return `<div class="instrument-grid">${all.map(([k,d],i)=>{if(k==='ram'){odd=0;return memoryInstrument(d)}const next=all[i+1],solo=!odd&&(!next||next[0]==='ram');odd=odd?0:1;return computeCard(d,k,solo)}).join('')}</div>`}
  return cards.map(k=>k==='disk'?storageCard(kinds(k)):k==='net'?networkInstrument(kinds(k)):coolingCard(m)).join('')}).join('')}
function dash(){
 const m=main3(),iss=issues(m),smart=homeAlerts(iss),hot=iss.some(i=>i[0]==='hot'),warm=smart.length>0||iss.some(i=>i[0]==='warn'),busy=iss.some(i=>i[0]==='busy'),available=finite(m.cl)||finite(m.gl)||finite(m.rl);
 const msg=hot?'Needs attention':warm?'Check this':busy?'High utilization':available?'All good':'Waiting for main readings',sc=hot?'hot':warm?'warn':busy?'busy':available?'good':'';
 const issueList=iss.length+smart.length?`<div class="issues">${iss.map(i=>`<button type="button" class="tag ${i[0]}" ${i[3]?`data-act="page" data-p="${esc(i[3])}"`:i[4]?`data-id="${esc(i[4])}"`:'disabled'}><i>${i[0]==='busy'?'i':'!'}</i><span>${esc(i[1])}<small>${esc(i[2])}</small></span>${i[3]||i[4]?CHEV:''}</button>`).join('')}${smart.map(a=>`<button type="button" class="tag warn" data-t="alert:${a.id}"><i>!</i><span>${esc(a.title)}<small>${esc(a.text)}</small></span>${CHEV}</button>`).join('')}</div>`:'';
 const host=procInfo&&procInfo.host?procInfo.host:'Connected PC',g=gaming(),n=gameNow(),view=home.view,cards=home.views[view].order.filter(c=>!home.views[view].hidden.includes(c));
 const title=view!=='gaming'?host:n?n.name:'No game running',sub=view!=='gaming'?(procInfo&&procInfo.os||'Windows PC')+(procInfo&&Number.isFinite(procInfo.uptime)?' · '+ago(procInfo.uptime)+' uptime':''):n?'Playing for '+played(n.secs)+' on '+host:!procInfo?host:!g?'Update the PC helper to notice games.':'Start one and it shows here.';
 const top=()=>procs.length&&cfg[active].key?`<div class="section-label"><h2>Top programs</h2><button type="button" class="plain" data-act="procs" data-s="Memory">Show all</button></div><section class="card group process-list">${groups(true).sort(by.Memory).slice(0,4).map(g=>procRow(g,'Memory')).join('')}</section>`:'';
 const glance=()=>`<div class="instrument-grid glance-grid">${cards.map(k=>{const l=m.d.filter(d=>d.kind===k);return(l.length?l:[null]).map(d=>k==='ram'?memoryInstrument(d,true):computeCard(d,k,false,true)).join('')}).join('')}</div>`;
 const body=!cards.length?'<div class="card nothing">All cards are hidden. <button type="button" class="plain" data-act="edit">Edit</button></div>':view==='gaming'?gamingView(m,cards):view==='glance'?glance():detailCards(m,cards,top());
 return `<div class="dashboard14${view==='gaming'?' game':''}"><section class="system-panel"><div class="system-line"><div class="system-name"><b>${esc(title)}</b><small>${esc(sub)}</small></div><span class="health-state ${sc}"><span class="status-mark"></span>${msg}</span></div>${issueList}${view==='gaming'?'':sinceRow()}</section>${view==='gaming'?'':askCard()+endedCard()+tealCard()}${viewBar()}${view==='gaming'?'':pinTiles()}${body}${view==='glance'?`<div class="glance-actions"><button type="button" class="btn alt" data-act="all-sensors">All ${sensors.length} sensors</button><button type="button" class="btn alt" data-act="procs">Programs</button></div>`:''}</div>`;
}
// --- Edit: works on a copy. Done keeps it, Cancel drops it. A lost connection or new readings do not touch it.
let editing=null;
const ARROW={up:'<svg viewBox="0 0 24 24"><path d="M12 19V5m-6 6 6-6 6 6"/></svg>',down:'<svg viewBox="0 0 24 24"><path d="M12 5v14m-6-6 6 6 6-6"/></svg>',x:'<svg viewBox="0 0 24 24"><path d="m6 6 12 12M18 6 6 18"/></svg>'};
const copy=v=>JSON.parse(JSON.stringify(v));
function edit(){sheetId=procKey=asking=null;editing={kind:'view',view:home.view,v:copy(home.views[home.view]),pins:copy(home.pins),pick:false};paintEdit();$('#sheet').scrollTop=0}
function editGame(exe){const n=exe?(gl&&gl.games.find(g=>g.exe===exe))||[gameNow()].find(x=>x&&x.exe===exe):gameNow();if(!n){pollGames();toast(gl?'This game is no longer in the list':'Reading the list of games. Try again in a moment.');return}sheetId=procKey=asking=null;editing={kind:'game',exe:n.exe};const g=gaming()||{gpuTemp:null,cpuTemp:null},lv=(k,l)=>`<label class="fld">${l}<input id="game_${k}" type="number" inputmode="numeric" min="40" max="110" step="1" value="${n[k]===null?'':n[k]}" placeholder="${g[k]===null?'':g[k]+' (normal)'}"></label>`;
 $('#sheet').innerHTML=editHead('Game settings')+`<label class="fld">Name<input id="game_name" maxlength="60" autocomplete="off" value="${esc(n.name)}"></label><div class="two">${lv('gpuTemp','GPU alert (°C)')}${lv('cpuTemp','CPU alert (°C)')}</div><p class="note" id="game_note" role="status">The PC uses these levels only while this game runs. Leave a box empty to use your normal level.</p><button type="button" class="plain wide" data-act="notgame">This is not a game</button>`;$('#sheet').scrollTop=0;panel(true)}
const editHead=t=>`<div class="eh"><button type="button" data-act="edit-cancel">Cancel</button><b>${esc(t)}</b><button type="button" data-act="edit-done">Done</button></div>`;
function paintEdit(focus){const e=editing,el=$('#sheet'),y=el.scrollTop;panel(true);
 if(e.pick){el.innerHTML=`<div class="eh"><button type="button" data-act="pick-back">Back</button><b>Add a sensor</b><span></span></div><input id="pick" type="search" aria-label="Search sensors" placeholder="Search sensors" autocomplete="off"><div id="picks"></div>`;$('#pick').oninput=paintPicks;paintPicks();return}
 const mv=(list,i,n,name)=>`<button type="button" class="mv" data-act="move" data-l="${list}" data-i="${i}" data-d="-1" aria-label="Move ${esc(name)} up" ${i?'':'disabled'}>${ARROW.up}</button><button type="button" class="mv" data-act="move" data-l="${list}" data-i="${i}" data-d="1" aria-label="Move ${esc(name)} down" ${i<n-1?'':'disabled'}>${ARROW.down}</button>`;
 const name=c=>CARDS[e.view].find(x=>x[0]===c)[1];
 const pinned=e.view==='gaming'?'':`<p class="lab">Pinned</p><div class="eg">${e.pins.map((p,i)=>`<div class="er"><span>${esc(pinName(p))}${p.hw?`<small>${esc(p.hw)}</small>`:''}</span>${mv('pins',i,e.pins.length,pinName(p))}<button type="button" class="mv" data-act="drop" data-i="${i}" aria-label="Remove ${esc(pinName(p))}">${ARROW.x}</button></div>`).join('')}<div class="er">${e.pins.length<MAXPINS?'<button type="button" class="plain" data-act="pick-open">Add a sensor</button>':`<span class="full">Home holds ${MAXPINS} pinned sensors</span>`}</div></div>`;
 el.innerHTML=editHead('Edit '+VIEWS[e.view])+pinned+`<p class="lab">${e.view==='gaming'?'Readings':'Cards'}</p><div class="eg">${e.v.order.map((c,i)=>{const on=!e.v.hidden.includes(c);return `<div class="er${on?'':' off'}"><span>${name(c)}</span>${mv('cards',i,e.v.order.length,name(c))}<input type="checkbox" data-edit="card" data-c="${c}" aria-label="Show ${name(c)}" ${on?'checked':''}></div>`}).join('')}</div><button type="button" class="plain wide" data-act="edit-reset">Reset this view</button>`;
 el.scrollTop=y;if(focus){const f=el.querySelector(focus);if(f){if(f.disabled)(f.dataset.d==='1'?f.previousElementSibling:f.nextElementSibling).focus();else f.focus({preventScroll:true})}}}
function paintPicks(){const q=$('#pick').value.trim().toLowerCase().split(/\s+/).filter(Boolean),have=new Set(editing.pins.map(p=>p.id)),l=sensors.filter(s=>!have.has(s.id)&&q.every(w=>(s.hw+' '+s.type+' '+s.name).toLowerCase().includes(w)));
 $('#picks').innerHTML=l.length?`<div class="eg">${l.slice(0,60).map(s=>`<button type="button" class="er pickrow" data-act="pick-one" data-s="${esc(s.id)}"><span>${esc(s.name)}<small>${esc(s.hw)} · ${esc(s.type)}</small></span><b>${esc(short(s.value))}</b></button>`).join('')}</div>${l.length>60?'<p class="note">Search to see the other '+(l.length-60)+'.</p>':''}`:`<p class="note">${sensors.length?'No sensors match.':'Not connected to the PC.'}</p>`}
function stopEdit(){editing=null;panel(false)}
function endEdit(){const e=editing;if(!e)return;
 if(e.kind==='game'){const val={};for(const k of ['gpuTemp','cpuTemp']){const i=$('#game_'+k);if(i.validity.badInput||(i.value!==''&&(!Number.isInteger(+i.value)||+i.value<40||+i.value>110))){$('#game_note').textContent='Enter whole numbers from 40 to 110, or leave the box empty.';$('#game_note').className='note hot';i.focus();return}val[k]=i.value===''?'':String(+i.value)}
  if(gameChanged({a:'set',exe:e.exe,name:$('#game_name').value.trim(),...val})){e.sent=true;$('#game_note').textContent='Saving…';$('#game_note').className='note'}return}
 home.views[e.view]=e.v;home.pins=e.pins;
 saveHome();stopEdit();render()}
function sendGame(q){if(down||error||keyBad||!cfg[active].key){toast('Connect to your PC first');return false}send('k:game','/games?'+Object.keys(q).map(k=>k+'='+encodeURIComponent(q[k])).join('&'));return true}
function gameReply(code){
 const text=code===200?'Saved on the PC':code===409?'This program cannot be used as a game':code===403?'Turned off on the PC page':code===404||code===405?'Update the helper on the PC':code===0?'No reply from the PC':why(code);
 // The sheet stays open with what was typed until the PC has it.
 if(editing&&editing.kind==='game'&&editing.sent){editing.sent=false;if(code===200)stopEdit();else{$('#game_note').textContent=text+'. Nothing was saved.';$('#game_note').className='note hot'}toast(text)}
 else if(code!==200)toast(text);
 // What the PC has now, also when it refused: a switch that was moved goes back.
 if(code!==200)gl=null;pBusy=glBusy=0;pollProc();pollGames();if(tab==='set'&&code!==200){const g=gaming();if(g&&!g.locked&&code!==0)g.on=!g.on;const c=$('#games');if(c)c.innerHTML=gamesCard()}else if(code!==200)render()}
const types=['All','Temperature','Load','Clock','Power','Fan','Voltage','Data','Throughput'];
function all(){const q=$('#search').value.trim().toLowerCase().split(/\s+/).filter(Boolean);
 const l=sensors.filter(s=>(filter==='All'||(filter==='Data'?/data/i.test(s.type):s.type.toLowerCase()===filter.toLowerCase()))&&q.every(w=>(s.hw+' '+s.type+' '+s.name).toLowerCase().includes(w)));
 if(!l.length)return'<div class="empty">No sensors match.</div>';
 const m=new Map();l.forEach(s=>{(m.get(s.dev)||m.set(s.dev,[]).get(s.dev)).push(s)});
 return `<p style="color:var(--dim);font-size:12px;margin:2px 4px 8px">${l.length} of ${sensors.length} sensors</p><div class="grid">`+[...m].map(([dev,g])=>{const c=collapsed.has(dev);let t;
  return `<section class="card group"><div class="gh" role="button" tabindex="0" aria-expanded="${!c}" data-dev="${esc(dev)}">${esc(g[0].hw)}<span>${g.length} ${c?'▸':'▾'}</span></div>${c?'':g.sort((a,b)=>a.type.localeCompare(b.type)).map(s=>(s.type!==t?`<div style="color:var(--dim);font-size:12px;font-weight:700;padding-top:10px">${esc((t=s.type))}</div>`:'')+row(s)).join('')}</section>`}).join('')+'</div>'}
const paired=()=>!!(cfg.lan.key||cfg.ts.key);
// What Android says about the connection: encrypted, not yet, or why not.
let secure={},linkBad='';
function readSecure(){try{secure=JSON.parse(Native.secure())||{}}catch(e){secure={}}}
function secureText(){if(!paired()||!secure.state||secure.state==='none')return'Pairing makes an encrypted connection with a key only this '+DEV+' has.';
 if(secure.state==='on')return'Encrypted. This '+DEV+' has its own key'+(secure.key==='app'?', kept in the app’s private storage because Android’s key storage did not work ('+secure.why+').':', kept by Android.');
 if(secure.move==='oldhelper')return'Not encrypted yet. Run Install.bat from version 16.5 on the PC.';
 if(secure.move==='full')return'Not encrypted yet. The PC already has 10 phones. Remove one on the PC page.';
 if(secure.move==='failed')return'Not encrypted yet. '+secure.why;
 return'Not encrypted yet. This '+DEV+' switches by itself when it reaches the updated PC helper.'}
const secureCard=()=>paired()&&secure.state==='old'&&['oldhelper','full','failed'].includes(secure.move)?`<section class="card wide" id="notsecure" style="margin-bottom:12px"><b>Not encrypted yet</b><p class="form-note">${esc(secureText().replace('Not encrypted yet. ',''))}</p></section>`:'';
function onSecure(){const was=secure.state;readSecure();const e=$('#secure');if(e)e.textContent=secureText();if(was==='old'&&secure.state==='on')toast('Connection is now encrypted');if(tab!=='set')render()}
const btn=(act,label,alt)=>`<div style="margin-top:12px"><button class="btn${alt?' alt':''}" data-act="${act}">${label}</button></div>`;
const card=(title,help,actions,busy)=>`<div class="empty"><b>${title}</b>${help}${busy?'<div class="wait"><i></i></div>':''}${actions||''}</div>`;
const FIND=btn('find','Find my PC'),MANUAL=btn('settings','Enter address',1);
const RESULT={none:['No PC found','Check that the PC is awake and on the same Wi-Fi as this '+DEV+', and that Install.bat has been run on it.'],
 nonet:['Join your home Wi-Fi','Use the same Wi-Fi as your PC, or switch Tailscale on.'],
 denied:['Your PC said no','Nothing was connected. You can try again in a minute.'],
 timeout:['No answer on your PC','Unlock the PC, then try again and click Yes within 60 seconds.'],
 noprompt:['Your PC could not ask you','Unlock the PC and sign in to Windows, then try again.'],
 busy:['Your PC is still busy','Click No on any box on your PC and try again in a minute. If it repeats, wait 10 minutes or press Start pairing on the PC page.'],
 different:['Click No on your PC','Nothing was connected. Different codes can mean that another device is in between. Check that you are on your own Wi-Fi, then try again in a minute.'],
 full:['Your PC has 10 phones','Remove one on the PC page under Phones, then try again.'],
 wrong:['The PC changed while pairing','Nothing was connected. Another device may be answering in its place. Check that you are on your own Wi-Fi, then try again.'],
 insecure:['The encrypted connection failed','Nothing was connected. Run Install.bat again on the PC, then try again.'],
 old:['Update your PC','Run Install.bat from this version on the PC, then try again.'],
 clock:['Check the time','The phone and PC clocks differ. Turn on automatic time on both.'],
 fail:['Could not connect','Keep the PC awake and try again.']};
const detail=t=>t?`<div class="seen">Details: ${esc(String(t).slice(0,300))}</div>`:'';
// The one card shown on every screen while there is nothing to show from the PC.
function flowCard(){const f=flow;
 if(f.s==='search')return card('Looking for your PC','Keep the PC on. This takes a few seconds.',btn('cancel','Cancel',1),true);
 if(f.s==='contact')return card('Connecting to your PC','This takes a few seconds.',btn('cancel','Cancel',1),true);
 if(f.s==='code'){const digits=`<div style="font-size:34px;font-weight:700;letter-spacing:4px;margin:14px 0;color:var(--pri)">${esc(f.code.slice(0,3)+' '+f.code.slice(3))}</div>`;
  if(f.ok)return card('Now click Yes on your PC',digits+'Click No if the PC shows a different code.',btn('cancel','Cancel',1),true);
  return card('Does your PC show this code?',digits+'Tap only if all 6 digits are the same.',btn('match','Codes match')+btn('different','They are different',1))}
 if(f.s==='choose')return card('Which PC is yours?',paired()?'Your saved connection could not be verified. Choose a PC only if you want to pair again.':'Pick only a PC you know.',f.list.map((p,i)=>`<div style="margin-top:12px"><button class="btn" data-act="pick" data-i="${i}">${esc(p.name||'PC')} · ${esc(p.host)}</button></div>`).join('')+btn('find','Search again',1));
 const r=RESULT[f.r]||RESULT.fail;return card(r[0],r[1]+detail(f.why),FIND+MANUAL+btn('cancel','Close',1))}
function stateCard(){const off=cfg.ts.host&&window.Native&&Native.tailscaleOn&&!Native.tailscaleOn()?btn('tailscale','Open Tailscale',1):'';
 if(!paired())return card('Connect your PC','Run Install.bat on your PC, then tap below. Nothing to type.',FIND+MANUAL);
 if(keyBad==='clock')return card(RESULT.clock[0],RESULT.clock[1],FIND);
 if(keyBad==='keylost')return card('Pair this '+DEV+' again','Android no longer has this '+DEV+'’s key. Pair again to make a new one.',FIND+MANUAL);
 if(keyBad)return card('Connect again',keyBad==='unknown-phone'?'This '+DEV+' was removed on the PC. Pair again to reconnect.':'Your PC no longer accepts this '+DEV+'.',FIND+MANUAL);
 if(!cfg[active].host||!cfg[active].key)return card('PC not found on this route','Tap below to find it again.',FIND+off+MANUAL);
 if(linkBad==='wrong')return card('This is not the PC you paired with','Nothing was sent to it. If you reinstalled the helper, pair again.',FIND+off+MANUAL);
 if(linkBad)return card('The encrypted connection failed','Run Install.bat again on the PC. This screen updates when it works.'+detail(linkBad),FIND+off+MANUAL,true);
 if(down||error)return card(down?'Can’t reach your PC':esc(error),down?'It may be asleep or off. This screen updates when it wakes.'+(secure.state==='old'?'<br>If the PC is on, tap Find my PC to pair again.':'')+(off?'<br>Away from home? Turn Tailscale on.':'')+(lastSeen?'<div class="seen">Last seen '+esc(new Date(lastSeen.t).toLocaleString())+'<br>'+esc(lastSeen.v)+'</div>':''):'Still trying.',FIND+off+MANUAL,down);
 if(warming)return card('Loading readings…','Using '+via()+'.','',true);
 return card('Connecting to your PC','Using '+via()+'.',btn('find','Find my PC',1),true)}
// Host input accepts an IPv4 address or DNS/Windows machine name, with optional scheme and helper port.
function cleanHost(input){const raw=String(input||'').trim();if(!raw)return '';const m=raw.match(/^(?:https?:\/\/)?([^\s/:?#]+)(?::(?:8086|8088|8098|8108))?\/?$/i);if(!m)return null;const h=m[1];if(/^\d+(\.\d+){3}$/.test(h)){return h.split('.').every(v=>+v>=0&&+v<=255)?h:null}return /^(?=.{1,253}$)[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)*$/i.test(h)?h:null}
const setFieldError=(el,msg)=>{el.setCustomValidity(msg||'');const box=el.closest('.f');if(box){const x=box.querySelector('.field-error');if(x)x.textContent=msg||''}};
function settings(){const f=(k,l,t,v,p='',hint='',attrs='')=>`<label class="f"><span>${l}</span><input name="${k}" type="${t}" value="${esc(v===undefined?'':v)}" placeholder="${esc(p)}" ${attrs} autocapitalize="off" autocomplete="off" spellcheck="false">${hint?'<span class="field-caption">'+hint+'</span>':''}<span class="field-error" role="alert"></span></label>`;
 const sel=(k,l,o,caption='')=>`<label class="f"><span>${l}</span><select name="${k}">${o.map(x=>`<option value="${x[0]}" ${String(cfg[k])===x[0]?'selected':''}>${x[1]}</option>`).join('')}</select>${caption?'<span class="field-caption">'+caption+'</span>':''}</label>`;
 const sw=(k,l)=>`<label class="sw"><span>${l}</span><input type="checkbox" name="${k}" ${cfg[k]?'checked':''}></label>`;
 const prof=(id,sub)=>{const p=cfg[id],on=active===id&&$('#status').className.includes('ok'),connected=!!(p.key&&p.host);return `<section class="connection-profile"><div class="profile-heading"><div><b>${id==='ts'?'Tailscale':'Local network'}</b><small>${sub}</small></div><div class="connection-state ${on?'good':''}"><span class="status-mark"></span>${on?'Live':connected?'Paired':'Not paired'}</div></div><div class="profile-input">${f(id+'.host','PC address','text',p.host,id==='ts'?'100.64.x.x':'192.168.x.x or PC name','','inputmode="url"')}<button type="button" class="btn alt" data-act="pair" data-i="${id}">${connected?'Reconnect':'Pair'}</button></div></section>`};
 main.innerHTML=`<form id="form" class="grid" novalidate><div class="setcol"><section class="card connection-card wide"><div class="connection-title">${head('Connection','')}<button type="button" class="btn${$('#status').className.includes('ok')?' alt':''}" data-act="find">Find my PC</button></div>${prof('lan','At home · Wi-Fi')}${prof('ts','Away from home · optional')}<p class="field-help">IPv4 address or hostname.</p><p class="form-note" id="secure" role="status">${esc(secureText())}</p>${paired()?'<button type="button" class="link" data-act="forget">Forget this PC</button>':''}</section><section class="card" id="pcset"></section>
 <section class="card" id="smart-link">${head('Smart alerts','When something is not normal for your PC')}<button type="button" class="btn alt" data-t="settings:" ${paired()?'':'disabled'}>Alert settings</button>${paired()?'':'<p class="field-help">Connect to your PC to change this.</p>'}</section>
 <section class="card" id="games">${gamesCard()}</section></div><div class="setcol">
 <section class="card">${head('Appearance','Personalize the monitoring interface')}${sel('accent','Accent colour',[['teal','Teal (default)'],['steel','Midnight blue'],['violet','Violet'],['blue','Light blue'],['amber','Amber']])}${sw('black','Pure black background')}${sw('awake','Keep screen on')}</section>
 <section class="card">${head('Live data and local alerts','These settings apply to this '+DEV+'.')}${sel('every','Reading interval',[['1000','1 second'],['2000','2 seconds'],['5000','5 seconds']],'Shorter intervals update the dashboard more frequently.')}${sel('win','Live graph window',[['120','2 minutes'],['300','5 minutes'],['900','15 minutes']])}<div class="field-row">${f('warn','Warm at (°C)','number',cfg.warn,'75','','min="1" max="120" step="1" inputmode="numeric" required')}${f('hot','Critical at (°C)','number',cfg.hot,'88','','min="1" max="120" step="1" inputmode="numeric" required')}</div><p class="field-help">Critical must be greater than warm. GPU hot spot thresholds add 10°C to each.</p>${sw('vibrate','Vibrate for critical temperatures')}${sw('notify','Notify me about alerts')}<p class="form-note">Background alerts are checked about every 15 minutes. Add the home screen widget by choosing PC Monitor under Widgets.</p><button type="button" class="btn alt" data-act="reset">Clear live graph history</button></section></div>
 </form>`;
 $('#form-errors').textContent='';const form=$('#form');form.addEventListener('input',e=>{if(e.target.matches('input[name],select[name]')){setFieldError(e.target,'');$('#form-errors').textContent=''}});
 form.onsubmit=e=>{e.preventDefault();let first=null;const bad=(el,msg)=>{setFieldError(el,msg);if(!first)first=el};const warn=form.elements.warn,hot=form.elements.hot;
  for(const el of [warn,hot]){setFieldError(el,'');if(!el.value||!Number.isInteger(+el.value)||+el.value<1||+el.value>120)bad(el,'Enter a whole number from 1 to 120.');}
  if(!first&&+warn.value>=+hot.value)bad(hot,'Critical must be greater than warm.');
  for(const id of ['lan','ts']){const el=form.elements[id+'.host'];setFieldError(el,'');if(cleanHost(el.value)===null)bad(el,'Enter an IPv4 address or hostname.')}
  if(pcDirty||pcSaving){$('#form-errors').textContent=pcSaving?'Wait for the PC settings save to finish.':'Save or discard your PC alert edits before saving '+DEV+' settings.';return}
  if(first){$('#form-errors').textContent='Please correct the highlighted field before saving.';first.focus();return}
  const d=new FormData(e.target);for(const[k,v]of d){if(['black','awake','vibrate','notify'].includes(k))continue;const[a,b]=k.split('.');if(b)cfg[a][b]=cleanHost(v);else cfg[a]=v}
  ['black','awake','vibrate','notify'].forEach(k=>cfg[k]=d.has(k));save('cfg3',cfg);look();setup();document.activeElement.blur();connect();timers();settings();toast(DEV[0].toUpperCase()+DEV.slice(1)+' settings saved')};pcCard();askPc()}
let pc=null,pcNote='',pcSaving=false,pcDirty=false;
const PC=[['gpuTemp','GPU temperature (°C)',40,110],['cpuTemp','CPU temperature (°C)',40,110],['ramPercent','Memory usage (%)',50,100],['diskPercent','Drive usage (%)',50,100]];
function pcCard(){const el=$('#pcset');if(!el)return;let body;
 if(!pc)body=`<p class="form-note" role="status">${esc(pcNote||'Reading from your PC…')}</p>`;
 else body=`<label class="sw"><span>Show notice on the PC when this ${DEV} connects</span><input type="checkbox" id="pc_notify" ${pc.notify?'checked':''}></label><div class="field-row">${PC.map(([k,l,min,max])=>`<label class="f"><span>${l}</span><input id="pc_${k}" type="number" min="${min}" max="${max}" step="1" inputmode="numeric" required value="${pc[k]!==null&&pc[k]!==undefined&&Number.isFinite(+pc[k])?+pc[k]:''}"><span class="field-caption">${min}–${max}</span><span class="field-error" role="alert"></span></label>`).join('')}</div><p class="form-note">Remote process actions: ${pc.allowEnd?'Allowed':'Disabled'}<br>Power actions: ${pc.allowPower?'Allowed':'Disabled'}<br>Change permissions on the Windows dashboard.</p><button type="button" class="btn alt" data-act="pcsave" ${pcSaving?'disabled':''}>${pcSaving?'Saving…':'Save PC alert settings'}</button><button type="button" class="link" data-act="pcdiscard" ${pcSaving?'disabled':''}>Discard PC alert edits</button>`;
 el.innerHTML=head('PC alert settings','Stored on your PC · separate from local alerts')+body;
 el.oninput=e=>{if(e.target.matches('input')){pcDirty=true;setFieldError(e.target,'')}}}
function askPc(){pc=null;pcNote='';pcSaving=false;pcDirty=false;const p=cfg[active];if(!p.host||!p.key){pcNote='Pair with your PC to change these.';pcCard();return}const[u,a]=url('/settings');Native.fetch('c:'+gen,u,a)}
function savePc(){if(!pc||pcSaving)return;if(down||error||keyBad||!cfg[active].key){toast('Connect to your PC before saving');return;}let first=null;for(const[k,l,min,max] of PC){const el=$('#pc_'+k);setFieldError(el,'');const v=+el.value;if(!el.value||!Number.isInteger(v)||v<min||v>max){setFieldError(el,'Enter a whole number from '+min+' to '+max+'.');if(!first)first=el}}if(first){first.focus();return}const q=['notify='+($('#pc_notify').checked?1:0)].concat(PC.map(([k])=>k+'='+Math.round(+$('#pc_'+k).value)));pcSaving=true;document.querySelectorAll('#pcset input').forEach(e=>e.disabled=true);const btn=$('#pcset [data-act=pcsave]');btn.disabled=true;btn.textContent='Saving…';send('c:'+gen,'/settings?'+q.join('&'))}
function look(){document.body.className=cfg.accent+(cfg.black?' black':'');if(window.Native&&Native.keepAwake)Native.keepAwake(cfg.awake)}

// Real timestamp-based phone buffer, separate from the helper's persisted history.
// A missing sensor sample or a pause disconnects the path; no interpolation across gaps.
function localPoints(st){
 if(!st||!st.h.length)return[];const h=st.h.slice(-cap()),ts=(st.t||[]).slice(-h.length);
 if(ts.length!==h.length)return h.map((v,i)=>({v,t:null,i})); // preview/legacy buffer lacks real wall-clock timestamps
 return h.map((v,i)=>({v,t:ts[i],i})).filter(p=>Number.isFinite(p.t));
}
function chartContext(cv){
 if(!cv.clientWidth||!cv.clientHeight)return null;
 const r=Math.min(3,devicePixelRatio||1),w=cv.clientWidth,h=cv.clientHeight,x=cv.getContext('2d'),css=getComputedStyle(document.body);
 cv.width=Math.round(w*r);cv.height=Math.round(h*r);x.setTransform(r,0,0,r,0,0);
 return {w,h,x,css};
}
const chartColor=(css,kind)=>css.getPropertyValue(({cpu:'--cpu',gpu:'--gpu',ram:'--ram'}[kind]||'--pri')).trim();
const chartFont=(css,size=11)=>(big()?Math.max(12,size):size)+'px '+css.fontFamily;
function blankChart(c,text){const {w,h,x,css}=c;x.fillStyle=css.getPropertyValue('--dim').trim();x.font=chartFont(css);x.textAlign='center';x.textBaseline='middle';x.fillText(text,w/2,h/2);}
function draw(cv){
 if(cv.dataset.s&&drawSaved(cv,cv.dataset.s,Date.now()/1000-3600,Date.now()/1000))return;
 const c=chartContext(cv),st=stats[cv.dataset.g],s=byId[cv.dataset.g];if(!c)return;
 const {w,h,x,css}=c,detail=cv.dataset.detail==='1',color=chartColor(css,cv.dataset.color),points=localPoints(st),valid=points.filter(p=>Number.isFinite(p.v));
 if(!s||!valid.length){blankChart(c,'No readings');return}
 if(valid.length<2){blankChart(c,'Collecting…');return}
 const timed=points.every(p=>Number.isFinite(p.t)),interval=Math.max(.25,Number(cfg.every)/1000),window=Math.max(interval,(cap()-1)*interval),end=timed?points[points.length-1].t:points.length-1,start=end-(timed?window:Math.max(1,cap()-1));
 const values=valid.map(p=>p.v),percent=/load/i.test(s.type)&&Math.min(...values)>=0&&Math.max(...values)<=100;
 let lo=percent?0:Math.min(...values),hi=percent?100:Math.max(...values);
 if(!percent){const pad=(hi-lo)*.12||Math.max(1,Math.abs(hi)*.05);lo-=pad;hi+=pad;if(Math.min(...values)>=0)lo=Math.max(0,lo)}
 const left=detail?44:2,right=w-3,top=detail?9:3,bottom=Math.max(top+1,h-(detail?23:3));
 const X=p=>left+((timed?p.t:p.i)-start)/(end-start)*(right-left),Y=v=>bottom-(v-lo)/(hi-lo)*(bottom-top);
 x.strokeStyle=css.getPropertyValue('--line').trim();x.fillStyle=css.getPropertyValue('--dim').trim();x.lineWidth=1;x.font=chartFont(css,10);x.textAlign='right';x.textBaseline='middle';
 const label=v=>/throughput/i.test(s.type)?Number((v/1048576).toFixed(1)).toString():Math.abs(v)>=10000?Math.round(v/1000)+'k':Math.abs(v)>=100?v.toFixed(0):Number(v.toFixed(1)).toString();
 [0,.5,1].forEach(f=>{const y=bottom-(bottom-top)*f;x.beginPath();x.moveTo(left,y);x.lineTo(right,y);x.stroke();if(detail)x.fillText(label(lo+(hi-lo)*f),left-5,y)});
 x.save();x.beginPath();x.rect(left,top,right-left,bottom-top);x.clip();let part=[],segments=[];
 const finish=()=>{if(part.length)segments.push(part);part=[]};
 for(const p of points){if(!Number.isFinite(p.v)){finish();continue}if((timed?p.t:p.i)<start)continue;if(part.length&&timed&&p.t-part[part.length-1].t>interval*2.5)finish();part.push(p)}finish();
 for(const seg of segments){
  if(seg.length>1){if(percent&&!detail){x.beginPath();seg.forEach((p,i)=>i?x.lineTo(X(p),Y(p.v)):x.moveTo(X(p),Y(p.v)));x.lineTo(X(seg[seg.length-1]),bottom);x.lineTo(X(seg[0]),bottom);x.closePath();x.fillStyle=color+'14';x.fill()}
   x.beginPath();seg.forEach((p,i)=>i?x.lineTo(X(p),Y(p.v)):x.moveTo(X(p),Y(p.v)));x.strokeStyle=color;x.lineWidth=1.7;x.lineCap='round';x.lineJoin='round';x.stroke();
  }else{x.fillStyle=color;x.beginPath();x.arc(X(seg[0]),Y(seg[0].v),1.7,0,Math.PI*2);x.fill()}
 }
 const latest=valid[valid.length-1];if((timed?latest.t:latest.i)>=start){x.fillStyle=color;x.beginPath();x.arc(X(latest),Y(latest.v),2,0,Math.PI*2);x.fill()}x.restore();
 if(detail){x.fillStyle=css.getPropertyValue('--dim').trim();x.font=chartFont(css,10);x.textBaseline='alphabetic';x.textAlign='left';x.fillText(timed?Trend.clock(start):'Window start',left,h-5);x.textAlign='right';x.fillText(timed?Trend.clock(end):'Latest sample',right,h-5)}
}
function panel(on){$('#sheet').classList.toggle('in',on);$('#scrim').classList.toggle('in',on)}
const RISKY=/^(system|registry|secure system|memory compression|smss|csrss|wininit|winlogon|services|lsass|lsaiso|svchost|dwm|fontdrvhost|sihost|msmpeng)$/i,LINK=/^(tailscaled?|tailscale-ipn|librehardwaremonitor)$/i;
// One button per setting: it turns it off if any process in the group has it, otherwise on.
function opt(g,flag,on,onText,off,offText){const has=g.list.some(p=>p[flag]);return `<button class="btn ${has?'':'alt'}" data-act="opt" data-verb="${has?off:on}">${has?offText:onText}</button>`}
// Processes started by the chosen ones. A child is never older than its parent, which rules out a reused parent PID.
function children(list){const all=new Map();let next=list;while(next.length){next=procs.filter(c=>!c.self&&!all.has(c.pid)&&!list.some(p=>p.pid===c.pid)&&next.some(p=>p.pid===c.ppid&&c.up<=p.up));next.forEach(c=>all.set(c.pid,c))}return[...all.values()]}
/** One program: in the sheet, or beside the list when there is room. */
function programDetail(g){const cell=(l,v)=>`<div class="stat"><small>${l}</small><b>${v}</b></div>`,l=can(g),n=l.length,one=g.list[0],has=f=>l.some(p=>p[f]),up=Math.max(...g.list.map(p=>p.up));if(mayBeGame(g)&&!gl)pollGames();
  const sw=(act,label,sub,on,more)=>`<label class="er tall"><span>${label}<small>${sub}</small></span><input type="checkbox" data-act="${act}" ${more} ${on?'checked':''}></label>`;
  return `<div class="sheet-title">${avatar(g.name)}<div><b>${esc(nice(g.name))}</b><small>${g.count>1?g.count+' processes · ':''}running for ${ago(up)}${g.count===1&&one.file?' · '+esc(one.file):''}${g.count===1&&one.parent?' · started by '+esc(one.parent):''}</small></div><button type="button" class="x" data-act="close" aria-label="Close">${ARROW.x}</button></div><div class="stats">${cell('CPU',valueOf(g,'CPU'))}${cell('GPU',valueOf(g,'GPU'))}${cell('RAM',GB(g.mem))}${cell('VRAM',GB(g.vram))}${cell('Disk and I/O',rate(g.io))}${cell('Connections',g.conn===null?'—':Number(g.conn))}</div>${n?`<div class="eg switches">${mayBeGame(g)?sw('gsw','Game','Shows in Gaming with its own alerts',isGame(g.name),`data-exe="${esc(g.name)}"`):''}${sw('opt','Low priority','Lets other programs go first',has('low'),`data-verb="${has('low')?'normal':'low'}"`)}${sw('opt','Tell me when done','A notice when it closes',has('watched'),`data-verb="${has('watched')?'unwatch':'watch'}"`)}</div>`:'<p class="note">This is the monitor helper, so it cannot be ended from here.</p>'}${g.count>1?`<button type="button" class="detail-toggle" data-act="show-procs" aria-expanded="${showProcs}"><span>${showProcs?'Hide the processes':'Show the processes'}</span><span>${g.count} <span class="chevron">${showProcs?'−':'+'}</span></span></button>${showProcs?`<div>${g.list.slice().sort(by.Memory).map(p=>`<div class="row${pending.has(tid(p))?' pending':''}" data-pid="${tid(p)}"><div class="n">${p.file?esc(p.file):'PID '+Number(p.pid)}<small>${p.file?'PID '+Number(p.pid)+' · ':''}running ${ago(p.up)}${p.parent?' · started by '+esc(p.parent):''}</small></div><div class="v">${GB(p.mem)}<small>CPU ${p.cpu.toFixed(1)}%</small></div>${p.self?'':`<button class="end" data-act="endone" data-id-t="${tid(p)}">End</button>`}</div>`).join('')}</div>`:''}`:''}${n?`<div class="pair">${opt(g,'paused','suspend','Pause','resume','Resume')}<button class="btn quiet-danger" data-act="endgroup">${n>1?'End all '+n:'End program'}</button></div>`:''}`}
function sheet(){if(editing)return;const el=$('#sheet');if(asking){confirmSheet();if(inSide())paintSide();return}const side=inSide(),s=byId[sheetId],g=!side&&procKey&&groupFor(procKey);if(!side&&procKey&&!g&&(procInfo||!two()))procKey=null;panel(!!(s||g));if(side)paintSide();
 if(g){const keep=el.scrollTop;el.innerHTML=programDetail(g);el.scrollTop=keep;return}
 if(!s)return;const st=stats[s.id],unit=s.value.replace(/^[-\d.,\s]+/,''),avg=st&&st.count>0&&!/throughput/i.test(s.type)?(st.sum/st.count).toFixed(1)+' '+unit:null;
 el.innerHTML=`${head(esc(s.name),s.hw+' · '+s.type)}<div style="font-size:36px;font-weight:700" class="${level(s)}">${esc(s.value)}</div><div class="sensor-chart-context"><span>${DEV[0].toUpperCase()+DEV.slice(1)} samples · ${phoneWindow()} window</span><span>${esc(/throughput/i.test(s.type)?'MB/s':unit||s.type)}</span></div><canvas data-g="${esc(s.id)}" data-detail="1" style="height:172px" role="img" aria-label="${esc(s.name)} ${DEV} samples over local window"></canvas><div class="stats"><div class="stat"><small>Lowest (PC)</small><b>${esc(s.min)}</b></div><div class="stat"><small>Highest (PC)</small><b>${esc(s.max)}</b></div>${avg?`<div class="stat"><small>Average (app)</small><b>${esc(avg)}</b></div>`:''}</div><div style="display:flex;gap:8px;margin-top:16px"><button class="btn" data-act="pin">${pinOf(s.id)?'Unpin':'Pin to Home'}</button><button class="btn alt" data-act="close">Close</button></div>`;el.querySelectorAll('canvas').forEach(draw)}
// Beside the list, Cancel on a question keeps the chosen program.
const close=()=>{if(!(asking&&inSide()))procKey=null;sheetId=asking=null;sheet()};
// The list is frozen when the question opens, so live updates cannot change what gets ended or paused.
function ask(list,verb){list=list.filter(p=>!p.self&&!(verb==='suspend'&&p.paused));if(!list.length)return;const slim=p=>({t:tid(p),name:p.name,pid:Number(p.pid),mem:p.mem,file:p.file});asking={verb:verb||'end',list:list.map(slim),kids:verb&&verb!=='end'?[]:children(list).map(slim),withKids:false};sheet()}
function askPower(a){asking={verb:'power',a};sheet()}
function confirmSheet(){panel(true);const el=$('#sheet');
 if(asking.forget){el.innerHTML=`${head('Forget this PC?','This '+DEV+'’s key is erased here and on the PC')}<p style="color:var(--dim);font-size:13px">To connect again you need to pair again.</p><div class="pair"><button class="btn alt" data-act="close">Cancel</button><button class="btn danger" data-act="doforget">Forget</button></div>`;return}
 if(asking.verb==='power'){const a=asking.a;el.innerHTML=`${head(PW[a]+' the PC?',a==='sleep'?'Starts in 30 seconds':'Starts in 30 seconds · programs close without saving')}<p style="color:var(--dim);font-size:13px">The ${DEV} loses the connection until the PC is ${a==='restart'?'back':'on'} again.</p><div class="pair"><button class="btn alt" data-act="close">Cancel</button><button class="btn danger" data-act="dopower">${PW[a]}</button></div>`;return}
 const l=asking.withKids?asking.list.concat(asking.kids):asking.list,n=l.length,end=asking.verb==='end',word=end?'End':'Pause',link=l.some(p=>LINK.test(p.name)),risky=[...new Set(l.filter(p=>RISKY.test(p.name)).map(p=>p.name))];
 el.innerHTML=`${head(n===1?word+' '+esc(l[0].name)+'?':word+' '+n+' processes?',(end?'Unsaved work in them is lost':'They freeze until you resume them')+' · using '+GB(l.reduce((a,p)=>a+p.mem,0))+' of memory')}${risky.length?`<p class="hot" style="margin:0 0 10px;font-weight:600">${esc(risky.join(', '))}: part of Windows. ${end?'Ending it can blue-screen or sign out the PC, and unsaved work is lost.':'Pausing it can freeze the whole PC, so you may have to hold the power button.'}</p>`:''}${link?`<p class="warn" style="margin:0 0 10px">This stops Tailscale or the sensor app, so the ${DEV} can lose its connection or readings.</p>`:''}${asking.kids.length?`<label class="sw">Also end ${asking.kids.length} child process${asking.kids.length>1?'es':''}<input type="checkbox" id="kids" ${asking.withKids?'checked':''}></label>`:''}<div style="max-height:40vh;overflow:auto">${l.map(p=>`<div class="row"><div class="n">${esc(p.name)}<small>PID ${Number(p.pid)}${p.file?' · '+esc(p.file):''}</small></div><div class="v">${GB(p.mem)}</div></div>`).join('')}</div><div class="pair"><button class="btn alt" data-act="close">Cancel</button><button class="btn danger" data-act="doend">${word} ${n>1?n+' processes':'process'}</button></div>`;const k=$('#kids');if(k)k.onchange=()=>{asking.withKids=k.checked;confirmSheet()}}
// The profiles are handed to Android for the widget and the background check.
let misses=0,noNet=false,code='',found=[],finding=false,findingAt=0,flow=null,keyBad='',down=false,healAt=0,scanFor='',pairing=null,pairBusy=false,cancelled=false;
const unb=b=>JSON.parse(decode(b));
function show(f){flow=f;if(tab!=='dash')go('dash');else render()}
function cancel(){if(pairBusy&&Native.pairCancel)Native.pairCancel();cancelled=true;flow=null;render()}
function scan(who){scanFor=who;if(finding&&Date.now()-findingAt<30000)return;finding=true;findingAt=Date.now();if(who==='heal'&&Native.seek)Native.seek();else Native.scan()}
function findPc(){show({s:'search'});scan('user')}
// Looks for a PC whose address has changed. Only a PC that proves it holds our key is used.
function heal(){if(flow||finding||!paired()||!window.Native||!Native.identify||Date.now()-healAt<30000)return;healAt=Date.now();scan('heal')}
function onScan(b){finding=false;const who=scanFor,r=unb(b);noNet=r===null;found=r||[];if(who==='user'&&!(flow&&flow.s==='search'))return;
 // The saved addresses are asked all the time while the PC is lost, so only what was found has to be checked.
 const hosts=[...new Set(found.map(p=>p.host).concat(who==='heal'&&!keyBad?[]:[cfg.lan.host,cfg.ts.host]).filter(Boolean))];
 if(paired()&&window.Native.identify&&hosts.length){Native.identify(hosts.join(','),who);return}
 if(who==='user')proceed()}
function proceed(){const home=found.filter(p=>p.via!=='ts');
 if(!found.length)return show({s:'result',r:noNet?'nonet':'none'});
 if(!paired()&&(home.length===1||found.length===1)){startPair((home[0]||found[0]).host);return}
 show({s:'choose',list:found})}
const routeOf=h=>h.startsWith('100.')?'ts':'lan';
function useHosts(hosts){hosts.forEach(h=>{cfg[routeOf(h)]={...cfg[routeOf(h)],host:h,key:KEPT}});save('cfg3',cfg);setup()}
function connected(msg){flow=null;keyBad='';down=false;if(msg)toast(msg);go('dash');connect();timers()}
function onIdentify(b){const r=unb(b),ok=r.list.filter(x=>x.state==='ok').map(x=>x.host),clock=r.list.some(x=>x.state==='clock');
 if(r.who==='why'){if(clock)keyBad='clock';else if(ok.length){keyBad='';connect()}render();return}
 if(r.who==='user'&&!(flow&&flow.s==='search'))return;
 if(r.who==='heal'&&(flow||pairBusy))return;
 if(ok.length){const best=['lan','ts'].map(i=>{const l=ok.filter(h=>routeOf(h)===i);return l.includes(cfg[i].host)?cfg[i].host:l[0]}).filter(Boolean),moved=best.some(h=>cfg[routeOf(h)].host!==h);if(r.who==='user'||keyBad){useHosts(best);connected(r.who==='user'?'Connected':'')}else{if(moved)useHosts(best);if(moved||lostAt){tries=0;askNow(true)}}return}
 if(r.who!=='user')return;
 if(clock)return show({s:'result',r:'clock'});
 if(r.list.some(x=>x.state==='down')&&!r.list.some(x=>x.state==='no')&&!found.length)return show({s:'result',r:'none'});
 // A helper from an older version cannot answer: use the saved key and let it accept or refuse.
 const old=r.list.filter(x=>x.state==='old'&&cfg[routeOf(x.host)].host===x.host).map(x=>x.host);if(old.length&&!keyBad){useHosts(old);connected('');return}
 proceed()}
function startPair(host,id){host=cleanHost(host);if(!host){toast('Enter a valid PC IPv4 address or hostname');return}
 if(pairBusy){return show({s:'result',r:'busy'})}code='';pairing={host,id:id||routeOf(host)};cancelled=false;pairBusy=true;show({s:'contact'});Native.pair(host)}
function onPair(b){const r=unb(b);if(r.state!=='code')pairBusy=false;else code=r.code;
 if((cancelled||!flow||r.state==='cancelled')&&r.state!=='ok')return;
 if(r.state==='code')return show({s:'code',code:r.code});
 if(r.state!=='ok')return show({s:'result',r:r.state,why:r.why});
 lastSeen=null;save('lastSeen',null);cfg[pairing.id].host=pairing.host;cfg.lan.key=cfg.ts.key=KEPT;readSecure();if(r.ts)cfg.ts.host=r.ts;if(r.lan&&pairing.id==='ts')cfg.lan.host=r.lan;save('cfg3',cfg);setup();connected('Connected')}
function forgetPc(){asking={forget:true};sheetId=procKey=null;sheet()}
function onForget(b){const r=unb(b);cfg.lan.key=cfg.ts.key='';lastSeen=null;save('lastSeen',null);save('cfg3',cfg);readSecure();close();setup();connect();go('dash');toast(r.told?'This '+DEV+' was removed from the PC':'Forgotten here. Also remove this '+DEV+' on the PC page')}
function setup(){if(window.Native&&Native.setup)Native.setup(!!cfg.notify,JSON.stringify([cfg.lan,cfg.ts].map(p=>({host:p.host}))))}
function send(tag,path){if(tag.startsWith('k:')){if(down||error||keyBad||!cfg[active].key){pending.clear();toast('Connect to your PC first');return}tag+=':'+gen}const[u,a]=url(path);Native.post(tag,u,a)}
function toast(t,undo){const e=$('#toast');e.textContent=t;e.classList.toggle('undo',!!undo);if(undo){const b=document.createElement('button');b.type='button';b.textContent='Undo';b.onclick=()=>{e.classList.remove('in');undo()};e.append(b)}e.classList.add('in');clearTimeout(toastTimer);toastTimer=setTimeout(()=>e.classList.remove('in'),undo?7000:4500)}
function bar(){const on=selecting&&tab==='proc';$('#bar').classList.toggle('in',on);document.body.classList.toggle('selecting',on);if(on){$('#count').textContent=sel.size+' selected';$('#bar .danger').disabled=!sel.size;$('#bar [data-act=pausesel]').disabled=!sel.size;$('#bar .danger').style.opacity=sel.size?1:.4}}
function selectMode(on){selecting=on;if(!on)sel.clear();chips();render()}
function toggle(key){const g=groups().find(x=>x.key===key);if(!g)return;if(!can(g).length){toast('The monitor helper cannot be ended');return}const off=picked(g);can(g).forEach(p=>off?sel.delete(tid(p)):sel.add(tid(p)));popped=key;render();popped=null}
function control(verb,ids,stay){ids.forEach(t=>pending.add(t));asking=null;if(!stay&&!inSide())procKey=null;sheet();if(!stay)selectMode(false);const t=ids.join(',');send('k:'+verb,verb==='end'?'/kill?t='+t:'/proc?a='+verb+'&t='+t)}
function endNow(){if(!asking||!asking.list)return;control(asking.verb,(asking.withKids?asking.list.concat(asking.kids):asking.list).map(p=>p.t))}
function other(verb,code,b64){if(verb==='game'){gameReply(code);return}
 pending.clear();pBusy=0;
 if(code!==200)toast(code===403?'This is turned off in the settings on the PC':code===0?'No reply from the PC':code===404||code===405?'Update the helper on the PC':why(code));
 else if(verb!=='power'){let r=[];try{r=cleanResults(JSON.parse(decode(b64)))}catch(e){}const ok=r.filter(x=>x.ok).length,bad=r.filter(x=>!x.ok);toast({suspend:'Paused ',resume:'Resumed ',low:'Lowered priority: ',normal:'Normal priority: ',watch:'You will be told within about 15 min. Watching ',unwatch:'Stopped watching '}[verb]+ok+(bad.length?' · '+bad.length+' failed: '+bad[0].error:''))}
 render();pollProc()}
function ended(code,b64){const sent=[...pending];
 const done=()=>{animating=false;pending.clear();pBusy=0;render();if(procKey)sheet();pollProc()};
 if(code!==200){toast(code===403?'This is turned off in the settings on the PC':code===0?'No reply. Check the list to see what ended':code===404||code===405?'Update the helper on the PC':why(code));done();return}
 let r=[];try{r=cleanResults(JSON.parse(decode(b64)))}catch(e){}
 const ok=r.filter(x=>x.ok),bad=r.filter(x=>!x.ok);
 toast((ok.length?'Ended '+(ok.length===1?ok[0].name:ok.length+' processes'):'Nothing was ended')+(bad.length?' · '+bad.length+' failed: '+bad[0].error:''));
 if(ok.length&&navigator.vibrate&&cfg.vibrate)navigator.vibrate(40);
 const pids=new Set(ok.map(x=>x.pid)),gone=sent.filter(t=>pids.has(+t.split('-')[0]));
 procs=procs.filter(p=>!gone.includes(tid(p))||(p.__gone=true));
 animating=true;document.querySelectorAll('#main .row[data-proc]').forEach(el=>{const g=groups().find(x=>x.key===el.dataset.proc);if(g&&g.list.every(p=>p.__gone))el.classList.add('gone')});
 setTimeout(()=>{procs=procs.filter(p=>!p.__gone);done()},260)}
const when=t=>{const d=new Date(t*1000),now=new Date();return(d.toDateString()===now.toDateString()?'':d.toLocaleDateString([], {day:'numeric',month:'short'})+' ')+Trend.clock(d/1000)};
const series=[['cpu','Processor load','%',100,'cpu'],['gpu','Graphics load','%',100,'gpu'],['ram','Memory used','%',100,'ram'],['cpuTemp','Processor temperature','°C',null,'cpu'],['gpuTemp','Graphics temperature','°C',null,'gpu']];
const sampleValue=v=>v!==null&&v!==undefined&&v!==''&&Number.isFinite(+v)?+v:null;
function since(){const now=Date.now()/1000;return hist.samples.filter(s=>sampleValue(s.t)!==null&&s.t>=now-span()&&s.t<=now).slice().sort((a,b)=>a.t-b.t)}
const chartNumber=v=>Number(Number(v).toFixed(1)).toLocaleString(undefined,{maximumFractionDigits:1});
const sourceTime=t=>new Date(t*1000).toLocaleString([],{month:'short',day:'numeric',hour:'2-digit',minute:'2-digit',second:'2-digit'});
/** The 1, 6 and 24 hour graphs, at the end of Trends, Day. */
function performance_(){
 const l=since(),vals=k=>l.map(s=>sampleValue(s[k])).filter(v=>v!==null),gpu=vals('gpu'),every=Number(hist.every)||30;
 // Duration is sample-based, not an exact continuous duration; do not fill missing intervals.
 const busy=l.filter(s=>sampleValue(s.gpu)!==null&&s.gpu>=80).length*every,stat=(title,v)=>`<div><small>${title}</small><b>${v}</b></div>`;
 const last=l.length?l[l.length-1]:null,expected=Math.max(1,Math.round(range/every)),coverage=Math.min(100,Math.round(l.length/expected*100));
 const chosen=series.filter(([k,n,u])=>historyKind==='all'||historyKind==='load'&&u==='%'||historyKind==='temp'&&u==='°C');
 return `<div class="section-label"><h2>Performance history</h2></div>${seg('range',[['3600','1 hour'],['21600','6 hours'],['86400','24 hours']],String(range),'Time shown')}<section class="card activity-summary">${head('Summary',last?'Recorded on PC · '+l.length+' readings · '+coverage+'% of window':'No readings in selected interval')}<div class="history-source"><span>${last?'Latest recorded: '+sourceTime(last.t):'Waiting for PC history'}</span>${histError?'<span class="warn">Refresh failed · '+esc(histError)+'</span>':''}</div><div class="summary-grid">${stat('GPU ≥80% · est.',gpu.length?dur(busy):'—')}${stat('Peak CPU',vals('cpuTemp').length?chartNumber(Math.max(...vals('cpuTemp')))+' °C':'—')}${stat('Peak GPU',vals('gpuTemp').length?chartNumber(Math.max(...vals('gpuTemp')))+' °C':'—')}</div></section><div class="history-toolbar"><div><h2>Graphs</h2><p>${every}s sample interval · missing readings stay blank</p></div><div class="view-control" role="group" aria-label="Chart metrics">${[['all','All'],['load','Load'],['temp','Temp']].map(([key,label])=>`<button type="button" data-act="history-kind" data-kind="${key}" aria-pressed="${historyKind===key}">${label}</button>`).join('')}</div></div><div class="grid history-grid">${chosen.map(([k,name,u,,color])=>{const v=vals(k);if(!v.length)return `<section class="card trend-card"><h3>${name}</h3><div class="history-unavailable">No readings in this range</div></section>`;const latest=l.slice().reverse().find(p=>sampleValue(p[k])!==null),lastValue=sampleValue(latest[k]),mean=v.reduce((a,b)=>a+b,0)/v.length,peak=Math.max(...v),min=Math.min(...v);return `<section class="card trend-card"><div class="trend-title"><div><h3><i class="series-dot ${color}" aria-hidden="true"></i>${name}</h3><strong class="trend-value" aria-label="Last recorded ${chartNumber(lastValue)} ${u}">${chartNumber(lastValue)}<small> ${u}</small></strong><span class="trend-time">Last recorded ${when(latest.t)}</span></div><div class="trend-summary"><span>Min <b>${chartNumber(min)}${u}</b></span><span>Avg <b>${chartNumber(mean)}${u}</b></span><span>Peak <b>${chartNumber(peak)}${u}</b></span></div></div><div class="history-chart-surface"><canvas data-h="${k}" data-color="${color}" tabindex="0" role="img" aria-label="${name} over selected interval; tap or use left and right arrows to inspect readings, Escape to clear" aria-describedby="readout-${k}"></canvas><div class="chart-readout" id="readout-${k}" aria-live="polite">Touch the graph to read a moment</div></div></section>`}).join('')}</div>`
}
function historyDomain(k,l){
 if(/^(cpu|gpu|ram)$/.test(k))return [0,100]; // fixed comparable utilization axis
 if(!/Temp$/.test(k)){const {f}=scaleOf(k,l);return [0,roundUp(Math.max(0,...l.map(s=>(sampleValue(s[k])||0)*f)))]}
 const v=l.flatMap(s=>[sampleValue(s.cpuTemp),sampleValue(s.gpuTemp)]).filter(n=>n!==null);
 return [Math.min(0,Math.floor(Math.min(...v,0)/20)*20),Math.max(100,Math.ceil(Math.max(...v,100)/20)*20)];
}
const historyFrame=(w,h)=>({left:35,right:w-8,top:11,bottom:h-29});
function nearestSample(l,t,every){let pick=null,dist=Infinity;for(const p of l){const d=Math.abs(p.t-t);if(d<dist){pick=p;dist=d}}return dist<=every*1.25?pick:null}
function drawHistory(cv){
 const c=chartContext(cv);if(!c||!hist)return;const {w,h,x,css}=c,k=cv.dataset.h,col=chartColor(css,cv.dataset.color),l=since(),{u,f:size}=scaleOf(k,l),[lo,hi]=historyDomain(k,l),range=span(),end=Date.now()/1000,start=end-range,{left,right,bottom,top}=historyFrame(w,h),every=Number(hist.every)||30;
 const px=t=>left+(t-start)/range*(right-left),py=v=>bottom-(v-lo)/(hi-lo)*(bottom-top);
 x.font=chartFont(css,11);x.textAlign='right';x.textBaseline='middle';x.fillStyle=css.getPropertyValue('--dim').trim();x.strokeStyle=css.getPropertyValue('--line').trim();x.lineWidth=1;
 // Axis marks have readable units; lines use straight segments (no smoothing).
 [0,.25,.5,.75,1].forEach(f=>{const y=bottom-(bottom-top)*f;x.beginPath();x.moveTo(left,y);x.lineTo(right,y);x.stroke();x.fillText(String(hi-lo>=8?Math.round(lo+(hi-lo)*f):Number((lo+(hi-lo)*f).toFixed(2))),left-6,y)});
 const fmt=(t,i)=>{const d=new Date(t*1000),time=Trend.clock(d/1000);return i===0&&d.toDateString()!==new Date(end*1000).toDateString()?d.toLocaleDateString([],{month:'short',day:'numeric'})+' · '+time:time};
 const ticks=w<330&&range>=86400?[0,1]:[0,.5,1];ticks.forEach((f,i)=>{const at=left+(right-left)*f;x.strokeStyle=css.getPropertyValue('--line').trim();x.beginPath();x.moveTo(at,top);x.lineTo(at,bottom);x.stroke();x.textAlign=f===0?'left':f===1?'right':'center';x.textBaseline='alphabetic';x.fillStyle=css.getPropertyValue('--dim').trim();x.fillText(f===1?'Now':fmt(start+range*f,i),at,h-6)});
 x.save();x.beginPath();x.rect(left,top,right-left,bottom-top);x.clip();
 let prev=null,validCount=0,part=[];const area=()=>{if(part.length>1){x.save();x.globalAlpha=.12;x.beginPath();part.forEach(([a,b],i)=>i?x.lineTo(a,b):x.moveTo(a,b));x.lineTo(part[part.length-1][0],bottom);x.lineTo(part[0][0],bottom);x.closePath();x.fill();x.restore()}part=[]};
 {const line=[];for(const p of l){const v=sampleValue(p[k]);if(v===null||(line.length&&p.t-line[line.length-1]>every*2.5)){x.fillStyle=col;area();line.length=0}if(v!==null){part.push([px(p.t),py(v*size)]);line.push(p.t)}}x.fillStyle=col;area()}
 x.strokeStyle=col;x.fillStyle=col;x.lineWidth=1.8;x.lineJoin='round';x.lineCap='round';x.beginPath();
 for(const p of l){const v=sampleValue(p[k]);if(v===null){prev=null;continue}validCount++;
  const qx=px(p.t),qy=py(v*size);if(!prev||p.t-prev.t>every*2.5){x.moveTo(qx,qy);x.fillRect(qx-1,qy-1,2,2)}else x.lineTo(qx,qy);prev=p;
 }
 x.stroke();x.restore();
 // The level at which the PC gives an alert, and what happened at the time.
 const alert=k==='gpuTemp'?levels().gpu:k==='cpuTemp'?levels().cpu:null;
 if(alert!==null&&alert>lo&&alert<hi){const y=py(alert);x.save();x.strokeStyle=x.fillStyle=css.getPropertyValue('--warn').trim();x.setLineDash([5,4]);x.beginPath();x.moveTo(left,y);x.lineTo(right,y);x.stroke();x.textAlign='left';x.textBaseline='bottom';x.fillText('Alert at '+alert+' °C',left+4,y-2);x.restore()}
 const dots=validCount&&!/^(down|up|rd|wr)$/.test(k)?marks().filter(e=>e.t>=start&&e.t<=end).slice(0,40):[];
 for(const e of dots){const p=nearestSample(l,e.t,every),v=p&&sampleValue(p[k]);if(v===null||v===undefined||v===false)continue;x.beginPath();x.arc(px(e.t),py(v*size),4,0,Math.PI*2);x.fillStyle=css.getPropertyValue('--inset').trim();x.fill();x.strokeStyle=e.level?css.getPropertyValue(e.level==='hot'?'--hot':'--warn').trim():css.getPropertyValue('--tx').trim();x.lineWidth=2;x.stroke()}
 if(validCount===0){x.fillStyle=css.getPropertyValue('--dim').trim();x.font=chartFont(css);x.textAlign='center';x.textBaseline='middle';x.fillText('No readings',(left+right)/2,(top+bottom)/2)}
 const readout=document.getElementById('readout-'+k);
 if(historyCursor&&historyCursor.key===k&&historyCursor.t>=start&&historyCursor.t<=end){
  const picked=nearestSample(l,historyCursor.t,every),cursorX=px(picked?picked.t:historyCursor.t),v=picked?sampleValue(picked[k]):null;
  x.strokeStyle=css.getPropertyValue('--dim').trim();x.setLineDash([3,3]);x.lineWidth=1;x.beginPath();x.moveTo(cursorX,top);x.lineTo(cursorX,bottom);x.stroke();x.setLineDash([]);
  if(v!==null){x.fillStyle=col;x.beginPath();x.arc(cursorX,Math.max(top,Math.min(bottom,py(v*size))),3.5,0,Math.PI*2);x.fill();x.strokeStyle=css.getPropertyValue('--inset').trim();x.lineWidth=1.4;x.stroke()}
  const text=sourceTime(picked?picked.t:historyCursor.t)+' · '+(v===null?'No sample':chartNumber(v*size)+' '+u)+(h=>h?' · '+h.text:'')(dots.find(e=>Math.abs(px(e.t)-cursorX)<9));
  if(readout&&readout.textContent!==text){readout.textContent=text;readout.classList.add('selected')}
 }else if(readout){readout.textContent='Touch the graph to read a moment';readout.classList.remove('selected')}
}
function inspectHistory(cv,t){historyCursor={key:cv.dataset.h,t};main.querySelectorAll('canvas[data-h]').forEach(drawHistory)}
function historyPointer(e){const cv=e.target.closest('canvas[data-h]');if(!cv||!hist)return;const r=cv.getBoundingClientRect(),{left,right}=historyFrame(r.width,r.height),f=Math.max(0,Math.min(1,(e.clientX-r.left-left)/(right-left)));inspectHistory(cv,Date.now()/1000-span()+span()*f)}
function historyKey(e){
 const cv=e.target.closest('canvas[data-h]');if(!cv||!hist||!['ArrowLeft','ArrowRight','Home','End','Escape'].includes(e.key))return;e.preventDefault();
 if(e.key==='Escape'){historyCursor=null;main.querySelectorAll('canvas[data-h]').forEach(drawHistory);return}
 const l=since();if(!l.length)return;const current=historyCursor&&historyCursor.key===cv.dataset.h?historyCursor.t:l[l.length-1].t;let i=l.findIndex(p=>p.t>=current);if(i<0)i=l.length-1;
 if(e.key==='Home')i=0;else if(e.key==='End')i=l.length-1;else i=Math.max(0,Math.min(l.length-1,i+(e.key==='ArrowLeft'?-1:1)));inspectHistory(cv,l[i].t)
}
/** The PC sends only what is new since the last time. */
function addHistory(old,now){if(!old||!old.samples.length)return now;const first=now.samples.length?now.samples[0].t:Infinity,from=Date.now()/1000-86700;return{...now,samples:old.samples.filter(s=>s.t<first&&s.t>from).concat(now.samples)}}
function pollHist(){if(paused||document.hidden||!cfg[active].key||(tab!=='act'&&tab!=='dash'))return;if(hBusy&&Date.now()-hBusy<10000)return;hBusy=Date.now();const last=hist&&hist.samples.length?hist.samples[hist.samples.length-1].t:0,[u,a]=url('/history'+(last?'?since='+last:''));Native.fetch('h:'+gen,u,a)}
function chips(){const box=$('#chips'),games=tab==='proc'&&ptab==='games';box.hidden=games||tab==='act';$('#search').hidden=tab==='act';$('#ptab').innerHTML=tab==='act'&&two()?activityTabs():tab==='proc'?seg('ptab',[['programs','Programs'],['games','Games']],ptab,'Programs or games'):'';$('#search').placeholder=games?'Search games and programs':tab==='proc'?'Search programs':'Search sensors';$('#search').setAttribute('aria-label',$('#search').placeholder);
 if(tab==='proc')box.innerHTML=[['CPU','CPU'],['GPU','GPU'],['Memory','RAM'],['Disk','Disk']].map(([k,t])=>`<button class="chip${k===sort?' on':''}" data-sort="${k}" aria-pressed="${k===sort}">${t}</button>`).join('')+`<button class="chip select${selecting?' on':''}" data-select="1" aria-pressed="${selecting}">${selecting?'Selecting':'Select'}</button>`;
 else if(tab==='all')box.innerHTML=types.map(t=>`<button class="chip${t===filter?' on':''}" data-type="${t}">${t}</button>`).join('')}
// Rows glide to their new place when the live order changes. Nothing is measured when the list stays as it is.
let glide=null;
function render(){if(animating)return;glide=matchMedia('(prefers-reduced-motion:reduce)').matches?null:new Map();paint();bar();const old=glide;glide=null;
 if(old&&old.size)main.querySelectorAll('.row[data-proc]').forEach(e=>{const was=old.get(e.dataset.proc);if(was===undefined)return;const d=was-e.getBoundingClientRect().top;if(Math.abs(d)>2&&Math.abs(d)<700&&e.animate)e.animate([{transform:`translateY(${d}px)`},{transform:'none'}],{duration:260,easing:'ease-out'})})}
let shown='';
function navDot(){const n=unseen().length,b=$('nav [data-t=act]');b.classList.toggle('dot',n>0);b.setAttribute('aria-label','Activity'+(n?', '+n+(n===1?' new alert':' new alerts'):''))}
function paint(){$('#phone-actions').hidden=tab!=='set';document.querySelectorAll('nav button').forEach(b=>{const on=b.dataset.t===tab;b.classList.toggle('on',on);if(on)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current')});
 const blocked=!!flow||!cfg[active].key||!!keyBad||down||!!error;$('#tools').hidden=blocked||!['all','proc'].concat(two()?'act':[]).includes(tab);const pg=flow||!paired()?null:page&&tab==='dash'?pageTitle():sub&&tab==='act'&&!two()?subTitle():null;$('#back').hidden=!pg;$('#device').hidden=!pg||!pg[1];$('#host').hidden=!!pg;$('#device').textContent=pg?pg[1]:'';document.body.classList.toggle('onpage',!!pg);$('#seg').hidden=!(segOpen&&paired()&&!flow);document.body.classList.toggle('onalert',!!(pg&&sub&&tab==='act'));navDot();
 $('#head').textContent=pg?pg[0]:{dash:'PC Monitor',proc:'Programs',act:'Activity',all:'Sensors',set:'Settings'}[tab];
 document.querySelectorAll('#seg button').forEach(b=>b.classList.toggle('on',b.dataset.m===cfg.mode));paintLink();splitUp(blocked);document.body.classList.toggle('playing',tab==='dash'&&!page&&!blocked&&inGaming()&&sensors.length>0);
 if(tab==='set')return paintSide();const html=flow?flowCard():blocked&&!(tab==='act'&&sub&&sub.k==='set'&&ps&&cfg[active].key)?stateCard():tab==='proc'?processes():tab==='act'?activity():sensors.length?(tab==='dash'?page?pageView():secureCard()+dash():all()):stateCard();
 // Rebuild the screen only when something on it changed.
 if(html!==shown){const y=main.scrollTop,at=document.activeElement,focus=at&&at.dataset.h,place=big()?spotOf(main,at):null,mark=!place&&at&&main.contains(at)&&['tg','t'].find(k=>at.dataset[k]),was=mark&&at.dataset[mark],spot=at&&at._at;if(glide)main.querySelectorAll('.row[data-proc]').forEach(e=>glide.set(e.dataset.proc,e.getBoundingClientRect().top));main.innerHTML=shown=html;if(y)main.scrollTop=y;if(place)refocus(main,place);if(mark){const e=[...main.querySelectorAll('[data-'+mark+']')].find(x=>x.dataset[mark]===was);if(e){if(spot>=0)e._at=spot;e.focus({preventScroll:true})}}if(focus){const next=[...main.querySelectorAll('canvas[data-h]')].find(e=>e.dataset.h===focus);if(next)next.focus({preventScroll:true})}}fitTiles();paintSide();paintTrends();main.querySelectorAll('canvas[data-g]').forEach(draw);main.querySelectorAll('canvas[data-run]').forEach(drawRun);main.querySelectorAll('canvas[data-h]').forEach(drawHistory)}
function go(t){page=sub=procKey=null;autoAlert=0;if(t==='act'){if(home.atab==='alerts')fresh=new Set();newFrom=home.act;home.act=Math.floor(Date.now()/1000);allEvents=false;saveHome()}tab=t;shown='';historyCursor=null;selecting=false;sel.clear();if(main.classList.contains('enter')){main.classList.remove('enter');void main.offsetWidth}main.classList.add('enter');$('#search').value='';asking=null;close();chips();render();if(t==='set')settings();main.scrollTop=0;if(t==='proc')pollProc();if(t==='act'||t==='dash')pollHist();pollAct();if(t==='proc'&&ptab==='games')pollGames()}
const via=()=>active==='ts'||cfg[active].host.startsWith('100.')?'Tailscale':'Home Wi-Fi';
function linkText(){const c=$('#status').className;if(!paired())return'Not connected to a PC yet';if(keyBad)return'Not connected to your PC';return c.includes('ok')?'Connected through '+via():c.includes('bad')?'Not connected to your PC':'Connecting through '+via()+'…'}
let segOpen=false,lastSeen=load('lastSeen',null);
function paintLink(){const el=$('#host'),c=$('#status').className,r=paired()&&cfg[active].host?via():'',tsOff=r==='Tailscale'&&window.Native&&Native.tailscaleOn&&!Native.tailscaleOn();
 let t,k='';if(!paired())t='Not connected yet';else if(keyBad){t='Connect your '+DEV+' again';k='bad'}else if(!r)t='PC not found on this route';
 else if(paused)t=r+' · Paused';else if(c.includes('ok')){t=r+' · Live';k='ok'}else if(lostAt&&sensors.length&&!down&&!error)t=r+' · Reconnecting…';else if(tsOff){t='Tailscale · Off or not installed';k='off'}else if(c.includes('bad')){t=r+' · Can’t reach PC';k='bad'}else t=r+' · Connecting…';
 el.textContent=t;el.className=k+(paired()?' tap':'');el.disabled=!paired();el.setAttribute('aria-label',t+(paired()?'. Change connection':''))}
function status(t,c){$('#status').textContent=t;$('#status').className='pill '+c;paintLink()}
function url(path){const p=cfg[active];return[p.host,path]}
// ---- Staying connected. Readings are asked for again and again, and one lost request must not hold up the next.
// tries: how many attempts failed since the last answer. lostAt: when the readings stopped, 0 while they arrive.
let tries=0,lostAt=0,attempt=0,open=new Map(),retryTimer=0,cardTimer=0,slowTimer=0,healTimer=0,wokeAt=0;
// For the first two minutes it tries quickly, after that it saves the battery.
const early=()=>Date.now()-lostAt<120000;
const known=()=>(cfg.mode==='auto'?['lan','ts']:[active]).filter(x=>cfg[x].host&&cfg[x].key);
/** Asks for the readings. fresh: on new connections and over every known route at once, because the open connection or the route may be dead. */
function askNow(fresh){if(paused||document.hidden||!paired())return;clearTimeout(retryTimer);retryTimer=0;let routes=[active];
 if(fresh){if(window.Native&&Native.fresh)Native.fresh();routes=known()}
 routes=routes.filter(x=>cfg[x].host&&cfg[x].key);if(!routes.length)return;
 // A PC that has just woken up does not answer what was sent before: while it is lost, a new try starts soon beside the old one.
 clearTimeout(slowTimer);if(lostAt)slowTimer=setTimeout(()=>{if(sBusy&&lostAt){tries++;askNow(true)}},early()?1500:5000);
 attempt++;sBusy=Date.now();open=new Map(routes.map(x=>[x,1]));for(const x of routes)Native.fetch('s:'+gen+':'+attempt+':'+x,cfg[x].host,'/sensors')}
function poll(){if(paused||document.hidden||!cfg[active].key||retryTimer)return;
 // No answer yet: late ones still count, but a second try on a new connection starts beside it.
 if(sBusy){if(Date.now()-sBusy<(tries<2?2500:5000))return;tries++;lose();askNow(true);return}
 if(!cfg[active].host&&!known().length)return;askNow(tries>0||!cfg[active].host)}
/** The first tries follow quickly. It never gives up while the app is open. */
function retry(){clearTimeout(retryTimer);retryTimer=setTimeout(()=>{retryTimer=0;askNow(true)},[600,1000,1500][tries]||(early()?1500:3000))}
function lose(){if(!lostAt){lostAt=Date.now();
 // Its address may have changed. The network is searched while the saved address is still being asked.
 clearTimeout(healTimer);healTimer=setTimeout(()=>{if(lostAt&&!paused&&!document.hidden)heal()},1200);
 clearTimeout(cardTimer);cardTimer=setTimeout(()=>{if(lostAt&&!paused&&!document.hidden&&!keyBad&&!error&&paired())fail(why(0),true)},10000)}if(sensors.length&&!down&&!error)status('Reconnecting','');stale()}
const stale=()=>document.body.classList.toggle('stale',!!lostAt&&sensors.length>0&&!down&&!error);
function resume(){paused=false;$('#pause').textContent='❚❚';$('#pause').setAttribute('aria-label','Pause readings');$('#pausebar').hidden=true}
/** Coming back to the app, a changed network and Resume: everything that was waiting is forgotten, and the PC is asked at once. */
function wake(){if(document.hidden)return;const was=paused;resume();if(!paired()){paintLink();return}if(!was&&Date.now()-wokeAt<400)return;wokeAt=Date.now();
 gen++;sBusy=pBusy=hBusy=glBusy=tBusy=aBusy=0;asks.clear();if(pending.size){pending.clear();if(asking===null&&!animating)render()}tries=0;healAt=0;if(Date.now()-findingAt>30000)finding=false;
 if(!keyBad){lostAt=0;lose()}status(sensors.length&&!down?'Reconnecting':'Connecting','');askNow(true);timers()}
window.onWake=wake;
/** Another network, or a VPN that came or went. What arrives now is kept; if nothing does, the usual tries follow. */
let netTimer=0;window.onNet=()=>{if(document.hidden||paused||!paired())return;clearTimeout(netTimer);netTimer=setTimeout(()=>{healAt=0;tries=0;askNow(true)},250)};
document.addEventListener('visibilitychange',()=>{if(!document.hidden)wake();else{clearTimeout(retryTimer);retryTimer=0}});
function pollProc(){if(paused||document.hidden||!cfg[active].key||(tab!=='proc'&&tab!=='dash'))return;if(lostAt||pBusy&&Date.now()-pBusy<8000)return;pBusy=pLast=Date.now();const[u,a]=url('/processes');Native.fetch('p:'+gen,u,a)}
function connect(){gen++;sBusy=pBusy=0;tries=0;lostAt=0;clearTimeout(cardTimer);active=(cfg.mode==='auto'?(cfg.lan.host||!cfg.ts.host?'lan':'ts'):cfg.mode);sensors=[];byId={};stats={};procs=[];procInfo=null;sheetId=null;sel.clear();selecting=false;pending.clear();animating=false;asking=procKey=null;sheet();chips();error=procError='';hist=null;gl=null;glBusy=0;histError='';hBusy=tBusy=aBusy=0;trends=alerts=brief=ps=null;trendErr=alertErr=psErr='';oldHelper=false;asks.clear();resume();keyBad='';linkBad='';down=false;status(cfg[active].key?'Connecting':'Not set up','');stale();render();askNow(true);pollProc();pollHist()}
function timers(){clearInterval(hTimer);hTimer=setInterval(()=>{pollHist();pollAct();if(tab==='proc'&&ptab==='games')pollGames()},30000);clearInterval(sTimer);clearInterval(pTimer);sTimer=setInterval(poll,+cfg.every);pTimer=setInterval(()=>{if(tab==='proc'||Date.now()-pLast>=5000)pollProc()},Math.max(2000,+cfg.every))}
const decode=b=>{const t=atob(b),u=new Uint8Array(t.length);for(let i=0;i<u.length;i++)u[i]=t.charCodeAt(i);return new TextDecoder().decode(u)};
const why=c=>c===495?'This is not the PC you paired with':c===496?'The encrypted connection failed':c===401?'Your PC no longer accepts this '+DEV:c===502?'The helper cannot read the sensors':c?'The PC replied with error '+c:'Cannot reach your PC';
function fail(m,unreachable){warming=false;
 misses=unreachable?misses+1:0;if(misses>=3)heal();tries++;retry();
 // For ten seconds the last readings stay on the screen. Then a card says that the PC cannot be reached, and it goes on trying.
 if(unreachable){lose();if(sensors.length&&!down&&!error&&Date.now()-lostAt<9900)return}else lostAt=lostAt||Date.now();
 error=m;linkBad='';down=unreachable;status('Offline','bad');procs=[];procInfo=null;sel.clear();selecting=false;const kept=inSide()?procKey:null;close();procKey=kept;stale();
 if(tab!=='set')render()}
let warming=false;const starting=(code,b64)=>{if(code!==503)return false;try{return JSON.parse(decode(b64)).why==='starting'}catch(e){return false}};
window.onData=function(tag,code,b64){const[kind,g,actionGen]=tag.split(':');if(kind==='k'){if(+actionGen!==gen)return;if(g==='end')ended(code,b64);else other(g,code,b64);return}if(+g!==gen)return;
 if(/^[tabf]$/.test(kind))return actReply(kind,actionGen,code,b64);
 if(kind==='c'){const wasSaving=pcSaving;pcSaving=false;if(code===200){try{pc=cleanSettings(JSON.parse(decode(b64)));pcNote='';pcDirty=false;if(wasSaving)toast('PC alert settings saved')}catch(e){pc=null;pcNote='Could not read the PC settings'}}else if(wasSaving){const btn=$('#pcset [data-act=pcsave]');if(btn){btn.disabled=false;btn.textContent='Save PC alert settings';document.querySelectorAll('#pcset input').forEach(e=>e.disabled=false)}toast('Settings were not saved: '+why(code));return}else{pc=null;pcNote=code===404||code===405?'Run Install.bat on the PC to update the helper.':why(code)}pcCard();return}
 if(kind==='h'){hBusy=0;if(code===200){try{hist=addHistory(hist,cleanHistory(JSON.parse(decode(b64))));histError=''}catch(e){histError='Could not read the history'}}else histError=code===404?'Update the helper on the PC':why(code);
  if((tab==='act'||tab==='dash')&&!touching)render();return}
 if(kind==='g'){glBusy=0;if(+actionGen!==gSeq){pollGames();return}if(code===200){try{gl=cleanGames(JSON.parse(decode(b64)))}catch(e){gl=null}}else if(code===404||code===405)toast('Update the helper on the PC');if(!touching&&tab!=='set'&&!editing){render();if(procKey&&!asking)sheet()}return}
 if(kind==='p'){pBusy=0;if(down||error||keyBad)return;if(code===200){try{const j=JSON.parse(decode(b64));procInfo=cleanInfo(j);setBrief(procInfo.alerts);pollAct();procs=list(j.processes).map(cleanProcess);procError='';gameChange();wantGames();const alive=new Set(procs.map(tid));sel.forEach(t=>{if(!alive.has(t))sel.delete(t)})}catch(e){procError='Could not read the process list'}}else if(starting(code,b64)){procError='';procInfo=null;procs=[]}else{procError=why(code);procInfo=null;procs=[]}
  if(!paused&&!touching&&!animating&&(tab==='proc'||tab==='dash')){render();if(procKey&&!asking)sheet()}return}
 if(paused)return;const route=tag.split(':')[3];
 // Two routes were asked: one that fails says nothing while the other can still answer.
 if(route){if(code!==200){if(+actionGen!==attempt)return;open.delete(route);if(open.size)return}
  else if(route!==active&&cfg.mode==='auto'){if(!sBusy&&!lostAt&&!(route==='lan'&&+actionGen===attempt))return;active=route}else if(route!==active)return}
 sBusy=0;
 if(code===401){const first=!keyBad;let reason='';try{reason=JSON.parse(decode(b64)).why}catch(e){}if(['clock','keylost','unknown-phone'].includes(reason))keyBad=reason;keyBad=keyBad||'bad';sensors=[];byId={};procs=[];procInfo=null;down=false;const kept=inSide()?procKey:null;close();procKey=kept;status('Offline','bad');
  if(first&&window.Native.identify){Native.identify(cfg[active].host,'why');heal()}if(tab!=='set')render();return}
 if(code===495||code===496){const text=code===495?'wrong':decode(b64)||'Unknown error';fail(why(code),true);linkBad=text;if(tab!=='set')render();return}
 // The helper has just started and Windows has not answered it yet. That is not an error.
 if(starting(code,b64)){warming=true;tries=0;misses=0;error='';down=false;clearTimeout(cardTimer);clearTimeout(slowTimer);clearTimeout(retryTimer);lostAt=lostAt||Date.now();retryTimer=setTimeout(()=>{retryTimer=0;askNow()},1000);status(sensors.length?'Reconnecting':'Connecting','');if(tab!=='set')render();return}
 if(code!==200)return fail(why(code),code===0);
 let next;try{next=parse(JSON.parse(decode(b64)))}catch(e){return fail('Could not read the reply')}
 sensors=next;byId={};warming=false;
 const sampleTime=Date.now()/1000,rawSamples=new Map(sensors.map(s=>[s.id,Number.isFinite(s.n)?s.n:null]));
 sensors.forEach(s=>{if(s.n===null||!/^\/gpu/.test(s.dev)||!/^load$/i.test(s.type)||!/^(gpu core|d3d 3d)$/i.test(s.name))return;const a=stats[s.id]||(stats[s.id]={h:[],sum:0,count:0});const w=a.raw||(a.raw=[]);w.push(s.n);while(w.length>Math.max(1,Math.round(10000/+cfg.every)))w.shift();s.n=w.reduce((x,y)=>x+y,0)/w.length;s.value=s.n.toFixed(1)+' %'});sensors.forEach(s=>{byId[s.id]=s;const a=stats[s.id]||(stats[s.id]={h:[],sum:0,count:0});const v=rawSamples.get(s.id);a.h.push(v);(a.t||(a.t=[])).push(sampleTime);while(a.h.length>cap()){a.h.shift();a.t.shift()}if(v!==null){a.sum+=v;a.count++}});
 for(const id of Object.keys(stats)){if(rawSamples.has(id))continue;const a=stats[id];a.h.push(null);(a.t||(a.t=[])).push(sampleTime);while(a.h.length>cap()){a.h.shift();a.t.shift()}}
 const back=lostAt||!sensors.length;learnPins();tries=0;misses=0;lostAt=0;clearTimeout(cardTimer);clearTimeout(retryTimer);retryTimer=0;error='';linkBad='';keyBad='';down=false;status('Live','ok');stale();if(back){pBusy=hBusy=tBusy=aBusy=0;pollProc();pollHist();pollAct()}
 const m=main3(),reading=(label,x)=>x&&x.n!==null?label+' '+Math.round(x.n)+'%':'';
 const values=[reading('Processor',m.cl),reading('Graphics',m.gl),reading('Memory',m.rl)].filter(Boolean);
 if(values.length){lastSeen={t:Date.now(),v:values.join(' · ')};save('lastSeen',lastSeen)}
 if(cfg.vibrate&&Date.now()-lastBuzz>60000&&sensors.some(s=>/^temperature$/i.test(s.type)&&level(s)==='hot')){lastBuzz=Date.now();if(navigator.vibrate)navigator.vibrate([200,100,200])}
 if(!touching&&tab!=='set'){render();if(sheetId&&!asking)sheet()}};
window.onBack=()=>{if(editing){if(editing.pick){editing.pick=false;paintEdit()}else stopEdit();return true}if(flow){cancel();return true}if(sheetId||asking||procKey&&!inSide()){close();return true}if(selecting){selectMode(false);return true}if(page&&tab==='dash'){closePage();return true}if(procKey){close();return true}if(sub&&tab==='act'&&!(two()&&(!sub.from||sub.from.tab==='act'&&sub.from.atab==='alerts'))){closeSub();return true}if(tab!=='dash'){go('dash');return true}return false};
// The end events are bound to the touched element: a re-render can detach it, and they then never reach window.
addEventListener('touchstart',e=>{touching=true;const up=()=>setTimeout(()=>touching=false,350);['touchend','touchcancel'].forEach(n=>e.target.addEventListener(n,up,{once:true,passive:true}))},{passive:true});
$('#search').oninput=render;
main.addEventListener('click',historyPointer);main.addEventListener('keydown',historyKey);main.addEventListener('pointermove',e=>{if((e.pointerType==='mouse'||e.buttons)&&e.target.matches('canvas[data-h]'))historyPointer(e)},{passive:true});
main.addEventListener('keydown',e=>{if((e.key==='Enter'||e.key===' ')&&e.target.getAttribute('role')==='button'&&e.target.tagName!=='BUTTON'){e.preventDefault();e.target.click()}});
// Press and hold a process to start selecting.
let downAt=null;const stopPress=()=>clearTimeout(pressTimer);
main.addEventListener('pointerdown',e=>{pressed=false;stopPress();const r=e.target.closest('.row[data-proc]');if(!r||tab!=='proc'||selecting)return;downAt=[e.clientX,e.clientY];
 pressTimer=setTimeout(()=>{pressed=true;if(navigator.vibrate&&cfg.vibrate)navigator.vibrate(30);selecting=true;chips();toggle(r.dataset.proc)},450)});
main.addEventListener('pointermove',e=>{if(downAt&&Math.hypot(e.clientX-downAt[0],e.clientY-downAt[1])>10)stopPress()});
['pointerup','pointercancel','scroll'].forEach(n=>main.addEventListener(n,stopPress));
main.addEventListener('contextmenu',e=>e.preventDefault());
document.querySelectorAll('nav button').forEach(b=>b.onclick=()=>b.dataset.t==='act'?goAct():go(b.dataset.t));

$('#pause').onclick=()=>{if(paused){wake();return}paused=true;clearTimeout(retryTimer);retryTimer=0;clearTimeout(cardTimer);lostAt=0;stale();$('#pause').textContent='▶';$('#pause').setAttribute('aria-label','Resume readings');$('#pausebar').hidden=false;status('Paused','')};$('#pausebar button').onclick=wake;
$('#chips').onclick=e=>{const c=e.target.closest('.chip');if(!c)return;if(c.dataset.select){selectMode(!selecting);return}if(c.dataset.sort)sort=c.dataset.sort;if(c.dataset.type)filter=c.dataset.type;chips();main.scrollTop=0;render()};
$('#host').onclick=()=>{if(!paired()||flow)return;segOpen=!segOpen;paint()};
$('#seg').onclick=e=>{const b=e.target.closest('button');if(!b)return;segOpen=false;cfg.mode=b.dataset.m;save('cfg3',cfg);connect()};
$('#scrim').onclick=()=>{if(editing)stopEdit();else close()};
$('#sheet').addEventListener('change',e=>{const k=e.target.dataset.edit;if(!k||!editing)return;const on=e.target.checked;if(k==='card'){const c=e.target.dataset.c;editing.v.hidden=editing.v.hidden.filter(x=>x!==c);if(!on)editing.v.hidden.push(c)}else editing[k]=on;paintEdit(k==='card'?`[data-c="${e.target.dataset.c}"]`:`[data-edit="${k}"]`)});
document.addEventListener('click',e=>{const a=e.target.closest('[data-act]');
 if(a){const k=a.dataset.act;if(k==='home-view')setView(a.dataset.view);else if(k==='edit')edit();else if(k==='edit-cancel')stopEdit();else if(k==='edit-done')endEdit();
  else if(k==='edit-reset'){editing.v=freshView(editing.view);paintEdit()}else if(k==='drop'){editing.pins.splice(+a.dataset.i,1);paintEdit()}else if(k==='pick-open'){editing.pick=true;paintEdit();$('#sheet').scrollTop=0}else if(k==='pick-back'){editing.pick=false;paintEdit()}
  else if(k==='pick-one'){const s=byId[a.dataset.s];if(s)editing.pins.push(pinFrom(s));editing.pick=false;paintEdit()}
  else if(k==='move'){const l=a.dataset.l==='pins'?editing.pins:editing.v.order,i=+a.dataset.i,j=i+ +a.dataset.d;if(j>=0&&j<l.length){[l[i],l[j]]=[l[j],l[i]];paintEdit(`[data-l="${a.dataset.l}"][data-i="${j}"][data-d="${a.dataset.d}"]`)}}
  else if(k==='unpin'){home.pins.splice(+a.dataset.i,1);saveHome();render()}else if(k==='teal-yes'||k==='teal-no'){home.teal=false;saveHome();if(k==='teal-yes'){cfg.accent='teal';save('cfg3',cfg);look()}render()}
  else if(k==='ended'){home.seen=+a.dataset.t;saveHome();render()}else if(k==='game')editGame(a.dataset.exe);else if(k==='notgame'){const exe=editing.exe;stopEdit();setGame({exe},false)}
  else if(k==='gsw'){const x=a.dataset.folder?{folder:a.dataset.folder}:{exe:a.dataset.exe};setGame(x,a.checked);if(procKey)sheet()}
  else if(k==='answer')answerGame(a.dataset.exe,a.dataset.v==='1');else if(k==='games-on'){if(setGames(true)){chips();render()}}else if(k==='games-set'){if(!setGames(a.checked))a.checked=!a.checked}else if(k==='games-auto'){home.auto=a.checked;saveHome()}
  else if(k==='page'){const[p,d]=a.dataset.p.split('|'),[n,f]=p.split(':');openPage(n,a.dataset.d||d,f)}else if(k==='back'){if(sub&&tab==='act')closeSub();else closePage()}else if(k==='p-range'){pageOpt.r=+a.dataset.v;historyCursor=null;render()}else if(k==='p-metric'){pageOpt.m=a.dataset.v;historyCursor=null;render()}else if(k==='p-sort'){pageOpt.s=a.dataset.v;render()}
  else if(k==='ptab'){ptab=a.dataset.v;selecting=false;sel.clear();$('#search').value='';chips();render();main.scrollTop=0;procKey=null;paintSide();pollGames()}else if(k==='see-games'){ptab='games';go('proc')}else if(k==='by-pid'){if(!grouped&&inSide()&&procKey&&procKey[0]==='p'){const x=groupFor(procKey);procKey=x?'g'+x.name:null}grouped=!grouped;sel.clear();render()}else if(k==='show-procs'){showProcs=!showProcs;sheet()}else if(k==='range'){range=+a.dataset.v;historyCursor=null;render()}else if(k==='activity')goAct(a.dataset.to);else if(k==='all-events'){allEvents=!allEvents;render()}else if(k==='all-sensors')go('all');else if(k==='history-kind'){historyKind=a.dataset.kind;historyCursor=null;render()}else if(k==='hardware'){const h=a.dataset.hw;moreHardware.has(h)?moreHardware.delete(h):moreHardware.add(h);render()}else if(k==='find')findPc();else if(k==='tailscale')Native.openTailscale();else if(k==='pair'){const i=a.dataset.i,f=$(`input[name="${i}.host"]`);startPair(f?f.value:cfg[i].host,i)}else if(k==='pick')startPair(flow.list[+a.dataset.i].host);else if(k==='cancel')cancel();else if(k==='different'){cancel();show({s:'result',r:'different'})}else if(k==='match'){if(flow&&flow.s==='code'){Native.pairConfirm();show({...flow,ok:true})}}else if(k==='forget')forgetPc();else if(k==='doforget'){close();Native.forget([cfg.lan.host,cfg.ts.host].filter(Boolean).join(','))}else if(k==='settings')go('set');else if(k==='procs'){if(a.dataset.s)sort={VRAM:'GPU'}[a.dataset.s]||a.dataset.s;grouped=true;ptab='programs';go('proc')}else if(k==='close')close();else if(k==='endgroup'){const x=groupFor(procKey);if(x)ask(x.list)}else if(k==='endone')ask(procs.filter(p=>tid(p)===a.dataset.idT));else if(k==='doend')endNow();
  else if(k==='selnone')selectMode(false);else if(k==='selall'){const q=$('#search').value.trim().toLowerCase();groups().filter(g=>g.name.toLowerCase().includes(q)||g.list.some(p=>String(p.pid)===q)).forEach(g=>{if(!RISKY.test(g.name)&&!LINK.test(g.name))can(g).forEach(p=>sel.add(tid(p)))});render()}
  else if(k==='endsel')ask(procs.filter(p=>sel.has(tid(p))));
  else if(k==='pausesel')ask(procs.filter(p=>sel.has(tid(p))),'suspend');
  else if(k==='opt'){const x=groupFor(procKey),verb=a.dataset.verb;if(x){const flag={resume:'paused',normal:'low',unwatch:'watched'}[verb],list=x.list.filter(p=>!p.self&&(!flag||p[flag]));if(verb==='suspend')ask(list,verb);else if(list.length){if(verb==='watch'&&!cfg.notify){cfg.notify=true;save('cfg3',cfg);setup()}if(verb!=='resume')list.forEach(p=>p[{low:'low',normal:'low',watch:'watched',unwatch:'watched'}[verb]]=verb==='low'||verb==='watch');control(verb,list.map(tid),verb!=='resume')}}}
  else if(k==='power')askPower(a.dataset.p);else if(k==='dopower'){if(asking&&asking.a){const p=asking.a;close();send('k:power','/power?a='+p+'&when=now')}}
  else if(k==='pcsave')savePc();else if(k==='pcdiscard'){if(!pcSaving){pcDirty=false;pcCard();const box=$('#form-errors');if(box)box.textContent='';toast('PC alert edits discarded')}}else if(k==='pcancel')send('k:power','/power?a=cancel');
  else if(k==='reset'){stats={};a.textContent='Cleared'}else if(k==='pin'){togglePin(sheetId);sheet();render()}return}
 const p=e.target.closest('[data-proc]');if(p){if(pressed){pressed=false;return}if(selecting&&tab==='proc'){toggle(p.dataset.proc);return}showProcs=false;const same=procKey===p.dataset.proc;procKey=p.dataset.proc;sheetId=null;if(inSide()){if(!same)$('#side').scrollTop=0;render();return}sheet();return}
 const g=e.target.closest('[data-dev]');if(g){const d=g.dataset.dev;collapsed.has(d)?collapsed.delete(d):collapsed.add(d);render();return}
 const el=e.target.closest('#main [data-id]');if(el){sheetId=el.dataset.id;procKey=null;sheet()}});
// Versions before 16.5 kept the key here. Android takes it over and the page erases it.
{const k=cfg.lan.key||cfg.ts.key;if(k&&k!==KEPT&&window.Native&&Native.adopt&&Native.adopt(k)){cfg.lan.key=cfg.ts.key=KEPT;save('cfg3',cfg);}}
$('#phone-actions .btn').textContent='Save '+DEV+' settings';layout();started=true;readSecure();look();setup();go('dash');connect();timers();if(!paired()&&window.Native&&Native.scan)findPc();
if(window.Native&&Native.opened)onAlert(Native.opened());
'''
# The page on the PC is one file, so what it shares with the app is written into it, between two marks.
web=open('../pc-helper/web.html',encoding='utf-8',newline='').read()
for name in ('trends.css','trends.js'):
    a,z='/* <%s> */\n'%name,'/* </%s> */'%name
    assert web.count(a)==1 and web.count(z)==1,name
    web=web[:web.index(a)+len(a)]+open(name,encoding='utf-8').read().rstrip('\n')+'\n'+web[web.index(z):]
open('../pc-helper/web.html','w',encoding='utf-8',newline='').write(web)
__import__('os').makedirs('assets',exist_ok=True)
__import__('shutil').copyfile('fonts/InterVariable.woff2','assets/InterVariable.woff2')
__import__('shutil').copyfile('fonts/OFL.txt','assets/Inter-OFL.txt')
js=head_js+shared+cards+pages+activity_js+tablet_js+app_js
# Only the script below may run: it is allowed by its hash, so nothing a reply could slip into the page can. The page
# never loads or sends anything itself (Native does that). Styles stay inline because bars and rings set their size there.
digest=__import__('base64').b64encode(__import__('hashlib').sha256(js.encode('utf-8')).digest()).decode()
csp="default-src 'none'; script-src 'sha256-"+digest+"'; style-src 'unsafe-inline'; font-src 'self'; base-uri 'none'; form-action 'none'"
open('assets/index.html','w',encoding='utf-8',newline='\n').write('<!DOCTYPE html><html><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="'+csp+'"><meta name="viewport" content="width=device-width,initial-scale=1"><style>'+css+'</style></head><body>'+body+'<script>'+js+'</script></body></html>\n')
