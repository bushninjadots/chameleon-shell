{
const $=i=>document.getElementById(i),calm=matchMedia('(prefers-reduced-motion:reduce)').matches;
// bg, dark ink, light ink, button



let met={};try{met=JSON.parse(localStorage.met||'{}')}catch{}
const LO=86,HI=109,rgb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255),mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t);
let f=88.1,vel=0,target=null,drag=null,on=false,alertOn=false,AC=null,B,fader={},bed={},an={},mic={},noise,hiss,sqg,sq,master,lastKey='';
// breaking news: everything goes quiet, he says it, and the station comes back up. A warning or a caller goes first
let desk,flash=null;const flashes=[],MAX=ST.find(s=>s.id==='max');
function cutIn(now){if(flash&&(alertOn||phone.host||flash.end&&now>flash.end)){try{flash.src&&flash.src.stop()}catch{}flash=null;master.gain.setTargetAtTime(1,now,.5);fader.flash.disconnect()}
 if(flash||!flashes.length||alertOn||phone.host||target!=null)return;const me=flash={cur:{it:flashes.shift(),t:Infinity},src:null,end:0};
 sound(me.cur.it).then(b=>{if(flash!==me)return;if(!b){me.end=1e-9;return}const s=near(),h=pull(s)>.3?s.id:'null',t=AC.currentTime+.1;if(H[h].cur){hush(h);H[h].rest=t+b.duration+3}fader.flash.disconnect();fader.flash.connect(desk);master.gain.setTargetAtTime(.13,t,.12);
  [0,7,12,12].forEach((n,i)=>{const o=AC.createOscillator(),g=gn(0,fader.flash),a=t+i*.13;o.type='triangle';o.frequency.value=392*2**(n/12);o.connect(g);g.gain.setValueAtTime(0,a);g.gain.linearRampToValueAtTime(.2,a+.01);g.gain.exponentialRampToValueAtTime(.001,a+(i===3?.7:.16));o.start(a);o.stop(a+.75)});
  me.cur.t=t+.95;me.end=t+1.25+b.duration;me.src=AC.createBufferSource();me.src.buffer=b;me.src.connect(mic.flash);me.src.start(me.cur.t)})}
const onFlash=()=>flash&&flash.end>1;
let live=false,demo=null,songs=0,folder='',records=false,log_=[],S={cpu:.08,cores:Array(8).fill(.08),temp:44,mem:.4,rx:0,tx:0,read:0,write:0};
const pull=s=>{const d=Math.abs(f-s.f);return d<.18?1:Math.max(0,1-(d-.18)/.95)};
const near=()=>ST.reduce((a,b)=>Math.abs(f-a.f)<Math.abs(f-b.f)?a:b);
// ---------- the machine: a live feed from this computer, or a pretend one when the page stands alone
async function hello(){let r;try{r=await fetch('api/hello');if(!r.ok)throw 0;r=await r.json()}catch{r=null}
 if(r&&r.live){live=true;ears=r.ears&&!!navigator.mediaDevices;songs=r.songs;folder=r.folder;log_=r.log;S=r.state;feed();if(!r.voice)$('note').textContent='The voices are not installed, so the hosts are captions only. Run the installer again to fetch them.'}
 else{demo=await(await fetch('demo.json')).json();log_=demo.log;$('note').textContent='A demo with a pretend machine. The installed radio watches your own.';setInterval(pretend,500)}
 list()}
