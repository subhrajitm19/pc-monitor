/* ---------- Activity: Alerts and Trends ---------- */
// The graphs, texts and sums are in trends.js, which the page on the PC uses too. Here: what this phone asks for and shows.
let trends=null,trendErr='',alerts=null,alertErr='',brief=null,ps=null,psErr='',oldHelper=false,sub=null,fresh=new Set(),tBusy=0,aBusy=0,qSeq=0,asks=new Map(),tui={part:'gpu',drive:''};
const smartSeg=(name,l,cur,label,off)=>`<div class="view-control" role="group" aria-label="${label}">${l.map(([v,t])=>`<button type="button" data-t="${name}:${esc(v)}" aria-pressed="${v===cur}" ${off?'disabled':''}>${t}</button>`).join('')}</div>`;
const tenv={pc:false,name:nice,tile:exe=>avatar(exe),seg:smartSeg};
// Seen alerts are kept by id on this phone. The dot and the count mean: not seen here yet.
const unseen=()=>brief?brief.ids.filter(id=>!home.seenAlerts.includes(id)):[];
function sawAlerts(ids){const l=ids.filter(id=>!home.seenAlerts.includes(id));if(!l.length)return;l.forEach(id=>fresh.add(id));home.seenAlerts=home.seenAlerts.concat(l).slice(-200);saveHome();navDot()}
function setBrief(b){if(b)brief=b}
/** New alerts are read when there are any, trends only while they are on the screen. */
function pollAct(){if(paused||document.hidden||!cfg[active].key||lostAt)return;const t=Date.now(),stale=alerts&&brief&&alerts.v!==brief.v;
 if((tab==='act'||stale)&&!(aBusy&&t-aBusy<10000)){aBusy=t;const[u,a]=url('/alerts'+(alerts?'?v='+alerts.v:''));Native.fetch('a:'+gen,u,a)}
 if(tab==='act'&&(home.atab==='trends'||sub)&&!(tBusy&&t-tBusy<10000)&&!(trends&&t-trends.stamp<20000)){tBusy=t;const[u,a]=url('/trends'+(trends?'?v='+trends.v:''));Native.fetch('t:'+gen,u,a)}
 if(tab==='act'&&settingsBeside()&&!ps)askSmart()}
function askSmart(){const[u,a]=url('/settings');Native.fetch('b:'+gen,u,a)}
/** Something to change on the PC. then(ok, code) runs when it answered. */
function tellPc(kind,path,then){if(down||error||keyBad||!cfg[active].key){toast('Connect to your PC first');then&&then(false,0);return}const n=++qSeq;asks.set(n,then);Native.post(kind+':'+gen+':'+n,...url(path))}
const missing=c=>c===404||c===405;
function actReply(kind,n,code,b64){let j=null;if(code===200)try{j=JSON.parse(decode(b64))}catch(e){}
 if(kind==='t'){tBusy=0;if(j&&j.same&&trends)trends.stamp=Date.now();else if(j)try{const x=Trend.cleanTrends(j);x.stamp=Date.now();trends=x;trendErr='';oldHelper=false}catch(e){trendErr='Could not read the trends'}else if(missing(code)){oldHelper=true;trends=null}else trendErr=code===200?'Could not read the trends':why(code)}
 else if(kind==='a'){aBusy=0;if(j&&j.same&&alerts)alertErr='';else if(j)try{alerts=Trend.cleanAlerts(j);alertErr='';oldHelper=false;brief={v:alerts.v,ids:alerts.alerts.map(a=>a.id),open:alerts.alerts.filter(a=>!a.end&&a.lv!=='ok'&&a.k!=='limit')};if(tab==='act'&&settingsBeside()&&!ps)askSmart()}catch(e){alertErr='Could not read the alerts'}else if(missing(code)){oldHelper=true;alerts=null}else alertErr=code===200?'Could not read the alerts':why(code)}
 else{const then=asks.get(+n);asks.delete(+n);if(kind==='b'){if(j&&typeof j==='object')ps={...Trend.cleanSettings(j),limits:{cpuTemp:orNull(j.cpuTemp),gpuTemp:orNull(j.gpuTemp),ramPercent:orNull(j.ramPercent),diskPercent:orNull(j.diskPercent)}},psErr=ps.known?'':'old';else if(!then)psErr=missing(code)?'old':why(code)}if(then)then(code===200,code)}
 if(!touching&&(tab==='act'||tab==='dash'))render()}
