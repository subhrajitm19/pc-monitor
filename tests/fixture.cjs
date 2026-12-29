/* Synthetic demo data only. No real PC is contacted. */
const now=Math.floor(Date.now()/1000);
const clamp=(n,a,b)=>Math.round(Math.min(b,Math.max(a,n)));
// What version 17.5 also saves: hot spot, power, VRAM, network and drive speeds (KB/s).
const more=(s,i)=>Object.assign(s,{hot:s.gpuTemp+(s.gpuTemp>60?15:6),cpuPow:+(20+s.cpu*.65).toFixed(1),gpuPow:+(14+s.gpu*.84).toFixed(1),vram:Math.round(1500+s.gpu*46),down:Math.round(900+800*Math.abs(Math.sin(i/9)*Math.cos(i/4))*3),up:Math.round(180+300*Math.abs(Math.sin(i/7))),rd:Math.round(3000+20000*Math.abs(Math.sin(i/11)*Math.cos(i/5))),wr:Math.round(800+2400*Math.abs(Math.sin(i/6)))});
const samples=Array.from({length:120},(_,i)=>{
 const play=i>49, jitter=Math.sin(i*1.9)*5+Math.cos(i*.77)*3;
 return {t:now-(119-i)*30,cpu:clamp((play?37:17)+10*Math.sin(i/5)+jitter,4,89),gpu:clamp((play?82:20)+12*Math.sin(i/7)+jitter*1.5,4,99),ram:clamp((play?56:42)+2*Math.sin(i/10),35,65),cpuTemp:clamp((play?64:43)+3*Math.sin(i/8)+jitter/4,35,77),gpuTemp:clamp((play?72:40)+4*Math.sin(i/12)+jitter/4,35,79)};
});
samples.forEach((s,i)=>more(s,i));
Object.assign(samples.at(-1),{cpu:42,gpu:96,ram:56,cpuTemp:64,gpuTemp:72,hot:88,cpuPow:47.5,gpuPow:95,vram:5970,down:3482,up:470});
// The 23 hours before that: a game yesterday evening, the PC off for three hours at night.
const day=[];for(let i=2760;i>120;i--){const h=i/120;if(h>12&&h<15)continue;const play=h>19&&h<21.4,j=Math.sin(i*.37)*3+Math.cos(i*.11)*2;day.push(more({t:now-i*30,cpu:clamp((play?41:12)+j,2,95),gpu:clamp((play?88:6)+j,1,99),ram:clamp((play?53:38)+j/3,30,70),cpuTemp:clamp((play?66:43)+j/2,35,80),gpuTemp:clamp((play?73:40)+j/2,35,80)},i))}
const longSamples=[...day,...samples];
const leaf=(base,type,i,name,value,min=value,max=value)=>({Text:name,Type:type,SensorId:base+'/'+type.toLowerCase()+'/'+i,Value:value,Min:min,Max:max,Children:[]});
const dev=(name,base,groups)=>({Text:name,Children:Object.entries(groups).map(([type,rows])=>({Text:type,Children:rows.map((row,i)=>leaf(base,type,i,...row))}))});
const tree={Text:'Sensor',Children:[{Text:'GAMING-PC',Children:[
 dev('AMD Ryzen 7 5700X3D','/amdcpu/0',{Load:[['CPU Total','42.0 %','12.4 %','86.8 %'],['CPU Core Max','72.0 %'],...Array.from({length:16},(_,i)=>['CPU Core #'+(i+1),[40,71,32,56,23,48,65,36,22,46,57,39,18,54,29,61][i]+' %'])],Temperature:[['Core (Tctl/Tdie)','64.0 °C','40.0 °C','77.0 °C'],['CPU CCD1 (Tdie)','61.0 °C']],Power:[['CPU Package','47.5 W']],Clock:[['Core #1','4050 MHz'],...Array.from({length:7},(_,i)=>['Core #'+(i+2),[4025,4000,3850,3925,4050,3900,3925][i]+' MHz']),['Core #2 (Effective)','4900 MHz'],['Bus Speed','100 MHz']],Voltage:[['CPU Core','1.120 V']]}),
 dev('AMD Radeon RX 6600','/gpu-amd/0',{Load:[['GPU Core','96.0 %','9.0 %','100.0 %']],Temperature:[['GPU Core','72.0 °C','39.0 °C','79.0 °C'],['GPU Hot Spot','88.0 °C','46.0 °C','96.0 °C']],SmallData:[['GPU Memory Used','5970 MB'],['GPU Memory Total','8192 MB'],['GPU Memory Free','2222 MB']],Power:[['GPU Package','95.0 W']],Clock:[['GPU Core','2410 MHz'],['GPU Memory','1750 MHz']],Fan:[['GPU Fan','1540 RPM']],Voltage:[['GPU Core','1.080 V']]}),
 dev('32 GB DDR4','/ram',{Load:[['Memory','56.0 %']],Data:[['Memory Used','17.9 GB'],['Memory Available','14.1 GB']]}),
 dev('Virtual Memory','/vram',{Load:[['Memory','81.0 %']],Data:[['Memory Used','30.1 GB'],['Memory Available','7.0 GB']]}),
 dev('NVMe SSD · 1 TB','/nvme/0',{Load:[['Used Space','68.0 %']],Temperature:[['Temperature','42.0 °C']],Throughput:[['Read Rate','24.0 MB/s'],['Write Rate','2.5 MB/s']],Level:[['Life Remaining','97 %']]}),
 dev('SATA HDD · 1 TB','/hdd/0',{Load:[['Used Space','57.3 %'],['Total Activity','4.2 %']],Temperature:[['Temperature','35.0 °C']],Throughput:[['Read Rate','1.1 MB/s'],['Write Rate','600 KB/s']]}),
 dev('SATA SSD · 500 GB','/ssd/0',{Load:[['Used Space','48.0 %']],Temperature:[['Temperature','34.0 °C']],Level:[['Life Remaining','96 %']]}),
 dev('Motherboard','/mainboard/0',{Temperature:[['System','35.0 °C'],['VRM','48.0 °C']],Fan:[['CPU Fan','1280 RPM'],['System Fan 1','820 RPM'],['System Fan 2','770 RPM']],Voltage:[['+12V','12.096 V']]}),
 dev('Tailscale','/nic/1',{Throughput:[['Download Speed','0.0 KB/s'],['Upload Speed','0.0 KB/s']],Data:[['Data Downloaded','90.0 GB']]}),
 dev('Realtek Gaming 2.5GbE','/nic/0',{Throughput:[['Download Speed','3.4 MB/s'],['Upload Speed','470 KB/s']],Data:[['Data Downloaded','13.2 GB'],['Data Uploaded','1.8 GB']]})
]}]};
const proc=(pid,name,cpu,mem,gpu=0,vram=0)=>({pid,name,cpu,mem:Math.round(mem*1024**2),gpu,vram:vram*1024**2,io:Math.round(mem*140),threads:24,start:(now-3600)*1000,ppid:0,parent:'',file:'',up:3600,low:false,watched:false,paused:false,self:false,conn:0,win:/^(explorer|MsMpEng)$/.test(name)});
const processes=[proc(2328,'SleepingDogs',24,4080,86,4820),proc(4232,'chrome',4,1536,3,270),proc(5144,'chrome',2,770,0),proc(2561,'Discord',1,810),proc(4132,'explorer',0.3,240),proc(501,'Steam',0.6,310),proc(4041,'RadeonSoftware',1.2,290),proc(996,'MsMpEng',1.8,221),proc(444,'sunshine',4,130,7),proc(488,'powershell',0.2,92),proc(6120,'blender',.4,960,0,410)];
processes.forEach(p=>{p.conn={chrome:19,SleepingDogs:6,Steam:12,Discord:9,sunshine:3}[p.name]||0});
const settings={notify:true,allowEnd:true,allowPower:true,gpuTemp:85,cpuTemp:85,ramPercent:92,diskPercent:92,digestHour:21};
const events=[{t:now-4130,level:'ok',text:'Android phone connected through Home Wi-Fi'},{t:now-1510,level:'warn',text:'GPU Hot Spot reached 88 C'},{t:now-330,level:'ok',text:'7z has finished'}];
const gaming={on:true,locked:false,gpuTemp:85,cpuTemp:85,ask:null,now:{exe:'SleepingDogs',name:'Sleeping Dogs',since:now-2880,secs:2880,gpuMax:79,cpuMax:71,gpuTemp:88,cpuTemp:null},last:{exe:'ForzaHorizon5',name:'Forza Horizon 5',start:now-77040,end:now-68400,gpuMax:81,cpuMax:74}};
const games=[{exe:'SleepingDogs',name:'Sleeping Dogs',gpuTemp:88,cpuTemp:null,ignore:false,last:now},{exe:'ForzaHorizon5',name:'Forza Horizon 5',gpuTemp:null,cpuTemp:null,ignore:false,last:now-68400},{exe:'wallpaper',name:'Wallpaper',gpuTemp:null,cpuTemp:null,ignore:true,last:0}];
const sessions=[gaming.last],installed=[{name:'Hollow Knight',skip:false},{name:'The Witcher 3',skip:false}];
const data={sensors:tree,processes:{host:'GAMING-PC',uptime:65532,os:'Windows 11 Pro',processes,power:null},history:{every:30,alerts:false,samples,events,sessions},games:{...gaming,games,installed},settings};
const state={system:{os:'Windows 11 Pro',cpu:'AMD Ryzen 7 5700X3D',gpu:'AMD Radeon RX 6600',memory:32*1024**3,ram:'DDR4',boot:now-65532},drives:[{name:'C:',label:'NVMe SSD',disk:'NVMe SSD · 1 TB',total:1000*1024**3,free:320*1024**3},{name:'D:',label:'Storage',disk:'SATA HDD · 1 TB',total:1000*1024**3,free:427*1024**3},{name:'E:',label:'Games',disk:'SATA SSD · 500 GB',total:500*1024**3,free:260*1024**3}],now:{cpu:42,cpuTemp:64,gpu:96,gpuTemp:72,ram:56,disk:68,hot:88,cpuPow:47.5,gpuPow:95,vram:5970,down:3482,up:470,rd:25702,wr:3160},up:65532,health:[{name:'Sensor readings',ok:true},{name:'Processor temperature',ok:true},{name:'Home network marked Private',ok:true},{name:'Firewall allows your phone',ok:true}],pc:'GAMING-PC',lan:['192.168.1.10'],ts:'100.64.0.10',asking:'',phones:[{id:'a1',name:'Android phone',via:'Home Wi-Fi',ip:'192.168.1.11',ago:2}],settings,events,pairLeft:0,gaming:{...gaming,games,installed}};
module.exports={gaming,games,now,tree,processes,settings,events,samples,longSamples,sessions,data,state};