function feed(){const e=new EventSource('api/live');e.onopen=async()=>{if($('off').hidden)return;$('off').hidden=true;try{const r=await(await fetch('api/hello')).json();log_=r.log;list()}catch{}};e.onerror=()=>{$('off').hidden=false;if(e.readyState===2)setTimeout(feed,4000)};e.addEventListener('state',m=>{S=JSON.parse(m.data);songs=S.songs});e.addEventListener('log',m=>{const it=JSON.parse(m.data),q=H[it.host];log_.unshift(it);list();if(q&&it.kind!=='hour'&&q.ready&&q.ready.it.kind==='idle')q.ready=null});e.addEventListener('flash',m=>{if(on)flashes.push(JSON.parse(m.data))});e.addEventListener('alert',m=>{const it=JSON.parse(m.data);log_.unshift(it);list();siren(it)})}
let pt=0;function pretend(){pt+=.5;const t=pt%110,c=t<26?.07:t<44?.3:t<56?.55:t<92?.94:.1,j=()=>Math.random()-.5;S.cpu+=(c+j()*.06-S.cpu)*.3;S.cores=S.cores.map((v,i)=>Math.max(.02,Math.min(1,v+(S.cpu+Math.sin(i*2.3+pt/7)*.22*(1-S.cpu)+j()*.12-v)*.4)));S.temp=Math.round(S.temp+(41+S.cpu*50-S.temp)*.08);S.rx=t>40&&t<80?2.4e7:4e4;S.write=t>30&&t<92?4e7*Math.random():1e5}
const count={};async function nextItem(h){if(live){const r=await fetch('api/next/'+h);if(!r.ok)throw 0;return r.json()}const a=demo.items[h];count[h]=(count[h]??-1)+1;return a[count[h]%a.length]}
async function sound(it){try{const r=await fetch(it.audio||`api/voice/${it.id}.wav`);if(!r.ok)return null;const c=r.headers.get('X-Cues');if(c)it.cues=c.split(',').map(Number);return await AC.decodeAudioData(await r.arrayBuffer())}catch{return null}}
// ---------- sound
async function start(){
 if(!AC){AC=new(window.AudioContext||window.webkitAudioContext)({latencyHint:'playback'});AC.resume();
  const lim=AC.createDynamicsCompressor();lim.threshold.value=-9;lim.ratio.value=8;lim.attack.value=.004;lim.release.value=.16;lim.connect(AC.destination);desk=lim;master=AC.createGain();master.connect(lim);
  B=Band(AC);const n=AC.createBuffer(1,AC.sampleRate*3,AC.sampleRate),d=n.getChannelData(0);let k=0;for(let i=0;i<d.length;i++){k=k*.72+(Math.random()*2-1)*.28;d[i]=k*1.5+(Math.random()<.0004?(Math.random()-.5)*2.4:0)}
  const nz=AC.createBufferSource();nz.buffer=hiss=n;nz.loop=true;noise=gn(0,master);nz.connect(noise);nz.start();sq=AC.createOscillator();sqg=gn(0,master);sq.connect(sqg);sq.start();
  for(const i of[...Object.keys(B.out),'alert','caller','flash']){fader[i]=AC.createGain();fader[i].gain.value=i==='alert'||i==='caller'||i==='flash'?1:0;wired[i]=0;an[i]=AC.createAnalyser();an[i].fftSize=512;an[i].smoothingTimeConstant=.55;mic[i]=chain(i,an[i]);if(B.out[i]){bed[i]=gn(1,fader[i]);B.out[i].connect(bed[i]);if(i==='engine')B.out[i].connect(an[i])}an[i].connect(i==='engine'?gn(0,fader[i]):fader[i])}
  mic.engine=chain('colonel',fader.engine,'dj');setInterval(run,40)}
 await AC.resume();on=true;$('play').textContent='Turn off'}
// a station nobody can hear is unplugged, so that its echoes and filters cost nothing. It stays in for a few seconds to let them ring out
const was=new Map(),wired={},plug=(i,v,now)=>{if(v){if(!wired[i])fader[i].connect(master);wired[i]=now+6}else if(wired[i]&&now>wired[i]){fader[i].disconnect();wired[i]=0}};
const gn=(v,to)=>{const g=AC.createGain();g.gain.value=v;g.connect(to);return g};
function chain(h,to,name){const[lo,hi,dr,vol]=LINES[h];const a=AC.createBiquadFilter(),b=AC.createBiquadFilter(),c=AC.createDynamicsCompressor(),w=AC.createWaveShaper(),v=new Float32Array(513);a.type='highpass';a.frequency.value=lo;b.type='lowpass';b.frequency.value=hi;c.threshold.value=-24;c.ratio.value=4;for(let i=0;i<513;i++)v[i]=Math.tanh((i/256-1)*dr)/Math.tanh(dr);w.curve=v;a.connect(b).connect(c).connect(w).connect(gn(vol,to));if(h==='null'){const e=AC.createDelay(1);e.delayTime.value=.23;const fb=gn(.5,e);w.connect(e);e.connect(fb);e.connect(gn(.22,to))}if(name)mic[name]=a;return a}
function stop(){hangUp();on=false;AC&&AC.suspend();tape.pause();$('play').textContent='Turn on'}
// each host prepares one line ahead, then speaks, then lets the music breathe
const H={};for(const h in GAP)H[h]={cur:null,ready:null,busy:false,rest:h==='engine'?70:0,last:null};
async function prepare(h,it){const q=H[h];q.busy=true;const turn=q.turn=(q.turn||0)+1;try{it=it||await nextItem(h);const b=await sound(it);if(q.turn===turn)q.ready={it,b}}catch{q.rest=AC.currentTime+3}finally{if(q.turn===turn)q.busy=false}}
function speak(h){const q=H[h],{it,b}=q.ready;q.ready=null;const t=AC.currentTime+.12,len=b?b.duration:it.text.split(' ').length*.36+1;q.cur={it,t,end:t+len};q.last=it;if(b){const s=AC.createBufferSource();s.buffer=b;s.connect(mic[h]);s.start(t);q.src=s;key(h,t-.09);key(h,t+len+.02)}const ad=it.kind==='advert';bed[h].gain.setTargetAtTime(ad?0:.42,t-.02,ad?.2:.12);if(!it.more)bed[h].gain.setTargetAtTime(1,t+len,.7);const[a,z]=GAP[h];q.rest=t+len+(it.more?.3:a+Math.random()*(z-a))}
function key(h,t){const s=AC.createBufferSource(),g=gn(0,mic[h]);s.buffer=hiss;s.connect(g);g.gain.setValueAtTime(.30,Math.max(AC.currentTime,t));g.gain.exponentialRampToValueAtTime(.004,Math.max(AC.currentTime,t)+.075);s.start(Math.max(AC.currentTime,t),Math.random()*2,.09)}
function hush(h){const q=H[h];try{q.src&&q.src.stop()}catch{}if(q.cur&&AC)bed[h].gain.setTargetAtTime(1,AC.currentTime,.4);q.cur=q.ready=q.src=null;q.rest=0}
const loud=()=>{const s=near(),k=pull(s),off=1-k,o={};for(const q of ST)o[q.id]=Math.pow(pull(q),1.6);o.null=Math.max(0,Math.min(1,(off-.45)/.4))*.95;return{o,off,s}};
function run(){if(!on)return;const now=AC.currentTime,{o,off,s}=loud(),a=(p,v)=>{v=alertOn?0:v;const w=was.get(p);if(w===undefined||Math.abs(w-v)>.002||w!==v&&v===0){was.set(p,v);p.setTargetAtTime(v,now,.05)}};
 for(const i in o){a(fader[i].gain,o[i]);plug(i,o[i]>.003&&!alertOn,now)}plug('alert',alertOn,now);plug('caller',!!phone.host,now);a(noise.gain,off<.02?0:.05+.24*Math.sin(Math.min(1,off*1.15)*Math.PI*.5)*(1-o.null*.62));a(sqg.gain,off>.05&&off<.75?.022:0);a(sq.frequency,300+Math.abs(f-s.f)*2100);
 B.feel(S);const heard={};for(const i in o)heard[i]=o[i]>.01&&!alertOn;if(records&&tapeOn)heard.engine=false;B.tick(heard,document.hidden?1.5:.18);
 cutIn(now);
 for(const h in H){const q=H[h];if(q.cur&&now>q.cur.end)q.cur=null;if(o[h]<.05||alertOn||flash)continue;if(phone.host===h||h==='engine'&&records)continue;if(!q.cur&&q.ready&&now>=q.rest)speak(h);if(!q.ready&&!q.busy&&(now>q.rest-14||q.cur&&q.cur.it.more))prepare(h)}
 if(records)deck(o.engine)}