/* What a tap changes shows at once. If the PC refuses, its own settings are read again. */
function setSmart(k,v){if(!ps)return;const was=ps[k];ps[k]=v;render();tellPc('b','/settings?'+(k==='amount'?'smartAmount='+v:k+'='+(v?1:0)),ok=>{if(ok){if(k==='smart')pollAct()}else{ps[k]=was;askSmart();toast('That was not saved. Try again.');render()}})}
function judge(what,id){const a=alerts&&alerts.alerts.find(x=>x.id===id);if(!a)return;const again=()=>{aBusy=0;if(alerts)alerts.v=-1;pollAct()};
 tellPc('f','/alerts?a='+what+'&id='+id,ok=>{if(!ok){toast('That was not saved. Try again.');return}const f=Trend.fewerOf(alerts,a);if(what==='fewer'){if(f)f.n=2;else alerts.fewer.push({k:a.k,i:a.i,name:a.name,n:1})}else if(what==='undo'&&f){if(f.n>1)f.n=1;else alerts.fewer=alerts.fewer.filter(x=>x!==f)}
  toast(what==='yes'?'Thanks. Alerts like this stay on.':what==='undo'?'Undone':f&&f.n>1?'You will not get this alert again.':'You will get fewer alerts like this.',what==='fewer'?()=>judge('undo',id):null);render();again()})}
/* ---------- pages inside Activity ---------- */
function openSub(s){if(!paired())return;const here=two()&&tab==='act',from=sub?sub.from:tab==='act'&&!s.out?{tab:'act',atab:home.atab,y:main.scrollTop}:s.out?null:{tab,y:main.scrollTop};sheetId=procKey=asking=null;panel(false);page=null;if(selecting)selectMode(false);sub={...s,from};tab='act';shown='';segOpen=false;chips();if(two()){$('#side').scrollTop=0;render();if(!here){main.scrollTop=0;const at=main.querySelector('.t-row.on');if(at)at.scrollIntoView({block:'nearest'})}}else{render();main.scrollTop=0}pollAct()}
const openAlert=(id,out)=>openSub({k:'alert',id,out});
function closeSub(){const f=sub&&sub.from;sub=null;shown='';if(f&&f.tab!=='act'){go(f.tab);main.scrollTop=f.y;return}home.atab=f?f.atab:'alerts';chips();render();main.scrollTop=f?f.y:0;pollAct()}
const shownAlert=()=>sub?sub.k==='alert'&&alerts&&alerts.alerts.find(a=>a.id===sub.id)||null:chosenAlert();
function subTitle(){if(sub.k==='set')return['Alert settings',''];const a=shownAlert();return a?[a.title,Trend.dayName(a.at)+', '+Trend.clock(a.at)]:['Alert','']}
const note1=(b,s)=>`<section class="t-card"><div class="t-wait"><b>${esc(b)}</b>${s?`<span>${esc(s)}</span>`:''}</div></section>`,updateCard=()=>note1('Update the PC helper','Run Install.bat from this version on the PC.');
function subView(){if(sub&&sub.k==='set')return smartSettings();if(!alerts)return `<div class="t18">${oldHelper?updateCard():note1(alertErr||'Loading…')}</div>`;const a=shownAlert();if(!a)return `<div class="t18">${note1('This alert is no longer saved.')}</div>`;sawAlerts([a.id]);return `<div class="t18">${two()?Trend.whyHead(a):''}${Trend.why(alerts,a,trends,tenv)}</div>`}
function smartSettings(){const off=down||!!error||!!keyBad,dis=off?'disabled':'',why_=off?'<p class="note">Connect to your PC to change this.</p>':'';if(psErr==='old')return `<div class="t18">${updateCard()}</div>`;if(!ps)return `<div class="t18">${note1(off?'Connect to your PC to change this.':psErr||'Reading from your PC…')}</div>`;
 const L=ps.limits,limits=[L.cpuTemp!==null?'CPU '+L.cpuTemp+' °C':'',L.gpuTemp!==null?'GPU '+L.gpuTemp+' °C':'',L.ramPercent!==null?'RAM '+L.ramPercent+'%':'',L.diskPercent!==null?'drives '+L.diskPercent+'%':''].filter(Boolean).join(', ');
 return `<div class="t18 smart-set">${why_}${Trend.settingRows(ps,alerts).map(([t,rows])=>`${t?`<div class="lab">${t}</div>`:''}<section class="card">${rows.map(([n,s,k,v])=>k==='amount'?`<div class="amount"><span>${n}<small>${esc(s)}</small></span>${smartSeg('amount',Trend.HOW,v,'How many alerts',off)}</div>`:k?`<label class="sw"><span>${n}<small>${esc(s)}</small></span><input type="checkbox" data-t="set:${k}" ${v?'checked':''} ${dis}></label>`:`<div class="sw"><span>${n}<small>${esc(s)}</small></span></div>`).join('')}</section>`).join('')}
 <section class="t-list"><button type="button" class="t-row" data-t="limits:"><span class="t-n"><b>Fixed limits</b><small>${esc(limits)}</small></span>${CHEV}</button></section>${fewerList(dis)}</div>`}
