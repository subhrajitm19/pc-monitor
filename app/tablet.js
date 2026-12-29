/* ---------- the room on the screen ---------- */
// phone: as before. tab: one column with larger text. two: a list with its detail beside it, or two columns.
// The chosen program and alert are the same values in all three, so turning the tablet only changes where they are drawn.
let room='phone',winW=0,winH=0,keys=null,layTimer=0,autoAlert=0,sideShown='',started=false;
const two=()=>room==='two',big=()=>room!=='phone';
const inSide=()=>two()&&tab==='proc'&&ptab==='programs';
const cols=(a,b)=>two()?`<div class="cols"><div>${a}</div><div>${b}</div></div>`:a+b;
const textScale=(()=>{let n=1;try{n=+Native.textScale()}catch(e){}return n>=.5&&n<=4?n:1})();
const typing=()=>!!document.activeElement&&document.activeElement.matches('input:not([type=checkbox]),select,textarea');
/** Android says how high its keyboard is, so typing never changes the layout. The page gets smaller a moment before or after that. */
window.onKeyboard=h=>{keys=Math.max(0,+h||0);clearTimeout(layTimer);layTimer=setTimeout(layout,250)};
function layout(){clearTimeout(layTimer);const w=innerWidth,shrank=keys===null&&typing()&&w===winW&&innerHeight<winH,h=shrank?winH:innerHeight+(keys||0),wide=w!==winW;winW=w;winH=h;
 const usable=(w-(w>=900?88:0))/textScale,next=h>=540&&usable>=720?'two':h>=540&&w>=600?'tab':'phone',was=room;
 if(next!==was){const y=main.scrollTop,sideY=$('#side').scrollTop,here=spotOf(document.body,document.activeElement);room=next;const c=document.documentElement.classList;c.toggle('lt-big',big());c.toggle('lt-tab',next==='tab');c.toggle('lt-two',two());
  if(!started)return;
  shown='';chips();render();if(!editing)sheet();
  // The list and what is open in it change places, and so do their scroll positions.
  if(sub&&tab==='act'){if(two()){main.scrollTop=sub.from&&sub.from.tab==='act'&&sub.from.atab==='alerts'?sub.from.y:0;$('#side').scrollTop=y}else if(was==='two'){if(sub.from&&sub.from.tab==='act'&&sub.from.atab==='alerts')sub.from.y=y;main.scrollTop=sideY}}
  else if(procKey&&tab==='proc'){if(two())$('#side').scrollTop=$('#sheet').scrollTop;else if(was==='two')$('#sheet').scrollTop=sideY}
  refocus(document.body,here)}
 else if(wide&&started&&!animating)render()}