// ---------- the listener's own records, on 101.3
const tape=new Audio();let tapeOn=false,tapeTurn=0,tapeId='first',tapeBusy=false,tapeNow=null,tapeNode,djSrc=null;
async function deck(v){if(v>.05&&!alertOn&&on){if(!tapeNow&&!tapeBusy){tapeBusy=true;const turn=tapeTurn,left=()=>turn!==tapeTurn;try{const r=await(await fetch('api/record/'+tapeId)).json();if(!r.track)throw 0;const b=await sound(r.link);if(left())return;tapeNow=r;tapeId=r.track.id;tape.src='api/song/'+tapeId;if(!tapeNode){tapeNode=AC.createMediaElementSource(tape);const g=gn(.5,fader.engine);tapeNode.connect(g);tapeNode.connect(an.engine)}
   if(b){const s=AC.createBufferSource();s.buffer=b;s.connect(mic.dj);djSrc=s;bed.engine.gain.setTargetAtTime(.35,AC.currentTime,.2);s.start(AC.currentTime+.4);await new Promise(d=>{s.onended=d})}if(left())return;tapeOn=true;bed.engine.gain.setTargetAtTime(1,AC.currentTime+.5,.2);await tape.play()}catch{if(!left()){tapeNow=null;tapeOn=false}await new Promise(d=>setTimeout(d,2500))}finally{tapeBusy=false}}
  else if(tapeOn&&tape.paused&&!tape.ended&&!tapeBusy)tape.play().catch(()=>{})}
 else if(tapeOn&&!tape.paused)tape.pause()}
