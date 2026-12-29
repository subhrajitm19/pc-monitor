/* Home in 17: views, Edit, pinned sensors, the Gaming view, the pages behind the cards, and games. The PC page has its own: pc-page.cjs.
   Run after generating app/assets/index.html. Requires Playwright and Chromium. No real PC is contacted. SHOTS=folder saves pictures. */
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const fixture=require('./fixture.cjs');
let failed=0;
async function check(name,fn){try{await fn();console.log('PASS',name)}catch(e){failed++;console.error('FAIL',name,'\n    '+String(e.stack).split('\n').slice(0,14).join('\n    '))}}
const shot=async(p,name)=>{if(process.env.SHOTS)await p.screenshot({path:path.join(process.env.SHOTS,name+'.png')})};
const old={mode:'lan',ts:{host:'',key:''},lan:{host:'192.168.1.10',key:'kept'},every:'1000',warn:75,hot:88,awake:true,vibrate:false,accent:'steel',design13:true,win:'120'};
/** Opens the app with what an earlier version left behind. Replies are sent by hand with feed(). */
async function app(b,{store={cfg3:old},w=412,h=892}={}){
 const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:process.env.SHOTS?2:1});p.errors=[];p.on('pageerror',e=>p.errors.push(e.message));
 // Written once from another page of the same origin: a setup script that runs at every load can find the storage empty.
 const page=f=>pathToFileURL(path.resolve(__dirname,f)).href;
 await p.goto(page('blank.html'));await p.evaluate(s=>{for(const k in s)localStorage.setItem(k,typeof s[k]==='string'?s[k]:JSON.stringify(s[k]))},store);
 await p.addInitScript(()=>{window.sent=[];window.Native={fetch(){},post:(tag,host,path)=>sent.push({tag,path}),scan(){},pair(){},identify(){},setup(){},keepAwake(){},tailscaleOn:()=>true}});
 await p.goto(page('../app/assets/index.html'));
 return p;
}
const enc=v=>Buffer.from(JSON.stringify(v)).toString('base64');
/** One set of readings. `g` is what the helper says about games; undefined is a helper older than 17. */
const feed=(p,g,change=x=>x)=>p.evaluate(([s,q])=>{onData('s:'+gen,200,s);onData('p:'+gen,200,q)},[enc(change(structuredClone(fixture.tree))),enc({...fixture.data.processes,gaming:g})]);
const off={on:false,locked:false,gpuTemp:85,cpuTemp:85,now:null,last:null},idle={...off,on:true},play={...fixture.gaming,last:null};
const act=(p,a,more='')=>p.locator(`[data-act=${a}]${more}`).first().click();
const titles=p=>p.locator('.instrument-title h2').allTextContents(),ALL=['CPU','GPU','RAM','Storage','Network','Cooling'];
const main=p=>p.locator('#main').innerText();
const saved=p=>p.evaluate(()=>JSON.parse(localStorage.getItem('home1')));
const view=p=>p.locator('.view-control [aria-pressed=true]').innerText();
const each=(node,fn)=>{fn(node);(node.Children||[]).forEach(c=>each(c,fn));return node};
const withGaming=async(b,opt)=>{const p=await app(b,opt);await feed(p,idle);return p};
const history=p=>p.evaluate(d=>onData('h:'+gen,200,d),enc({...fixture.data.history,samples:fixture.longSamples})),games=p=>p.evaluate(d=>onData('g:'+gen+':'+gSeq,200,d),enc({...fixture.data.games,...play}));
(async()=>{
 const b=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH||undefined,args:['--no-sandbox']});
 const tests=[
 ['An update keeps the order, the view and the pins, and leaves the old settings for 16.5',async()=>{
  const pins=['/gpu-amd/0/fan/0','/nvme/0/temperature/0','/gone/0/fan/9'],p=await app(b,{store:{cfg3:{...old,glance:true},pins}});await feed(p,off);
  assert.equal(await view(p),'Glance');assert.deepEqual((await saved(p)).pins.map(x=>x.id),pins);
  const text=await main(p);assert.match(text,/GPU Fan\s*1540\s*RPM/);assert.match(text,/Drive temperature\s*42\s*°C/);assert.match(text,/Not reported/);
  await act(p,'home-view','[data-view=detail]');assert.deepEqual(await titles(p),ALL);
  assert.deepEqual(await p.evaluate(()=>[JSON.parse(localStorage.getItem('pins')).length,JSON.parse(localStorage.getItem('cfg3')).glance]),[3,true]);
  await p.reload();await feed(p,off);assert.equal(await view(p),'Detail');assert.equal((await saved(p)).pins[0].name,'GPU Fan');assert.deepEqual(p.errors,[]);await shot(p,'home');
 }],
 ['Teal: new installs start with it, others are asked once and keep their colour until they say yes',async()=>{
  const n=await app(b,{store:{}});assert.equal(await n.evaluate(()=>document.body.className+home.teal),'tealfalse');
  const p=await app(b);await feed(p,off);assert.equal(await p.evaluate(()=>document.body.className),'steel');
  await act(p,'teal-no');assert.doesNotMatch(await main(p),/teal look/);await p.reload();await feed(p,off);assert.doesNotMatch(await main(p),/teal look/);assert.equal(await p.evaluate(()=>document.body.className),'steel');
  const q=await app(b);await feed(q,off);await act(q,'teal-yes');assert.equal(await q.evaluate(()=>document.body.className),'teal');assert.doesNotMatch(await main(q),/teal look/);
  await q.reload();assert.equal(await q.evaluate(()=>document.body.className),'teal');
 }],
 ['Damaged settings fall back to the normal Home',async()=>{
  for(const home1 of ['{"v":1,"views":{"detail":{"order":"x"}},"pins":[null,5,{}],"view":"zzz"}','[]','{broken','{"v":1,"views":{"detail":{"order":["ram","nope","ram"],"hidden":["nope"]}}}']){const p=await app(b,{store:{cfg3:old,home1}});await feed(p,off);assert.equal((await titles(p)).length,6,home1);assert.equal(await view(p),'Detail');assert.deepEqual(p.errors,[]);await p.close()}
 }],
 ['Edit: move and hide, Cancel drops it, Done keeps it, Reset restores it',async()=>{
  const p=await app(b);await feed(p,off);await act(p,'edit');await shot(p,'edit');
  await act(p,'move','[data-l=cards][data-i="2"][data-d="-1"]');await p.locator('[data-c=net]').uncheck();await act(p,'edit-cancel');
  assert.deepEqual((await titles(p)).slice(0,3),['CPU','GPU','RAM']);
  await act(p,'edit');await act(p,'move','[data-l=cards][data-i="2"][data-d="-1"]');await p.locator('[data-c=net]').uncheck();
  assert.equal(await p.evaluate(()=>document.activeElement.dataset.c),'net','the switch keeps the focus');
  // new readings and a lost connection while the sheet is open
  await feed(p,off);await p.evaluate(()=>{lostAt=1;onData('s:'+gen,0,'')});await feed(p,off);assert.equal(await p.locator('[data-c=net]').isChecked(),false);
  await act(p,'edit-done');assert.deepEqual(await titles(p),['CPU','RAM','GPU','Storage','Cooling']);
  assert.equal(await p.locator('.instrument.cpu').evaluate(e=>e.getBoundingClientRect().width>350),true,'CPU alone in its row is full width');
  await p.reload();await feed(p,off);assert.deepEqual((await titles(p)).slice(0,3),['CPU','RAM','GPU']);
  await act(p,'edit');await act(p,'edit-reset');await act(p,'edit-done');assert.equal((await titles(p)).length,6);
  await act(p,'edit');for(const c of await p.locator('[data-edit=card]').all())await c.uncheck();await act(p,'edit-done');assert.match(await main(p),/All cards are hidden/);assert.match(await main(p),/GAMING-PC/);
  await act(p,'edit');assert.equal(await p.evaluate(()=>onBack()),true);assert.equal(await p.evaluate(()=>editing),null);assert.deepEqual(p.errors,[]);
 }],
 ['Pins: add by search, at most 8, order, and remove',async()=>{
  const p=await app(b);await feed(p,off);await act(p,'edit');await act(p,'pick-open');await p.fill('#pick','cpu fan');await shot(p,'pick');await act(p,'pick-one');
  assert.equal(await p.evaluate(()=>home.pins.length),0,'not kept before Done');
  await act(p,'pick-open');await p.fill('#pick','vrm');await act(p,'pick-one');await act(p,'move','[data-l=pins][data-i="1"][data-d="-1"]');await act(p,'edit-done');
  assert.deepEqual(await p.locator('.pins .tile span').allTextContents(),['VRM','CPU Fan']);
  await p.evaluate(()=>{sensors.filter(s=>!pinOf(s.id)).slice(0,7).forEach(s=>togglePin(s.id))});assert.equal((await saved(p)).pins.length,8);assert.match(await p.locator('#toast').innerText(),/holds 8/);
  await act(p,'edit');assert.equal(await p.locator('[data-act=pick-open]').count(),0);await act(p,'drop');await act(p,'edit-done');assert.equal((await saved(p)).pins.length,7);
 }],
 ['Pins: found again by name when the id changes, but never guessed between two',async()=>{
  const p=await app(b,{store:{cfg3:old,pins:['/mainboard/0/fan/1']}});await feed(p,off);
  const renumber=t=>each(t,n=>{if(/^\/mainboard/.test(n.SensorId||''))n.SensorId=n.SensorId.replace('/0/','/7/')});
  await feed(p,off,renumber);assert.match(await main(p),/System Fan 1\s*820/);
  await feed(p,off,t=>each(renumber(t),n=>{if(n.Text==='System Fan 2')n.Text='System Fan 1'}));assert.match(await main(p),/System Fan 1\s*Not reported/);
  await act(p,'unpin');assert.equal((await saved(p)).pins.length,0);
  // another sensor has taken the pinned one's number
  const q=await app(b,{store:{cfg3:old,pins:['/mainboard/0/fan/1']}});await feed(q,off);
  const swap=t=>each(t,n=>{const m=/^(\/mainboard\/0\/fan\/)([12])$/.exec(n.SensorId||'');if(m)n.SensorId=m[1]+(3-m[2])});await feed(q,off,swap);assert.match(await main(q),/System Fan 1\s*820/);
 }],
 ['Games are on by default, also after an update from 17 where they were off, and nothing is sent for that',async()=>{
  const was={v:1,view:'detail',gaming:false,auto:true};
  for(const store of [{cfg3:old},{cfg3:old,home1:was}]){const p=await app(b,{store});await feed(p,play);assert.equal(await view(p),'Gaming');assert.deepEqual(await p.evaluate(()=>sent),[]);await p.close()}
  // Turned off once here or on the PC, it stays off.
  const p=await app(b);await feed(p,off);assert.deepEqual(await p.locator('.view-control button').allTextContents(),['Detail','Glance']);await p.reload();assert.deepEqual(await p.evaluate(()=>home.gaming),false);await feed(p,idle);assert.equal(await p.locator('[data-view=gaming]').count(),1);
 }],
 ['A game opens Gaming, and the earlier view returns with a summary and its graph',async()=>{
  const p=await withGaming(b);await feed(p,play);assert.equal(await view(p),'Gaming');const text=await main(p);
  assert.match(text,/Sleeping Dogs\s*Playing for 48 min on GAMING-PC/);assert.match(text,/GPU temperature\s*72\s*°C\s*Alert at 88 °C/);assert.match(text,/CPU temperature\s*64\s*°C\s*Alert at 85 °C/);assert.match(text,/Hottest GPU\s*79 °C/);assert.doesNotMatch(text,/fully used/);await shot(p,'gaming');
  const end=Math.floor(Date.now()/1000)-20;await history(p);await feed(p,{...idle,last:{exe:'SleepingDogs',name:'Sleeping Dogs',start:end-2880,end,gpuMax:79,cpuMax:71}});
  assert.equal(await view(p),'Detail');assert.match(await main(p),/Sleeping Dogs · 48 min\s*Highest GPU 79 °C · Highest CPU 71 °C/);assert.equal(await p.locator('canvas[data-run]').count(),1);await shot(p,'summary');
  await act(p,'ended');assert.doesNotMatch(await main(p),/Highest/);await act(p,'home-view','[data-view=gaming]');assert.match(await main(p),/No game running[\s\S]*Last played: Sleeping Dogs/);await shot(p,'gaming-idle');
 }],
 ['A view chosen by hand wins until the game ends, also after a reload and a lost connection',async()=>{
  const p=await withGaming(b);await feed(p,play);await act(p,'home-view','[data-view=glance]');await feed(p,play);assert.equal(await view(p),'Glance');
  await p.reload();await feed(p,play);assert.equal(await view(p),'Glance');await p.evaluate(()=>{lostAt=1;onData('s:'+gen,0,'')});await feed(p,play);assert.equal(await view(p),'Glance');
  await feed(p,idle);assert.equal(await view(p),'Glance');await feed(p,{...play,now:{...play.now,since:play.now.since+4000}});assert.equal(await view(p),'Gaming','the next game opens it again');
 }],
 ['Other tabs are not interrupted, and "Open Gaming by itself" can be off',async()=>{
  const p=await withGaming(b);await p.evaluate(()=>go('all'));await feed(p,play);assert.equal(await p.locator('#head').innerText(),'Sensors');
  const q=await withGaming(b);await q.evaluate(()=>go('set'));await q.locator('[data-act=games-auto]').click();await q.evaluate(()=>go('dash'));await feed(q,play);assert.equal(await view(q),'Detail');
 }],
 ['Temperature tiles turn amber near the level of the game and red at it, and the status agrees',async()=>{
  const p=await withGaming(b),hot=n=>t=>each(t,x=>{if(x.SensorId==='/gpu-amd/0/temperature/0')x.Value=n+' °C';if(x.Text==='GPU Hot Spot')x.Value='70 °C'});
  for(const [n,cls,msg] of [[80,'','All good'],[84,'warn','Check this'],[88,'hot','Needs attention']]){await feed(p,play,hot(n));assert.equal(await p.locator('.game-tiles strong').first().getAttribute('class'),cls);assert.match(await main(p),new RegExp(msg))}
 }],
 ['Game settings: levels are checked, sent and can be emptied; "not a game" works here and in Programs',async()=>{
  const p=await withGaming(b);await feed(p,play);await act(p,'game');await shot(p,'game-settings');assert.equal(await p.inputValue('#game_gpuTemp'),'88');
  await p.fill('#game_cpuTemp','20');await act(p,'edit-done');assert.match(await p.locator('#game_note').innerText(),/40 to 110/);
  await p.fill('#game_cpuTemp','90');await p.fill('#game_gpuTemp','');await p.fill('#game_name','Pokémon & co');await feed(p,play);await act(p,'edit-done');
  assert.equal(await p.evaluate(()=>sent.at(-1).path),'/games?a=set&exe=SleepingDogs&name=Pok%C3%A9mon%20%26%20co&gpuTemp=&cpuTemp=90');
  const reply=code=>p.evaluate(c=>onData(sent.at(-1).tag,c,btoa('{}')),code);await reply(0);assert.match(await p.locator('#game_note').innerText(),/Nothing was saved/);assert.equal(await p.inputValue('#game_name'),'Pokémon & co','kept until the PC has it');
  await act(p,'edit-done');await reply(200);assert.equal(await p.locator('#sheet.in').count(),0);await feed(p,play);
  await act(p,'game');await act(p,'notgame');assert.equal(await p.evaluate(()=>sent.at(-1).path),'/games?a=set&exe=SleepingDogs&ignore=1');
 }],
 ['Games list: groups, one switch, undo, search, and what the PC refuses goes back',async()=>{
  const p=await withGaming(b);await feed(p,play);await p.evaluate(()=>go('proc'));await act(p,'ptab','[data-v=games]');await games(p);await shot(p,'games');
  const t=await main(p);assert.match(t,/Running now\s*S\s*Sleeping Dogs\s*Playing for 48 min[\s\S]*Installed[\s\S]*Forza Horizon 5\s*Last played (?:yesterday|today)[\s\S]*Hollow Knight\s*Not played yet[\s\S]*Other programs[\s\S]*Blender\s*Running now[\s\S]*Not games[\s\S]*Wallpaper/);assert.doesNotMatch(t,/explorer|MsMpEng/i);
  const sw=x=>p.locator(`[data-act=gsw]${x}`),last=()=>p.evaluate(()=>sent.at(-1).path),reply=(c=200)=>p.evaluate(c=>onData(sent.at(-1).tag,c,btoa('{}')),c);
  await sw('[data-exe=blender]').click();assert.equal(await last(),'/games?a=set&exe=blender&ignore=0');assert.match(await p.locator('#toast').innerText(),/Blender added to Games\s*Undo/);assert.equal(await sw('[data-exe=blender]').isChecked(),true);
  // an answer that was asked for before the tap does not move the switch back
  await p.evaluate(d=>onData('g:'+gen+':'+(gSeq-1),200,d),enc({...fixture.data.games,...play}));assert.equal(await sw('[data-exe=blender]').isChecked(),true);await reply();
  await p.locator('#toast button').click();assert.equal(await last(),'/games?a=remove&exe=blender');assert.equal(await sw('[data-exe=blender]').isChecked(),false);
  await sw('[data-folder="Hollow Knight"]').click();assert.equal(await last(),'/games?a=folder&name=Hollow%20Knight&on=0');await p.locator('#toast button').click();assert.equal(await last(),'/games?a=folder&name=Hollow%20Knight&on=1');
  await sw('[data-exe=ForzaHorizon5]').click();assert.equal(await last(),'/games?a=set&exe=ForzaHorizon5&ignore=1');await reply(409);assert.match(await p.locator('#toast').innerText(),/cannot be used/);await games(p);assert.equal(await sw('[data-exe=ForzaHorizon5]').isChecked(),true,'back to what the PC has');
  await p.fill('#search','forza');assert.equal(await p.locator('.game-line').count(),1);await p.fill('#search','zzz');assert.match(await main(p),/Start it on the PC/);assert.deepEqual(p.errors,[]);
 }],
 ['A program can be marked as a game in its own sheet, but a part of Windows cannot',async()=>{
  const p=await withGaming(b);await feed(p,idle);await games(p);await p.evaluate(()=>go('proc'));await p.locator('[data-proc=gDiscord]').click();await shot(p,'program');
  assert.match(await p.locator('#sheet').innerText(),/Discord[\s\S]*Connections\s*9/);await p.locator('#sheet [data-act=gsw]').click();assert.equal(await p.evaluate(()=>sent.at(-1).path),'/games?a=set&exe=Discord&ignore=0');assert.equal(await p.locator('#sheet [data-act=gsw]').isChecked(),true);
  await p.locator('#sheet [data-verb=low]').click();assert.match(await p.evaluate(()=>sent.at(-1).path),/^\/proc\?a=low&t=2561-\d+$/);assert.equal(await p.locator('#sheet.in').count(),1,'the sheet stays open');
  for(const k of ['gMsMpEng','gexplorer']){await p.evaluate(k=>{procKey=k;sheet()},k);assert.equal(await p.locator('#sheet [data-act=gsw]').count(),0)}
 }],
 ['The question about a busy program: asked on Home, answered with one tap, and undone',async()=>{
  const ask={...idle,ask:{exe:'blender',name:'Blender'}},p=await withGaming(b);await feed(p,ask);assert.match(await main(p),/Is Blender a game\?/);await shot(p,'question');
  await act(p,'answer','[data-v="1"]');assert.equal(await p.evaluate(()=>sent.at(-1).path),'/games?a=answer&exe=blender&yes=1');await feed(p,ask);assert.doesNotMatch(await main(p),/Is Blender/,'not shown again while the PC catches up');
  await p.locator('#toast button').click();assert.equal(await p.evaluate(()=>sent.at(-1).path),'/games?a=again&exe=blender');await feed(p,ask);assert.match(await main(p),/Is Blender a game\?/);await feed(p,{...play,ask:ask.ask});assert.doesNotMatch(await main(p),/Is Blender/);
 }],
 ['Games can be switched off in Settings. A PC that turned them off, and an older PC, are explained',async()=>{
  const p=await withGaming(b);await p.evaluate(()=>go('set'));const s=p.locator('[data-act=games-set]');await s.click();assert.equal(await p.evaluate(()=>sent.at(-1).path),'/games?a=off');assert.equal(await p.evaluate(()=>home.gaming),false);
  await p.locator('#toast button').click();assert.equal(await p.evaluate(()=>sent.at(-1).path),'/games?a=on');assert.equal(await s.isChecked(),true);
  await p.evaluate(()=>{lostAt=1;onData('s:'+gen,0,'')});const n=await p.evaluate(()=>sent.length);await p.evaluate(()=>go('set'));assert.equal(await p.locator('[data-act=games-set]').isDisabled(),true,'not without the PC');assert.equal(await p.evaluate(()=>sent.length),n);
  const q=await withGaming(b);await feed(q,{...off,locked:true});await q.evaluate(()=>{ptab='games';go('proc')});assert.match(await main(q),/Turned off on the PC page/);assert.equal(await q.locator('[data-act=games-on]').count(),0);await q.evaluate(()=>go('set'));assert.match(await q.locator('#games').innerText(),/Turned off on the PC page/);
  await feed(q,off);await q.evaluate(()=>{ptab='games';go('proc')});await act(q,'games-on');assert.equal(await q.evaluate(()=>sent.at(-1).path),'/games?a=on');
  const o=await withGaming(b);await act(o,'home-view','[data-view=gaming]');await feed(o,undefined);assert.match(await main(o),/Update the PC helper to notice games/);assert.match(await main(o),/GPU temperature\s*72/);await o.evaluate(()=>{ptab='games';go('proc')});assert.match(await main(o),/Update the PC helper/);
 }],
 ['Every card opens its page, with the programs that use it, and Back returns to the same place',async()=>{
  const p=await withGaming(b,{store:{cfg3:old,home1:{v:1,v2:true,auto:false}}});await history(p);await feed(p,play);const open=async k=>{await p.locator(`#main [data-act=page][data-p=${k}]`).first().click();return main(p)};
  let t=await open('cpu');assert.equal(await p.locator('#head').innerText(),'CPU');assert.match(t,/42\s*%[\s\S]*Sleeping Dogs is using the most \(24%\)[\s\S]*Higher than usual[\s\S]*Using it now[\s\S]*Core 16[\s\S]*Voltage/);assert.equal(await p.locator('.process-list .row').count(),5);await p.locator('.process-list .row').first().click();assert.match(await p.locator('#sheet').innerText(),/Sleeping Dogs/);
  await p.evaluate(()=>onBack());await p.evaluate(()=>onBack());assert.equal(await p.evaluate(()=>page),null);
  await p.evaluate(()=>{main.scrollTop=300;document.querySelector('[data-p=gpu]').click()});t=await main(p);assert.match(t,/Hot Spot is 88 °C[\s\S]*1540 RPM/);await act(p,'p-sort','[data-v=VRAM]');assert.match(await p.locator('.process-list').innerText(),/4\.7 GB[\s\S]*Blender\s*410 MB/);await act(p,'p-metric','[data-v=temp]');assert.equal(await p.locator('canvas[data-h=gpuTemp]').count(),1);await act(p,'p-range','[data-v="86400"]');
  await act(p,'back');assert.equal(await p.evaluate(()=>main.scrollTop),300);
  t=await open('ram');assert.match(t,/Top four programs\s*8\.0 GB[\s\S]*Free\s*14\.1 GB/);assert.doesNotMatch(t,/30\.1/);await act(p,'back');
  t=await open('net');assert.match(t,/Chrome has the most open connections \(38\)/);await act(p,'back');
  t=await open('disk');assert.match(t,/32% free[\s\S]*97% life left[\s\S]*24 MB\/s|32% free/);await p.locator('.section-label [data-act=procs]').click();assert.deepEqual(await p.evaluate(()=>[tab,sort,page]),['proc','Disk',null]);assert.deepEqual(p.errors,[]);
 }],
 ['The status leads to the right page, and "Since" and New tell what happened meanwhile',async()=>{
  const now=Math.floor(Date.now()/1000),p=await withGaming(b,{store:{cfg3:old,home1:{v:1,v2:true,auto:false,act:now-3300}}});await history(p);await feed(p,play);
  assert.match(await main(p),/Since .*: 1 warning, 1 game started/);await p.locator('.tag').first().click();assert.deepEqual(await p.evaluate(()=>[page.k,page.f]),['gpu','temp']);await act(p,'back');
  await act(p,'activity');assert.equal(await p.evaluate(()=>home.atab),'alerts','a warning leads to Alerts');await p.locator('[data-t="atab:trends"]').click();await p.locator('[data-t="per:day"]').click();assert.equal(await p.locator('.new').count(),3);assert.equal(await p.locator('.hours i').count(),48);assert.match(await main(p),/Forza Horizon 5[\s\S]*2 h 24 min/);await p.locator('.event-row[data-p]').first().click();assert.equal(await p.evaluate(()=>page.k),'gpu');await act(p,'back');assert.equal(await p.evaluate(()=>tab),'act');
  await p.evaluate(()=>go('dash'));assert.doesNotMatch(await main(p),/Since/);assert.deepEqual(p.errors,[]);
 }],
 ['Saved readings are asked for once, then only what is new',async()=>{
  const p=await withGaming(b);await p.evaluate(()=>{window.asked=[];Native.fetch=(t,h,q)=>asked.push(q)});await p.evaluate(()=>{hBusy=0;hist=null;pollHist()});assert.deepEqual(await p.evaluate(()=>asked),['/history']);
  await history(p);const n=await p.evaluate(()=>hist.samples.length),t=await p.evaluate(()=>hist.samples.at(-1).t);await p.evaluate(()=>pollHist());assert.equal(await p.evaluate(()=>asked.at(-1)),'/history?since='+t);
  await p.evaluate(d=>onData('h:'+gen,200,d),enc({every:30,events:[],sessions:[],samples:[{t:t+30,cpu:5}]}));assert.deepEqual(await p.evaluate(()=>[hist.samples.length,hist.samples.at(-1).cpu,hist.samples.at(-1).gpu]),[n+1,5,null]);
  await p.evaluate(d=>onData('h:'+gen,200,d),enc({...fixture.data.history,samples:fixture.longSamples}));assert.equal(await p.evaluate(()=>new Set(hist.samples.map(s=>s.t)).size===hist.samples.length),true,'an older helper that sends all again');
 }],
 ['Every view fits small, large and sideways screens',async()=>{
  for(const [w,h] of [[320,640],[412,892],[892,412],[740,360],[1024,768]]){const p=await withGaming(b,{w,h,store:{cfg3:old,pins:['/nvme/0/temperature/0','/mainboard/0/fan/0']}});await feed(p,play);if(w===892)await shot(p,'sideways');
   await history(p);for(const k of ['cpu','gpu','ram','net','disk']){await p.evaluate(k=>openPage(k),k);assert.equal(await p.evaluate(()=>main.scrollWidth-main.clientWidth),0,`${k} page at ${w}`);await p.evaluate(()=>closePage())}
   await p.evaluate(()=>{ptab='games';go('proc')});await games(p);assert.equal(await p.evaluate(()=>main.scrollWidth-main.clientWidth),0);await p.evaluate(()=>go('dash'));
   for(const v of ['gaming','detail','glance']){await p.evaluate(v=>setView(v),v);assert.equal(await p.evaluate(()=>Math.max(0,document.documentElement.scrollWidth-innerWidth,document.querySelector('#main').scrollWidth-document.querySelector('#main').clientWidth)),0,`${v} at ${w}`);
    const cut=await p.evaluate(()=>[...document.querySelectorAll('.tile strong')].filter(e=>e.scrollWidth>e.clientWidth+1).map(e=>e.textContent));assert.deepEqual(cut,[],`${v} at ${w}`)}
   if(h<=412){await p.evaluate(()=>setView('gaming'));assert.equal(await p.locator('nav').isVisible(),false);const g=await p.evaluate(()=>{const m=document.querySelector('#main');return m.scrollHeight-m.clientHeight});assert(g<=0||h<400,'sideways needs no scrolling: '+g);await p.evaluate(()=>setView('detail'));assert.equal(await p.locator('nav').isVisible(),true)}
   await p.evaluate(()=>edit());assert.equal(await p.evaluate(()=>{const s=document.querySelector('#sheet');return s.scrollWidth-s.clientWidth}),0);assert.deepEqual(p.errors,[]);await p.close()}
 }]];
 try{const wanted=tests.filter(t=>!process.argv[2]||t[0].includes(process.argv[2]));await Promise.all([0,1,2,3].map(async n=>{for(let i=n;i<wanted.length;i+=4)await check(...wanted[i])}))}
 finally{await b.close()}
 if(failed)process.exitCode=1;
})().catch(e=>{console.error(e);process.exitCode=1});