function fewerList(dis){const l=Trend.fewerRows(alerts);return l.length?`<div class="lab">Fewer of these</div><section class="t-list">${l.map(x=>`<div class="t-row still"><span class="t-n"><b>${esc(x.name)}</b><small>${esc(x.text)}</small></span><button type="button" class="plain" data-t="reset:${x.i}" aria-label="Reset ${esc(x.name)}" ${dis}>Reset</button></div>`).join('')}</section>`:''}
/* ---------- the two tabs ---------- */
// Beside each other, an alert or the settings always belong to the list of alerts, also when they were opened from Trends.
const onAlerts=()=>home.atab==='alerts'||!!(sub&&two());
function activityTabs(){const at=onAlerts()?'alerts':'trends',n=at==='alerts'?0:unseen().length;return smartSeg('atab',[['alerts','Alerts'+(n?` <span class="count" aria-label="${n} new">${n}</span>`:'')],['trends','Trends']],at,'Alerts or trends')}
function alertsTab(){if(alerts){sawAlerts(alerts.alerts.map(a=>a.id));const open_=two()&&shownAlert(),days=Trend.alertRows(alerts,fresh,open_?open_.id:0),gear='<button type="button" class="plain" data-t="settings:">Settings</button>';
  return Trend.smartOff(alerts)+(alerts.smart?Trend.learning(alerts.learn,trends?trends.today:todayKey()):'')+(alertErr?`<p class="note warn">Refresh failed · ${esc(alertErr)}</p>`:'')+(days.length?days.map(([d,html],i)=>`<div class="section-label"><h2>${esc(d)}</h2>${i?'':gear}</div><section class="t-list">${html}</section>`).join(''):`<div class="section-label"><h2>Alerts</h2>${gear}</div>${note1('Nothing to report.')}`)+'<p class="note">One problem gives one alert, and one more when it is over. Your day and other events are under Trends, Day.</p>'}
 if(!oldHelper)return note1(alertErr||'Loading…');
 const l=happenings().filter(e=>e.level);return updateCard()+`<div class="section-label"><h2>Alerts</h2></div><section class="card history-events">${l.length?l.slice(0,60).map(eventRow).join(''):'<div class="field-help">Nothing to report.</div>'}</section>`}
const todayKey=()=>{const d=new Date();return d.getFullYear()*1e4+(d.getMonth()+1)*100+d.getDate()};
function trendsTab(){const day=home.per==='day',saved=hist?'':`<div class="empty"><b>${esc(histError||'Loading history…')}</b>The helper records readings while this app is closed.</div>`,seg_=smartSeg('per',Trend.PERIODS,home.per,'Period');
 const none=trends?'':oldHelper?updateCard():note1(trendErr||'Loading trends…'),x=trends&&Trend.parts(trends,{r:home.per,m:home.tm,...tui},tenv),learn=trends&&(!alerts||alerts.smart)?Trend.learning(trends.learn,trends.today):trends?Trend.learning(trends.learn,trends.today,false):'';
 if(day&&two())return seg_+(x?learn:'')+cols((hist?dayStrip():saved)+(x?x.compare+(x.games||''):none),(hist?eventList():'')+(x?x.programs:'')+(hist?performance_():''));
 if(day)return seg_+(x?learn:'')+(hist?dayStrip()+eventList():saved)+(x?x.compare+(x.games||'')+x.programs:none)+(hist?performance_():'');
 if(two()&&x)return seg_+learn+cols(x.changed+x.compare+(x.cool||''),(x.disk||'')+(x.busy||'')+(x.games||'')+x.programs);
 return seg_+(x?learn+x.changed+x.compare+(x.cool||'')+(x.disk||'')+(x.busy||'')+(x.games||'')+x.programs:none)}