tape.onended=tape.onerror=()=>{if(!tapeOn)return;tapeOn=false;tapeNow=null};
$('mode').onclick=()=>{if(!songs)return;records=!records;hush('engine');H.engine.rest=AC?AC.currentTime+90:90;tapeTurn++;tapeNow=null;tapeOn=false;try{djSrc&&djSrc.stop()}catch{}if(!records){tape.pause();tapeOn=false;tapeNow=null}try{localStorage.records=records?1:''}catch{}};
$('play').onclick=()=>on?stop():start().catch(e=>{console.error(e);$('play').textContent='Turn on';AC=null;$('line').textContent='The sound could not start. Close other programs using the speakers and try again.'});
// ---------- tuning
function go(x){target=Math.max(LO,Math.min(HI,x));vel=0}
const step=d=>{const s=ST.filter(q=>d>0?q.f>f+.2:q.f<f-.2);go((s.length?(d>0?s[0]:s[s.length-1]):d>0?ST[0]:ST[ST.length-1]).f)};
$('prev').onclick=()=>step(-1);$('next').onclick=()=>step(1);
const D=$('dial'),dg=D.getContext('2d');const pxm=()=>Math.max(58,Math.min(110,D.clientWidth/7));
D.onpointerdown=e=>{D.setPointerCapture(e.pointerId);drag={x:e.clientX,t:performance.now()};target=null;vel=0};
D.onpointermove=e=>{if(!drag)return;const n=performance.now(),dx=-(e.clientX-drag.x)/pxm();f=Math.max(LO,Math.min(HI,f+dx));vel=vel*.6+dx/Math.max(1,n-drag.t)*16*.4;drag={x:e.clientX,t:n}};
D.onpointerup=D.onpointercancel=()=>{if(drag&&performance.now()-drag.t>90)vel=0;drag=null};
D.addEventListener('wheel',e=>{e.preventDefault();target=null;f=Math.max(LO,Math.min(HI,f+(e.deltaY+e.deltaX)*.0025))},{passive:false});
D.onkeydown=e=>{const k={ArrowRight:.1,ArrowUp:.1,ArrowLeft:-.1,ArrowDown:-.1,PageUp:1,PageDown:-1}[e.key];if(k){e.preventDefault();target=null;f=Math.max(LO,Math.min(HI,Math.round((f+k)*10)/10))}};
function dial(){const r=Math.min(3,devicePixelRatio||1),w=D.clientWidth,h=D.clientHeight,p=pxm(),L=getComputedStyle(document.documentElement),li=L.getPropertyValue('--lite'),po=L.getPropertyValue('--pop');
 if(D.width!==(w*r|0)){D.width=w*r;D.height=h*r}dg.setTransform(r,0,0,r,0,0);dg.clearRect(0,0,w,h);dg.fillStyle=li;dg.textAlign='center';
 for(let i=Math.floor((f-w/2/p)*5);i<=(f+w/2/p)*5+1;i++){const m=i/5,x=w/2+(m-f)*p;if(m<LO-.01||m>HI+.01)continue;const M=i%5===0;const near_=Math.max(0,1-Math.abs(x-w/2)/(w*.46));dg.globalAlpha=(M?1:.6)*near_**1.3;dg.fillRect(x-(M?1.5:.75),0,M?3:1.5,M?h*.30:h*.17);if(M){dg.font="900 30px 'Stencil',sans-serif";dg.fillText(m.toFixed(0),x,h*.30+24)}}
 dg.globalAlpha=1;dg.font="700 15px 'Familjen Grotesk',sans-serif";for(const s of ST){const x=w/2+(s.f-f)*p;if(x<-80||x>w+80)continue;const tx=met[s.id]?s.short:'?',tw=dg.measureText(tx).width+18;dg.globalAlpha=Math.max(.38,1-Math.abs(x-w/2)/(w*.6));dg.fillStyle='#cdbf9f';dg.fillRect(x-tw/2,h-30,tw,24);dg.fillStyle='#14100a';dg.fillText(tx,x,h-13)}dg.globalAlpha=1;
 dg.fillStyle='#e8301c';dg.fillRect(w/2-2.5,0,5,h-34)}
// ---------- the press
const C=$('print'),gl=C.getContext('webgl',{alpha:false,antialias:false,preserveDrawingBuffer:true}),plate=document.createElement('canvas');plate.width=plate.height=640;const pg=plate.getContext('2d',{willReadFrequently:false});let U;
if(gl){const sh=(t,s)=>{const o=gl.createShader(t);gl.shaderSource(o,s);gl.compileShader(o);if(!gl.getShaderParameter(o,gl.COMPILE_STATUS))console.error(gl.getShaderInfoLog(o));return o},pr=gl.createProgram();
 gl.attachShader(pr,sh(gl.VERTEX_SHADER,'attribute vec2 a;void main(){gl_Position=vec4(a,0.,1.);}'));
 gl.attachShader(pr,sh(gl.FRAGMENT_SHADER,`precision highp float;uniform sampler2D s;uniform vec2 res;uniform vec4 box;uniform vec3 bg,pop,lite;uniform float glow;uniform float off,t,cell;uniform vec4 calm;
 float h(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
 float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
 vec2 P(vec2 p,float k){vec2 u=(p-box.xy)/box.z;float y=floor(p.y/(cell*2.6));float r=h(vec2(y,floor(t*11.)));u.x+=off*(.55*(r-.5)*step(.42,r)+.10*sin(p.y*.02+t*5.))+k;return u;}
 vec3 S(vec2 u){vec2 q=step(vec2(0.),u)*step(u,vec2(1.));return texture2D(s,clamp(u,0.,1.)).rgb*q.x*q.y;}
 float dots(vec2 p,float a,float v){mat2 m=mat2(cos(a),sin(a),-sin(a),cos(a));vec2 q=m*p/cell;vec2 c=fract(q)-.5;float r=length(c);float e=.75/cell*1.4;float big=sqrt(clamp(v,0.,1.))*.74;return v<.02?0.:v>.985?1.:1.-smoothstep(big-e,big+e,r);}
 void main(){vec2 p=vec2(gl_FragCoord.x,res.y-gl_FragCoord.y);float mis=.0045+off*.05;
 vec3 e=S(P(p,mis));float g=h(floor(p/(cell*.42))+floor(t*18.)*7.),sn=step(1.-off*.24,g);
 float quiet=smoothstep(calm.x-2.,calm.x+cell*3.,p.x)*smoothstep(calm.y-cell*3.,calm.y+cell*3.,p.y);sn*=(1.-quiet)*smoothstep(calm.z*.75,calm.z*1.15,p.y);e*=1.-quiet;
 // one bulb on a wire, swinging
 vec2 u=(p-box.xy)/box.z;float top=smoothstep(calm.z*.55,calm.z*1.7,p.y);vec2 lp=vec2(.5+.27*sin(t*.55),(calm.z*1.25-box.y)/box.z+.02*cos(t*1.1));float d=length((u-lp)*vec2(1.,.86));
 float pool=clamp(1.22-d*1.02,0.,1.);pool*=pool*(3.-2.*pool);float side=.5+.5*clamp((lp.x-u.x)*-1.6+.55,0.,1.);
 float body=clamp((e.x+e.y)*1.7,0.,1.);
 // brick
 vec2 k=u*vec2(8.,19.);k.x+=.5*mod(floor(k.y),2.);vec2 kf=fract(k);float br=smoothstep(.0,.05,kf.x)*smoothstep(1.,.95,kf.x)*smoothstep(.0,.13,kf.y)*smoothstep(1.,.87,kf.y);
 float wall=br*(.26+.34*h(floor(k)))*(.55+.7*n(u*34.))*pool*.78*(.12+.88*top);wall*=1.-quiet*.93;
 float face=pow(e.y*(1.-e.x*.72),1.25)*(.10+1.02*pool*pool)*(.45+.55*side)*(.72+.42*n(u*21.+7.));
 float v=(mix(wall,face,body)+e.z*.5*(.3+pool)*(1.-quiet))*glow;
 // the second light catches one edge of everything
 vec3 e2=S(P(p,mis+.012+off*.02));float bx=clamp((e2.x+e2.y)*1.7,0.,1.);float rim=clamp(body-bx,0.,1.)*(1.-quiet)*(.35+.65*glow);
 float bulb=smoothstep(.022,.016,length((u-lp)*vec2(1.,.78)));float wire=step(abs(u.x-lp.x-(lp.y-u.y)*.12*sin(t*.55)),.0028)*step(u.y,lp.y);
 float dt=dots(p,.26,v);vec3 c=mix(bg,lite,dt);c=mix(c,pop,dots(p,1.05,rim*.95)*(1.-dt));c=mix(c,lite*.5,wire);c=mix(c,mix(lite,vec3(1.),.6),bulb*glow);
 c=mix(c,lite*(.25+.75*h(floor(p/(cell*.42))+3.)),sn*.62*(.35+.65*glow));c+=(n(p*.9)-.5)*.03;gl_FragColor=vec4(c,1.);}`));
 gl.linkProgram(pr);gl.useProgram(pr);gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer());gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),gl.STATIC_DRAW);gl.enableVertexAttribArray(0);gl.bindAttribLocation(pr,0,'a');gl.vertexAttribPointer(gl.getAttribLocation(pr,'a'),2,gl.FLOAT,false,0,0);
 gl.bindTexture(gl.TEXTURE_2D,gl.createTexture());for(const k of[gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T])gl.texParameteri(gl.TEXTURE_2D,k,gl.CLAMP_TO_EDGE);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);
 U=n=>gl.getUniformLocation(pr,n);U=Object.fromEntries('res box bg pop lite off t cell calm glow'.split(' ').map(n=>[n,U(n)]))}
