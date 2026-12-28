// What both players share: the page (radio.js) and the one without a page (player/player.mjs).
// colours: wall, shadow, light, second light, words
const ST=[
 {id:'dub',f:91.4,name:'Slow Leak, with Mama Cache',short:'Slow Leak',c:['#040a0a','#020505','#43b8a6','#e39a2d','#d3e8e2']},
 {id:'colonel',f:88.1,name:'The back room, with Colonel Panic',short:'Panic',c:['#0b0805','#060403','#f2b45c','#d9381e','#f0dfc2']},
 {id:'gail',f:94.7,name:'On lookout, Gail Force',short:'Force',c:['#060a08','#030504','#b7cfa0','#d98a1e','#dde5cf']},
 {id:'max',f:96.4,name:'Breaking Change, with Max Buffer',short:'Breaking',c:['#0b0708','#050303','#f0c9a0','#e23b2e','#f4e6d6']},
 {id:'hop',f:98.0,name:'Big Endian Radio, with Stack Smash',short:'Big Endian',c:['#0b0a04','#050502','#ecd04a','#e2571e','#f2ead0']},
 {id:'engine',f:101.3,name:'The cellar. The machine is playing',short:'Cellar',c:['#0d0405','#060202','#f0382b','#e8d3b8','#f3d8cd']},
 {id:'talk',f:104.4,name:'Dead Letter Office, with Doctor Deadlock',short:'Dead Letter',c:['#07090d','#030406','#b3c9e6','#d9453a','#dfe7f1']},
 {id:'synth',f:107.5,name:'The Night Bus, with Vera Volt',short:'Night Bus',c:['#0b050a','#050205','#e45c9c','#4aa3c9','#f3dbe6']}].sort((a,b)=>a.f-b.f);
const KIND={colonel:'News from the back room',gail:'Heat, traffic and lookouts',dub:'Slow dub',hop:'Beats and boasting',engine:'Jungle, played by your processor',talk:'Programs phone in with problems',synth:'Synths for driving at night',max:'The news you follow, told by a talker'};
const NUL={id:'null',name:'Dead air. Someone is here',c:['#080909','#040404','#aeb4b2','#6f7a80','#d5d9d7']};
const TUNES={dub:[['Garbage Collector','Page Fault','Slow Leak','Low Tide in','Dangling','Mother of All'],['Dub','Riddim','Memory','the Heap','Version','at Half Speed']],hop:[['Pointer to','Most Significant','Overflow','Root Access','Two Cores and','No Bounds'],['Nothing','Bite','(Clean Edit)','Money','a Dream','Checking']],synth:[['Last Bus to','Headlights on','Tail Latency','Goodnight,','Rain Over','Idle'],['Localhost','Standby','Forever','Port Eighty','the Data Centre','Hearts']]};
const GAP={colonel:[4,9],gail:[1.5,4],null:[6,13],dub:[22,42],hop:[18,34],synth:[24,44],talk:[1,2.6],max:[3,7],engine:[170,260]};      // seconds of music between two things said
// a host's microphone: low cut, high cut, dirt, volume
const LINES={colonel:[130,4300,2.3,.56],gail:[240,4600,2.7,.52],null:[420,3000,2.6,.34],alert:[260,4200,2.6,.62],engine:[130,5200,2,.56],dub:[100,6800,1.6,.52],hop:[120,7200,2,.55],talk:[110,6200,1.8,.56],synth:[100,6800,1.5,.5],max:[105,7000,1.7,.56],caller:[380,2900,3,.4],flash:[150,6500,2,.62]};
const WHOM={colonel:'the Colonel',gail:'Gail',null:'whoever is out there',dub:'Mama Cache',hop:'Stack Smash',talk:'Doctor Deadlock',synth:'Vera Volt',max:'Max Buffer'};
const ASKS=['Why is my computer slow?','What happened today?','What is using my memory?','Who are you, really?'];
const CELLAR=['Nobody working. Just the hum, and a click when the disk moves.','A few hands in. The tune is read off the processor cores.','They are working. Dust is coming off the ceiling.','Flat out. Every core is down here.'];