function activity(){
 if(!cfg[active].key)return noProc();if(sub&&!two())return subView();
 return `<div class="activity-page t18">${two()?'':activityTabs()}${onAlerts()?alertsTab():trendsTab()}</div>`}
/** Opens Activity: on Alerts when something there is new, else where it was. */
function goAct(at){if(at==='alerts')home.atab='alerts';else if(at==='day'){home.atab='trends';home.per='day'}else if(unseen().length)home.atab='alerts';go('act')}
const paintTrends=()=>document.querySelectorAll('#main .t-g,#side .t-g').forEach(e=>Trend.paint(e,{t:trends,alert:shownAlert()}));
/** Up to two orange smart alerts on Home. A blue one is only listed. A reading that is over its fixed limit is already in the list above them. */
function homeAlerts(iss){if(!brief)return[];const has=k=>iss.some(i=>i[3]&&i[3].startsWith(k));return brief.open.filter(a=>a.lv==='warn'&&!(a.k==='heat'&&has(a.i+':temp'))&&!(a.k==='mem'&&iss.some(i=>/memory running/i.test(i[1])))).sort((a,b)=>b.id-a.id).slice(0,2)}
document.addEventListener('change',e=>{const x=e.target.dataset.t;if(x&&x.startsWith('set:'))setSmart(x.slice(4),e.target.checked)});
document.addEventListener('click',e=>{const b=e.target.closest('[data-t]');if(!b||b.closest('nav')||b.disabled)return;const i=b.dataset.t.indexOf(':'),k=b.dataset.t.slice(0,i),v=b.dataset.t.slice(i+1);
 if(k==='atab'){if(two()){if(v==='trends')sub=null;else if(sub)sub.from=null;autoAlert=0}home.atab=v==='alerts'?v:'trends';if(v==='alerts')fresh=new Set();saveHome();render();main.scrollTop=0;pollAct()}
 else if(k==='per'||k==='trends'){home.per=v;home.atab='trends';if(sub){sub=null;shown='';main.scrollTop=0}saveHome();render();pollAct()}
 else if(k==='m'){home.tm=v;saveHome();render()}else if(k==='part'||k==='drive'){tui[k]=v;render()}
 else if(k==='alert')openAlert(+v);else if(k==='settings')openSub({k:'set'});else if(k==='amount')setSmart('amount',v);else if(k==='smart'){if(!ps)ps={...Trend.cleanSettings({}),limits:{}};alerts.smart=true;tellPc('b','/settings?smart=1',ok=>{if(!ok&&alerts)alerts.smart=false;toast(ok?'Smart alerts on':'That was not saved. Try again.');aBusy=0;render();pollAct()});render()}
 else if(k==='yes'||k==='fewer'||k==='undo')judge(k,+v);
 else if(k==='reset'){const x=Trend.fewerRows(alerts)[+v];if(x)tellPc('f','/alerts?a=reset&k='+encodeURIComponent(x.f.k)+'&i='+encodeURIComponent(x.f.i),ok=>{if(ok&&alerts){alerts.fewer=alerts.fewer.filter(f=>f!==x.f);alerts.v=-1}toast(ok?'Reset. You get these alerts again.':'That was not saved. Try again.');render();aBusy=0;pollAct()})}
 else if(k==='limits'){go('set');const c=$('#pcset');if(c)c.scrollIntoView({block:'start'})}
 else if(k==='game')editGame(v);
 else if(k==='to'){const[w,x]=v.split(':');if(w==='cool')tui.part=x;if(w==='disk')tui.drive=x;if(w==='m'){home.tm=x;saveHome()}render();const el=w==='m'?main.querySelector('.t-kps'):document.getElementById('t-'+w);if(el)el.scrollIntoView({block:'start',behavior:matchMedia('(prefers-reduced-motion:reduce)').matches?'auto':'smooth'})}});
Trend.listen(document);
/** Android calls this when a notification about an alert was tapped. */
window.onAlert=id=>{id=whole(id);if(id&&paired()&&!flow)openAlert(id,true)};