let mouth=0,bins=[];const fd=new Uint8Array(256);
function level(i){const n=12,g=S.cores.length/n;if(bins.length!==n)bins=Array(n).fill(0);for(let q=0;q<n;q++){let v=0,c=0;for(let j=Math.floor(q*g);j<Math.max(Math.floor(q*g)+1,Math.floor((q+1)*g));j++){v+=S.cores[j]||0;c++}bins[q]+=(v/c-bins[q])*.12}
 if(onFlash())i='flash';if(!on||alertOn||!an[i]||i!=='engine'&&i!=='flash'&&H[i].cur&&H[i].cur.it.kind==='advert')return 0;an[i].getByteFrequencyData(fd);let v=0;if(i==='engine'){for(let q=1;q<5;q++)v+=fd[q];v/=4*255}else{for(let q=5;q<26;q++)v+=fd[q];v=Math.max(0,v/(21*255)-.30)*2.1}return Math.min(1,v)}
// ---------- one frame
let sat='',odd=false,prev=0,glow=0,box=null,lastTint='',lastFace='',lastNeedle='',inked=0;document.fonts.ready.then(()=>inked=1);document.fonts.addEventListener('loadingdone',()=>inked++);addEventListener('resize',()=>box=null);const T0=performance.now();
function frame(now){requestAnimationFrame(frame);if(document.hidden||now-prev<(drag||target!=null||Math.abs(vel)>.02?15:on?document.hasFocus()?39:80:document.hasFocus()?80:240))return;     // a radio is mostly in the background, so it draws less there
 prev=now;const t=(now-T0)/1000;
 if(target!=null){f+=(target-f)*.13;if(Math.abs(target-f)<.004){f=target;target=null}}
 else if(!drag){f=Math.max(LO,Math.min(HI,f+vel));vel*=.93;const s=near(),d=s.f-f;if(Math.abs(d)<.5&&Math.abs(vel)<.02)f+=d*.12}
 const s=near(),k=pull(s),off=1-k,who=onFlash()?MAX:k>.30?s:NUL,cm=Math.min(1,k*1.25);
 const col=[0,1,2,3,4].map(i=>mix(rgb(NUL.c[i]),rgb(s.c[i]),cm)),css=c=>`rgb(${c.map(v=>Math.round(v*255))})`,rs=document.documentElement.style;
 const paint=col.map(css),tint=paint.join();if(tint!==lastTint){lastTint=tint;box=null;['--bg','--ink','--lite','--pop','--text'].forEach((n,i)=>rs.setProperty(n,paint[i]))}
 const lv=level(who.id);mouth+=(lv-mouth)*.45;const lit=on&&!alertOn?(calm?1:.94+.10*mouth-(Math.sin(t*1.7)*Math.sin(t*3.1)>.93?.45*Math.random():0)):.30;glow+=(lit-glow)*(lit>glow?.16:.3);if(on&&k>.95&&!met[s.id]){met[s.id]=1;try{localStorage.met=JSON.stringify(met)}catch{}}
 const face=f.toFixed(1)+who.name;if(face!==lastFace){lastFace=face;box=null;$('freq').textContent=f.toFixed(1);$('name').textContent=who.name;D.setAttribute('aria-valuenow',f.toFixed(1));D.setAttribute('aria-valuetext',f.toFixed(1)+', '+who.name)}
 talk(who);const needle=[f.toFixed(3),tint,D.clientWidth,D.clientHeight,Object.keys(met).length,inked].join();if(needle!==lastNeedle){lastNeedle=needle;dial()}
 if(gl){const cw=C.clientWidth,ch=C.clientHeight,r=Math.min(2,devicePixelRatio||1,Math.max(1,Math.sqrt(1.8e6/(cw*ch)))),W=cw*r|0,H=ch*r|0;if(C.width!==W||C.height!==H){C.width=W;C.height=H;gl.viewport(0,0,W,H)}
  if(mouth>.03||who.id!==sat||(odd=!odd)){sat=who.id;pg.setTransform(.64,0,0,.64,0,0);pg.fillStyle='#000';pg.fillRect(0,0,1000,1000);HOSTS[who.id](pg,calm?1:t,mouth,bins);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,plate)}      // a silent face moves little, so it is redrawn half as often
  if(!box||now-box.at>1000)box={at:now,b:$('stage').getBoundingClientRect(),w:$('who').getBoundingClientRect()};const b=box.b,wide=innerWidth>=900,sz=wide?Math.min(b.width*1.02,b.height*1.12):Math.min(b.height*1.22,b.width*1.12),x=b.left+(b.width-sz)/2,y=wide?b.bottom-sz:b.bottom-sz*.86;
  gl.uniform2f(U.res,W,H);gl.uniform4f(U.box,x*r,y*r,sz*r,0);gl.uniform3fv(U.bg,col[0]);gl.uniform3fv(U.pop,col[3]);gl.uniform1f(U.glow,glow);gl.uniform3fv(U.lite,col[2]);gl.uniform1f(U.off,who===NUL?.30:Math.min(1,off*.9));{const w=box.w;gl.uniform4f(U.calm,wide?(w.left-20)*r:-99,(wide?w.top:w.top+4)*r,(wide?64:54)*r,0)}gl.uniform1f(U.t,calm?1:t);gl.uniform1f(U.cell,(wide?6.4:4.7)*r);gl.drawArrays(gl.TRIANGLES,0,3)}}