addEventListener('resize',()=>{clearTimeout(layTimer);if(keys>0||typing())layTimer=setTimeout(layout,250);else layout()});
/** Where the focus is, so that it can be found again after a part of the page was drawn new. */
const FOCUS='button,input,select,canvas[tabindex],[role=button]',nameOf=e=>e.id||e.name||JSON.stringify([e.dataset.act,e.dataset.t,e.dataset.proc,e.dataset.h,e.dataset.id,e.dataset.v,e.dataset.p,e.dataset.d,e.dataset.exe,e.dataset.idT]);
const spotOf=(box,at)=>at&&at!==document.body&&box.contains(at)?{at,name:nameOf(at),i:[...box.querySelectorAll(FOCUS)].filter(e=>nameOf(e)===nameOf(at)).indexOf(at),spot:at._at}:null;
function refocus(box,p){if(!p||p.at.isConnected)return;const e=[...box.querySelectorAll(FOCUS)].filter(e=>nameOf(e)===p.name)[Math.max(0,p.i)];if(!e)return;if(p.spot>=0)e._at=p.spot;e.focus({preventScroll:true})}
/* ---------- the panel beside the list ---------- */
/** Is there something to show beside the list now? */
function splitUp(blocked){const on=two()&&!flow&&paired()&&(inSide()?!blocked&&!!procInfo:tab==='act'&&onAlerts()&&!!alerts&&(!blocked||!!(sub&&sub.k==='set'&&ps)));document.documentElement.classList.toggle('lt-split',on);document.documentElement.classList.toggle('lt-seg',two()&&!$('#tools').hidden&&(tab==='act'||tab==='proc'));$('#side').hidden=!on;if(!on)sideShown='';if(two()&&tab==='act'){const h=activityTabs(),e=$('#ptab');if(e._html!==h||!e.firstChild)e.innerHTML=e._html=h}}
/** Without a choice: the newest alert that is still going on, else the newest. It stays while it is read, also when a new one comes. */
function chosenAlert(){if(!two()||home.atab!=='alerts'||!alerts)return null;const l=alerts.alerts;let a=l.find(x=>x.id===autoAlert);if(!a){const s=l.slice().sort((x,y)=>y.id-x.id);a=s.find(Trend.going)||s[0]||null;autoAlert=a?a.id:0}return a}
const settingsBeside=()=>sub?sub.k==='set':two()&&home.atab==='alerts'&&!!alerts&&!alerts.alerts.length;
function rightNow(){const l=[['CPU','cpu','CPU'],['GPU','gpu','GPU'],['Memory','mem','RAM'],['Disk','io','Disk']].map(([k,of,t])=>[k,t,groups(true).filter(g=>g[of]>0).sort(by[k])[0]]).filter(x=>x[2]);
 return `<div class="detail-page"><div class="section-label"><h2>Right now</h2></div>${summaryCard()}${l.length?`<div class="section-label"><h2>Using the most</h2></div><section class="card group">${l.map(([k,t,g])=>`<div class="row most-row" data-proc="${esc(g.key)}" role="button" tabindex="0" aria-label="${t}: ${esc(nice(g.name))}, open details"><span class="what">${t}</span>${avatar(g.name)}<div class="n">${esc(nice(g.name))}</div><div class="v">${valueOf(g,k)}</div>${CHEV}</div>`).join('')}</section>`:''}</div>`}
function paintSide(){const el=$('#side');if(el.hidden)return;let html;
 if(tab==='act')html=settingsBeside()?`<div class="t18"><h2 class="side-head">Alert settings</h2>${smartSettings()}</div>`:subView();
 else{let g=procKey&&groupFor(procKey);if(procKey&&!g&&procs.length)procKey=null;html=g?`<section class="card program">${programDetail(g)}</section>`:rightNow()}
 if(html===sideShown&&el.firstChild)return;const y=el.scrollTop,at=spotOf(el,document.activeElement);el.innerHTML=sideShown=html;el.scrollTop=y;refocus(el,at)}
$('#side').addEventListener('keydown',e=>{if((e.key==='Enter'||e.key===' ')&&e.target.getAttribute('role')==='button'&&e.target.tagName!=='BUTTON'){e.preventDefault();e.target.click()}});
/* ---------- Gaming ---------- */
/** The readings grow only as far as all of them stay visible, with the line below them wherever 18 showed that too. */
function fitTiles(){if(!big()||!inGaming())return;const el=main.querySelector('.game-tiles');if(!el)return;
 const small=136,gap=10,rows=Math.ceil(el.children.length/getComputedStyle(el).gridTemplateColumns.split(' ').length),room=main.getBoundingClientRect().bottom-el.getBoundingClientRect().top-main.scrollTop-gap*(rows-1)-1,below=main.querySelector('.session'),keep=below?below.offsetHeight+12:0;
 const high=Math.max(small,Math.min(240,Math.floor((room-(room-keep>=small*rows?keep:0))/rows)));if(main.style.getPropertyValue('--tile')!==high+'px')main.style.setProperty('--tile',high+'px');el.classList.toggle('low',high<152);el.classList.toggle('tall',high>=178)}