const mb=v=>v>=1e6?(v/1e6).toFixed(v<1e7?1:0)+' MB/s':Math.round(v/1e3)+' KB/s';
function said(q){const it=q.cur?q.cur.it:q.last,at=q.cur?AC.currentTime-q.cur.t:1e9,c=it.cues,t=it.parts&&c&&c.length===it.parts.length?it.parts[Math.max(0,c.filter(v=>v<=at+.05).length-1)][1]:it.text;return[t.replace(/\.? ?\.\.\. ?/g,'… '),it.kind==='advert'?it.fact:`${it.at}  ${it.fact}`]}
function talk(w){let a='Turn it on. Keep it down.',b='';const M=$('mode');M.hidden=!(w.id==='engine'&&live);if(!M.hidden)M.textContent=!songs?`No songs found in ${folder}`:records?'Let the machine play':`Play my own records (${songs})`;
 if(on&&onFlash())[a,b]=said(flash);else if(on){if(w.id==='engine'){b=`cpu ${Math.round(S.cpu*100)}%${S.temp!=null?`, ${S.temp}°C`:''}, network ${mb(S.rx+S.tx)}`;
   if(records&&tapeOn){a=tapeNow.track.title+(tapeNow.track.artist?', by '+tapeNow.track.artist:'')}else if(records&&tapeNow)a=tapeNow.link.text;
   else if(H.engine.cur)[a,b]=said(H.engine);else a=B.rising?'Something big just started. Hold on to a wall.':CELLAR[B.level]}
  else{const q=H[w.id],music=w.id in TUNES,it=q.cur?q.cur.it:music||phone.host===w.id?null:q.last;if(music&&!it&&phone.host!==w.id){const n=Math.floor(Date.now()/9e4)+w.f*10|0,[x,y]=TUNES[w.id];a=`${x[n%x.length]} ${y[(n*7+3)%y.length]}`;b=`played by your processor, cpu ${Math.round(S.cpu*100)}%`}else{if(it)[a,b]=said(q);else{a=w.id==='null'?'…':phone.host===w.id?'':w.id==='max'?'He is still reading ahead.':'Wait for the knock.';b=''}}}}
 const k=a+b;if(k!==lastKey){lastKey=k;box=null;$('line').textContent=a;$('fact').textContent=b}}
// ---------- log and interruption
function list(){const row=(at,text,sub,fn)=>{const b=document.createElement('button'),t=document.createElement('time'),q=document.createElement('span'),i=document.createElement('i');t.textContent=at;q.textContent=text.replace(/\.? ?\.\.\. ?/g,'… ');i.textContent=sub;b.append(t,q,i);b.onclick=fn;return b};
 const day=new Date().toDateString(),rows=log_.slice(0,80).map(l=>row(l.at,l.text,(l.ts&&new Date(l.ts*1000).toDateString()!==day?new Date(l.ts*1000).toLocaleDateString([],{weekday:'long'})+', ':'')+((ST.find(s=>s.id===l.host)||{}).f||{null:'static',alert:'emergency'}[l.host])+', '+l.fact,async()=>{log(false);if(l.host==='alert')return siren(l);go(l.host==='null'?91.4:ST.find(s=>s.id===l.host).f);if(!on)await start();hush(l.host);prepare(l.host,l)}));
 if(!rows.length){const p=document.createElement('p');p.textContent='Nothing written down yet. Start a build, open a program or pull a plug, and it will be.';rows.push(p)}
 rows.push(row('test','Hear an emergency broadcast','only a test',async()=>{log(false);siren(live?await(await fetch('api/test-alert')).json():demo.alert)}));$('list').replaceChildren(...rows)}
// what the music stations claim to be playing

function wheel(v){if(v){const s=near(),here=pull(s)>.3?s.id:'';$('found').replaceChildren(...ST.map(s=>{const b=document.createElement('button'),n=document.createElement('b'),d=document.createElement('span'),t=document.createElement('strong'),i=document.createElement('i');b.style.setProperty('--c',s.c[2]);b.classList.toggle('now',s.id===here);n.textContent=s.f.toFixed(1);t.textContent=met[s.id]?s.name:'Something is there';i.textContent=KIND[s.id];d.append(t,i);b.append(n,d);b.onclick=()=>{wheel(false);go(s.f);if(!on)start()};return b}))}$('wheel').classList.toggle('on',v);$('wheel').inert=!v;(v?$('shutdial'):$('opendial')).focus()}
$('opendial').onclick=()=>wheel(true);$('shutdial').onclick=()=>wheel(false);
// ---------- phoning in
const phone={host:null,note:'',turn:0};
const tell=t=>{phone.note=t;$('talkto').textContent=t};let ears=false,rec=null,wantRec=false,callerSrc=null;
$('call').onclick=async()=>{if(!on)await start();let s=near(),h=pull(s)>.3?s.id:'null';if(h==='engine'){h='colonel';go(88.1)}phone.host=h;hush(h);H[h].last=null;$('line2').classList.add('on');$('hold').hidden=$('typed').hidden=!live;$('hold').hidden=$('hold').hidden||!ears;
 const qs=live?ASKS:demo.calls.filter(c=>c.host===h).map(c=>c.q);$('asks').replaceChildren(...qs.map(q=>{const b=document.createElement('button');b.type='button';b.textContent=q;b.onclick=()=>ask(q);return b}));
 tell(live?`You're through to ${WHOM[h]}. Ask anything.`:`You're through to ${WHOM[h]}. Pick a question.`);(ears&&live?$('hold'):live?$('q'):$('asks').firstChild||$('hang')).focus()};
function hangUp(){if(!phone.host)return;const h=phone.host;phone.turn++;phone.host=null;wantRec=false;if(rec&&rec.state==='recording')rec.stop();$('line2').classList.remove('on');if(AC&&H[h])H[h].rest=Math.max(H[h].rest,AC.currentTime+2);$('call').focus()}
$('hang').onclick=hangUp;$('typed').onsubmit=e=>{e.preventDefault();const q=$('q').value.trim();if(q){$('q').value='';$('q').blur();ask(q)}};
async function ask(q){const h=phone.host,turn=++phone.turn,gone=()=>turn!==phone.turn||phone.host!==h;hush(h);H[h].last=null;tell(`You: ${q}`);const w=WHOM[h],slow=setTimeout(()=>{if(!gone())tell(`${w[0].toUpperCase()+w.slice(1)} is thinking it over.`)},4500);try{let it;if(live){const r=await fetch('api/call/'+h,{method:'POST',body:JSON.stringify({q})});if(!r.ok)throw 0;it=await r.json()}else it=demo.calls.find(c=>c.host===h&&c.q===q).item;if(gone())return;const b=await sound(it);if(gone())return;H[h].ready={it,b};speak(h);tell(`You: ${q}`)}catch{if(!gone())tell('The line went dead. Try again.')}finally{clearTimeout(slow)}}
async function listen(){if(rec||!phone.host)return;wantRec=true;let st;try{st=await navigator.mediaDevices.getUserMedia({audio:{channelCount:1,echoCancellation:true,noiseSuppression:true}})}catch{wantRec=false;return tell('No microphone. Allow it in the browser, or type your question.')}
 const bye=()=>st.getTracks().forEach(t=>t.stop());if(!wantRec||!phone.host){bye();return tell('Hold the button while you talk.')}const bits=[],t0=performance.now(),h=phone.host;hush(h);rec=new MediaRecorder(st);rec.ondataavailable=e=>bits.push(e.data);
 rec.onstop=async()=>{bye();rec=null;$('hold').classList.remove('rec');$('hold').textContent='Hold to talk';for(const i in bed)bed[i].gain.setTargetAtTime(1,AC.currentTime,.3);if(phone.host!==h)return;if(performance.now()-t0<500)return tell('Hold the button while you talk.');const turn=++phone.turn;tell('Putting you on air.');
  try{const a=await AC.decodeAudioData(await new Blob(bits).arrayBuffer());callerSrc=AC.createBufferSource();callerSrc.buffer=a;callerSrc.connect(mic.caller);callerSrc.start();const o=new OfflineAudioContext(1,Math.ceil(Math.min(38,a.duration)*16000),16000),s=o.createBufferSource();s.buffer=a;s.connect(o.destination);s.start();const x=(await o.startRendering()).getChannelData(0),pcm=new Int16Array(x.length);for(let i=0;i<x.length;i++)pcm[i]=Math.max(-1,Math.min(1,x[i]))*32767;
   const r=await fetch('api/hear',{method:'POST',body:pcm.buffer});if(!r.ok)throw 0;const{text}=await r.json();if(turn!==phone.turn||phone.host!==h)return;if(!text)return tell("Didn't catch that. Hold the button and try again.");ask(text)}catch(e){console.warn(e);if(turn===phone.turn)tell('The line went dead. Try again, or type it.')}};
 rec.start();$('hold').classList.add('rec');$('hold').textContent='On air';tell('Talk now. Let go when you are done.');for(const i in bed)bed[i].gain.setTargetAtTime(.12,AC.currentTime,.05);setTimeout(()=>rec&&rec.state==='recording'&&letGo(),36000)}
function letGo(){wantRec=false;if(rec&&rec.state==='recording')rec.stop()}
$('hold').onpointerdown=e=>{$('hold').setPointerCapture(e.pointerId);listen()};$('hold').onpointerup=$('hold').onpointercancel=letGo;$('hold').oncontextmenu=e=>e.preventDefault();$('hold').onclick=e=>{if(e.detail===0)rec?letGo():listen()};     // from the keyboard: press once to start, again to stop
function log(v){$('log').classList.toggle('on',v);$('log').inert=!v;(v?$('shutlog'):$('openlog')).focus()}
$('openlog').onclick=()=>log(true);$('shutlog').onclick=()=>log(false);
let alarm=null,alarmSrc=null;
async function siren(it){alarm=it;alertOn=true;$('ah').textContent=it.title;$('am').textContent=it.more;$('alert').classList.add('on');requestAnimationFrame(burst);$('ok').focus();try{alarmSrc&&alarmSrc.stop()}catch{}if(!on){if(it.kind!=='test'&&!it.audio)return;await start()}     // a radio that is off stays off: the warning is shown, not shouted

 const b=await sound(it);if(!alertOn||alarm!==it)return;const t=AC.currentTime+.05;for(let i=0;i<3;i++)for(const h of[853,960]){const o=AC.createOscillator(),g=gn(0,master);o.frequency.value=h;o.connect(g);g.gain.setValueAtTime(0,t+i*.45);g.gain.linearRampToValueAtTime(.13,t+i*.45+.005);g.gain.setValueAtTime(.13,t+i*.45+.3);g.gain.linearRampToValueAtTime(0,t+i*.45+.32);o.start(t+i*.45);o.stop(t+i*.45+.33)}
 if(b){alarmSrc=AC.createBufferSource();alarmSrc.buffer=b;alarmSrc.connect(mic.alert);alarmSrc.start(t+1.5)}}
function burst(now){if(!alertOn)return;const c=$('burst'),g=c.getContext('2d'),r=Math.min(2,devicePixelRatio||1),w=c.clientWidth,h=c.clientHeight;if(c.width!==(w*r|0)){c.width=w*r;c.height=h*r}g.setTransform(r,0,0,r,0,0);g.clearRect(0,0,w,h);
 const wide=w>=900,st=wide?13:9,k=calm?.6:now/1500,L=wide?[[w*.60,h*.30,'#ff1f2e',k],[w*.88,h*.30,'#2b5bff',k+Math.PI]]:[[w*.24,h*.22,'#ff1f2e',k],[w*.76,h*.22,'#2b5bff',k+Math.PI]],R=wide?w*.5:h*.44;
 for(const[cx,cy,col,a]of L){g.fillStyle=col;for(let y=st/2;y<h;y+=st)for(let x=(Math.round(y/st)%2)*st/2;x<w;x+=st){const dx=x-cx,dy=y-cy,d=Math.hypot(dx,dy);if(d>R)continue;const b=Math.max(0,Math.cos(Math.atan2(dy,dx)-a)),e=1-d/R,brick=(Math.floor(y/(st*4))%2?(x/st+5)%10:(x/st)%10)<1||y%(st*4)<st?.45:1,q=(b**2.4*e*1.1*brick+Math.max(0,1-d/(st*4)))*st*.6;if(q>.7){g.beginPath();g.arc(x,y,Math.min(q,st*.62),0,6.3);g.fill()}}}
 requestAnimationFrame(burst)}
$('ok').onclick=()=>{alertOn=false;$('alert').classList.remove('on');try{alarmSrc&&alarmSrc.stop()}catch{}$('play').focus()};$('again').onclick=()=>siren(alarm);
addEventListener('keydown',e=>{if(e.key==='Escape'){alertOn?$('ok').click():phone.host?hangUp():$('wheel').classList.contains('on')?wheel(false):$('log').classList.contains('on')&&log(false)}});
try{records=!!localStorage.records}catch{}
hello();requestAnimationFrame(frame);
}
