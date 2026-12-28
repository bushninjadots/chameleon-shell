// The hosts, drawn as printing separations: red channel = dark ink, green = light ink. The press (radio.js) turns them into halftone.
const T=(i,l=0)=>`rgb(${i},${l},0)`;
const HOSTS=(()=>{
 const el=(g,x,y,a,b,r=0,s=0,e=6.3)=>{g.beginPath();g.ellipse(x,y,a,b,r,s,e);g.fill()};
 const P=(g,s)=>{g.fill(new Path2D(s))};
 const G=(g,x0,y0,x1,y1,...st)=>{const q=g.createLinearGradient(x0,y0,x1,y1);st.forEach(([p,c])=>q.addColorStop(p,c));return q};
 const R=(g,x,y,r0,r1,...st)=>{const q=g.createRadialGradient(x,y,r0,x,y,r1);st.forEach(([p,c])=>q.addColorStop(p,c));return q};
 const calmSpin=t=>t*1.9%6.283;
 const mic=(g,x,y,s,r=0)=>{g.save();g.translate(x,y);g.rotate(r);g.scale(s,s);g.fillStyle=T(255);g.fillRect(-13,120,26,420);g.beginPath();g.roundRect(-98,-150,196,292,96);g.fill();
  g.fillStyle=G(g,-80,0,80,0,[0,T(150,255)],[.35,T(0,255)],[1,T(215,120)]);g.beginPath();g.roundRect(-82,-134,164,260,80);g.fill();g.fillStyle=T(255);for(let i=-4;i<5;i++)g.fillRect(-82,i*27-8,164,9);g.fillRect(-98,-14,196,30);g.fillStyle=T(0,255);g.fillRect(-60,-6,120,13);g.restore()};
 return{
 max(g,t,m,b){g.save();g.translate(0,Math.sin(t*1.6)*4);
  // masts with a lamp on each tip
  for(let i=-6;i<7;i++){const x=500+i*31,h=250-Math.abs(i)*21+(i*7%3)*22,q=i*15;g.fillStyle=G(g,x-16,0,x+20,0,[0,T(90,255)],[.5,T(190,220)],[1,T(255)]);P(g,`M${x-19} 330L${x+q-5} ${330-h}L${x+q+5} ${330-h}L${x+19} 330Z`);if(i%3===0){g.fillStyle=T(0,255);el(g,x+q,326-h,9+m*4,9+m*4)}}
  // shoulders, and the two feelers that hold the microphone
  g.fillStyle=G(g,120,800,880,1000,[0,T(120,255)],[.5,T(225,190)],[1,T(255)]);P(g,'M40 1100C80 900 260 850 400 800L600 800C740 850 920 900 960 1100Z');
  for(const s of[-1,1]){g.strokeStyle=T(255);g.lineWidth=74;g.lineCap='round';g.beginPath();g.moveTo(500+s*240,585);g.bezierCurveTo(500+s*420,570,500+s*430,900,500+s*170,880);g.stroke();g.strokeStyle=T(70,255);g.lineWidth=46;g.setLineDash([26,12]);g.lineCap='butt';g.stroke();g.setLineDash([])}
  // skull
  g.fillStyle=R(g,440,470,50,360,[0,T(0,255)],[.6,T(50,255)],[1,T(205,220)]);P(g,`M300 380C300 270 700 270 700 380C720 500 690 600 664 ${720+m*40}C620 ${830+m*60} 380 ${830+m*60} 336 ${720+m*40}C310 600 280 500 300 380Z`);
  g.strokeStyle=T(200,150);g.lineWidth=6;for(const d of['M360 330L420 400L400 450','M640 320L590 390L620 440','M330 600L380 640','M680 590L630 650','M500 300L488 350'])g.stroke(new Path2D(d));
  // four pits, two of them awake
  g.fillStyle=T(255);for(const s of[-1,1]){el(g,500+s*92,515,66,40,s*.12);el(g,500+s*84,420,36,24,s*.2)}g.fillStyle=T(0,255);for(const s of[-1,1]){el(g,500+s*92+Math.sin(t*.6)*9,515,13,13);el(g,500+s*84,420,6,6)}
  g.fillStyle=T(255);P(g,'M500 560L466 628L500 612L534 628Z');
  // the jaw
  const o=22+m*92;g.fillStyle=T(255);g.beginPath();g.roundRect(384,672,232,o,20);g.fill();g.fillStyle=T(0,255);for(let i=0;i<11;i++){const x=392+i*20;P(g,`M${x} 670L${x+9} ${686+o*.22}L${x+18} 670Z`);P(g,`M${x} ${674+o}L${x+9} ${658+o*.78}L${x+18} ${674+o}Z`)}
  g.restore()},
 colonel(g,t,m,b){const by=Math.sin(t*.9)*5;g.save();g.translate(0,by);
  // coat
  g.fillStyle=G(g,150,760,850,1000,[0,T(150,0)],[.5,T(255)],[1,T(255)]);P(g,'M60 1100C70 880 190 800 360 770L640 770C820 800 930 880 940 1100Z');
  g.fillStyle=T(0,255);for(const s of[-1,1]){g.save();g.translate(500+s*318,850);g.rotate(s*.22);g.beginPath();g.roundRect(-100,-30,200,46,20);g.fill();for(let i=0;i<9;i++)g.fillRect(-96+i*22,8,11,44);g.restore()}
  g.fillStyle=T(40,255);P(g,'M400 760L500 905L600 760L640 800L520 985L480 985L360 800Z');g.fillStyle=T(255);P(g,'M478 890L522 890L545 1050L455 1050Z');
  // neck, head
  g.fillStyle=G(g,380,700,620,800,[0,T(110,255)],[1,T(235,180)]);g.fillRect(396,680,208,120);
  g.fillStyle=R(g,430,470,60,330,[0,T(0,255)],[.62,T(28,255)],[1,T(190,235)]);P(g,'M292 380C286 520 280 600 318 676C360 752 430 780 500 780C570 780 640 752 682 676C720 600 714 520 708 380Z');
  for(const s of[-1,1]){g.fillStyle=G(g,500+s*200,470,500+s*262,560,[0,T(20,255)],[1,T(170,235)]);el(g,500+s*222,505,34,58,s*.15);}
  // eyes: heavy lids, heavier bags
  const bl=(t%5.3)<.14?1:0;
  for(const s of[-1,1]){const x=500+s*98;g.fillStyle=T(120,255);el(g,x,498,62,34);g.fillStyle=T(0,255);el(g,x,474,54,32);g.fillStyle=T(255);el(g,x+Math.sin(t*.37)*13,480,18,20);g.fillStyle=T(70,255);g.beginPath();g.ellipse(x,470,60,38,0,Math.PI,6.2832);g.lineTo(x+60,470+4+bl*28);g.lineTo(x-60,470+4+bl*28);g.fill();g.fillStyle=T(255);g.fillRect(x-60,470+bl*28,120,8);
   g.strokeStyle=T(200,200);g.lineWidth=7;g.beginPath();g.arc(x,488,58,.35,2.8);g.stroke();g.beginPath();g.arc(x,498,66,.6,2.5);g.stroke();
   g.fillStyle=T(255);g.save();g.translate(x,418+s*0-m*8);g.rotate(s*-.16);P(g,'M-76 12C-50 -26 40 -30 78 -4C60 26 -40 22 -76 12Z');g.restore()}
  // nose
  g.fillStyle=R(g,482,560,10,82,[0,T(0,255)],[.6,T(60,255)],[1,T(190,230)]);P(g,'M470 470C466 520 432 560 436 594C442 634 558 634 564 594C568 560 534 520 530 470Z');
  // mouth under a very large moustache
  g.fillStyle=T(255);el(g,500,694,64,10+m*46);g.fillStyle=T(0,255);if(m>.25)g.fillRect(462,684,76,10);
  g.fillStyle=G(g,300,600,700,740,[0,T(255)],[.42,T(255)],[.5,T(150,120)],[.58,T(255)],[1,T(255)]);g.save();g.translate(500,640-m*9);P(g,'M0 -26C-60 -62 -128 -34 -178 8C-212 36 -250 26 -262 -4C-280 74 -190 96 -118 74C-62 58 -22 44 0 26C22 44 62 58 118 74C190 96 280 74 262 -4C250 26 212 36 178 8C128 -34 60 -62 0 -26Z');g.restore();
  // the peak keeps his eyes in the dark
  g.save();g.globalCompositeOperation='multiply';g.fillStyle=G(g,0,380,0,640,[0,'rgb(255,70,0)'],[.45,'rgb(255,125,0)'],[1,'rgb(255,255,0)']);P(g,'M284 372L716 372L716 640L284 640Z');g.restore();
  // cap with a popcorn kernel for a badge
  g.fillStyle=G(g,250,150,760,330,[0,T(120,0)],[.35,T(255)],[1,T(255)]);P(g,'M250 330C170 250 210 130 330 118C420 60 590 60 680 118C800 130 838 250 750 330Z');
  g.fillStyle=T(0,255);P(g,'M262 296C420 264 580 264 738 296L738 344C580 312 420 312 262 344Z');g.fillStyle=T(255);P(g,'M262 344C420 308 580 308 738 344C770 384 700 408 640 396C540 380 460 380 360 396C300 408 230 384 262 344Z');g.fillStyle=T(150,150);P(g,'M330 366C440 342 560 342 640 362C560 356 440 356 330 378Z');
  g.fillStyle=T(0,255);for(const[x,y,r]of[[500,196,38],[468,220,30],[532,222,31],[486,166,26],[520,170,27]])el(g,x,y,r,r);g.fillStyle=T(230);el(g,500,214,10,15);
  // headphones
  g.strokeStyle=T(255);g.lineWidth=26;g.beginPath();g.moveTo(246,470);g.bezierCurveTo(150,60,850,60,754,470);g.stroke();g.strokeStyle=T(90,255);g.lineWidth=7;g.beginPath();g.moveTo(246,470);g.bezierCurveTo(150,60,850,60,754,470);g.stroke();
  for(const s of[-1,1]){g.fillStyle=T(255);g.beginPath();g.roundRect(500+s*262-46,430,92,168,40);g.fill();g.fillStyle=T(100,255);g.beginPath();g.roundRect(500+s*276-20,462,40,104,18);g.fill()}
  // a cigarette he isn't allowed down here
  g.save();g.translate(556,702+m*16);g.rotate(.3);g.fillStyle=T(20,235);g.beginPath();g.roundRect(0,-9,120,18,6);g.fill();g.fillStyle=T(150,120);g.fillRect(0,-9,34,18);g.fillStyle=T(0,255);el(g,122,0,9+3*Math.sin(t*2.3),10);g.restore();
  g.lineCap='round';g.globalCompositeOperation='lighter';for(let i=0;i<26;i++){const q=(i/26+t*.06)%1;g.fillStyle=`rgb(0,0,${70*(1-q)|0})`;el(g,672+Math.sin(q*7+t*.7)*(14+60*q)+q*70,738-q*560,8+q*34,10+q*30)}g.globalCompositeOperation='source-over';
  g.restore();mic(g,690,900,.98,.16)},
 gail(g,t,m,b){const w=k=>Math.sin(t*2.1+k)*18,by=Math.sin(t*2.2)*7;
  // umbrella blown inside out
  g.save();g.translate(800,330);g.rotate(.5+Math.sin(t*1.7)*.07);g.strokeStyle=T(255);g.lineWidth=15;g.beginPath();g.moveTo(0,20);g.lineTo(0,470);g.stroke();
  for(let i=0;i<6;i++){const a=-250+i*83.3,c=a+83.3;g.fillStyle=i%2?T(255):T(20,255);P(g,`M0 30L${a} ${-170+Math.abs(a+40)*-.12}Q${(a+c)/2} ${-105-Math.abs(a+40)*.1} ${c} ${-170+Math.abs(c-40)*-.12}Z`)}g.restore();
  // rain
  g.strokeStyle=T(210,0);g.lineWidth=8;for(let i=0;i<20;i++){const x=(i*173+t*900)%1250-120,y=(i*311+t*460)%1080-40;g.beginPath();g.moveTo(x,y);g.lineTo(x+70,y+34);g.stroke()}
  g.save();g.translate(0,by);
  // hair behind, streaming to the right
  g.fillStyle=G(g,250,200,950,500,[0,T(255)],[.6,T(255)],[1,T(150)]);P(g,`M300 560C180 340 250 130 470 120C640 100 700 190 ${880+w(0)} ${150+w(1)}C780 240 800 262 ${960+w(1.2)} ${270+w(2)}C830 320 822 350 ${950+w(2)} ${410+w(3)}C800 430 770 470 ${860+w(3)} ${560+w(4)}C760 560 720 610 700 690L330 690Z`);
  // raincoat
  g.fillStyle=G(g,200,800,800,1000,[0,T(0,255)],[.55,T(40,255)],[1,T(170,220)]);P(g,'M120 1100C130 900 230 830 380 790L620 790C780 830 880 900 890 1100Z');g.fillStyle=T(255);g.fillRect(494,860,12,240);for(let i=0;i<3;i++)el(g,540,900+i*62,14,14);
  g.fillStyle=T(120,255);g.fillRect(420,700,160,110);g.fillStyle=T(255);P(g,'M340 800C380 770 420 760 430 750C450 830 480 850 500 866C520 850 556 830 574 750C590 764 630 772 664 800L600 920L500 868L404 920Z');
  // face
  g.save();g.translate(500,520);g.rotate(-.08+Math.sin(t*1.1)*.025);
  g.fillStyle=R(g,-60,-60,60,320,[0,T(0,255)],[.65,T(18,255)],[1,T(170,230)]);P(g,'M-196 -170C-210 0 -190 130 -110 206C-50 258 50 258 110 206C190 130 210 0 196 -170C150 -290 -150 -290 -196 -170Z');
  g.fillStyle=T(120,190);el(g,-122,58,40,26);el(g,126,58,40,26);
  // big round glasses
  for(const s of[-1,1]){g.fillStyle=T(255);el(g,s*88,-32,80,80);const u=((t*.17+.2)%1.6-.3)*220-110;g.save();g.beginPath();g.arc(s*88,-32,74,0,6.3);g.clip();g.fillStyle=T(0,255);g.beginPath();g.moveTo(s*88+u,-120);g.lineTo(s*88+u+44,-120);g.lineTo(s*88+u-20,60);g.lineTo(s*88+u-64,60);g.fill();g.fillStyle=T(0,190);el(g,s*88-26,-58,15,10,-.6);g.restore();g.strokeStyle=T(255);g.lineWidth=17;g.beginPath();g.arc(s*88,-32,80,0,6.3);g.stroke();g.lineWidth=15;g.lineWidth=20;g.beginPath();g.moveTo(s*34,-122-m*10);g.lineTo(s*142,-150-m*16+(s>0?-14:10));g.stroke()}
  g.lineWidth=15;g.beginPath();g.arc(0,-36,14,3.3,6.1);g.stroke();g.lineWidth=11;g.beginPath();g.moveTo(-4,20);g.quadraticCurveTo(26,62,-10,64);g.stroke();
  // enormous grin
  const o=34+m*72;g.fillStyle=T(255);P(g,`M-104 98C-50 118 60 118 112 92C112 ${120+o} 54 ${150+o} 4 ${150+o}C-54 ${150+o} -100 ${126+o} -104 98Z`);g.fillStyle=T(0,255);P(g,'M-92 106C-46 122 58 122 100 101C98 120 92 132 84 138C40 150 -36 150 -76 140C-84 130 -90 118 -92 106Z');g.strokeStyle=T(200,80);g.lineWidth=5;for(let i=-3;i<4;i++){g.beginPath();g.moveTo(4+i*26,108);g.lineTo(4+i*24,146);g.stroke()}g.fillStyle=T(190,60);g.fillRect(33,112,21,32);g.fillStyle=T(130,60);el(g,4,140+o*.86,40,10+m*16);
  g.restore();
  // hood up
  g.fillStyle=G(g,230,200,800,700,[0,T(120,235)],[.35,T(200,120)],[1,T(255,30)]);g.fill(new Path2D('M196 860C150 620 170 250 330 130C450 50 640 60 730 170C850 320 850 640 812 860L690 800C730 640 740 420 650 300C580 220 420 220 350 310C270 430 290 660 330 800Z'),'evenodd');
  g.strokeStyle=T(255);g.lineWidth=9;g.stroke(new Path2D('M330 800C290 660 270 430 350 310C420 220 580 220 650 300C740 420 730 640 690 800'));
  g.fillStyle=T(0,255);g.strokeStyle=T(0,255);g.lineWidth=13;g.beginPath();g.arc(326+w(1)*.5,706,34,0,6.3);g.stroke();
  g.restore();mic(g,300,890,.82,-.24)},
 engine(g,t,m,b){// a stolen sound system, stacked in a cellar
  const box=(x,y,w,h)=>{g.fillStyle=G(g,x,y,x+w,y,[0,T(150,120)],[.5,T(230,36)],[1,T(255,10)]);g.fillRect(x,y,w,h);g.strokeStyle=T(255);g.lineWidth=10;g.strokeRect(x,y,w,h);g.fillStyle=T(0,220);for(const[p,q]of[[x+22,y+22],[x+w-22,y+22],[x+22,y+h-22],[x+w-22,y+h-22]])el(g,p,q,7,7)};
  const cone=(x,y,r,v)=>{g.fillStyle=T(255);el(g,x,y,r*1.14,r*1.14);g.fillStyle=T(60,235);el(g,x,y,r*1.04,r*1.04);g.fillStyle=T(255);el(g,x,y,r*.96,r*.96);g.save();g.translate(x,y);g.scale(1+v*.09,1+v*.09);g.fillStyle=R(g,-r*.3,-r*.35,r*.1,r,[0,T(60,170)],[.55,T(170,60)],[1,T(255,6)]);el(g,0,0,r*.88,r*.88);g.strokeStyle=T(90,150);g.lineWidth=4;for(const k of[.5,.63,.76]){g.beginPath();g.arc(0,0,r*k,0,6.3);g.stroke()}g.fillStyle=R(g,-r*.12,-r*.14,2,r*.4,[0,T(0,255)],[.6,T(60,220)],[1,T(220,90)]);el(g,0,0,r*.34,r*.34);g.restore()};
  box(60,470,430,540);box(510,470,430,540);box(150,70,330,390);box(520,150,300,310);
  cone(275,740,168,m);cone(725,740,168,m*.92);cone(315,300,112,m*.7);cone(670,320,92,m*.6);g.fillStyle=T(255);g.fillRect(190,104,250,50);g.fillStyle=T(0,200);for(let i=0;i<7;i++)g.fillRect(200+i*34,112,16,34);
  // one lamp per core, on the amplifier
  g.fillStyle=T(255);g.fillRect(540,176,260,38);b.forEach((v,i)=>{g.fillStyle=T(0,40+215*Math.min(1,v*1.2));g.fillRect(548+i*20.6,184,14,22)});
  // cables nobody has labelled
  g.lineCap='round';for(let i=0;i<5;i++){const x=90+i*190,s=Math.sin(t*.8+i)*8;for(const[c,w]of[[T(255),20],[T(120,150),5]]){g.strokeStyle=c;g.lineWidth=w;g.beginPath();g.moveTo(x,-20);g.bezierCurveTo(x+40+s,260,x-150+s,500,x+(i%2?130:-60),1020);g.stroke()}}},
 dub(g,t,m,b){// Mama Cache: a headwrap, a record, all the time in the world
  g.save();g.translate(Math.sin(t*.6)*10,Math.sin(t*1.2)*5);
  g.fillStyle=G(g,120,760,880,1000,[0,T(60,235)],[.5,T(150,120)],[1,T(255,10)]);P(g,'M70 1100C80 900 210 830 390 790L610 790C790 830 920 900 930 1100Z');
  g.fillStyle=T(255);for(let i=0;i<7;i++){const x=300+i*66,y=850+Math.sin(i/6*3.14)*62;el(g,x,y,25,25);g.fillStyle=T(0,230);el(g,x-6,y-7,9,9);g.fillStyle=T(255)}
  g.fillStyle=G(g,400,680,600,800,[0,T(70,220)],[1,T(235,110)]);g.fillRect(412,680,176,130);
  g.fillStyle=R(g,440,480,50,310,[0,T(20,235)],[.6,T(60,215)],[1,T(210,130)]);P(g,'M308 420C300 560 330 660 400 726C460 780 540 780 600 726C670 660 700 560 692 420Z');
  // wrap
  g.fillStyle=G(g,230,100,780,420,[0,T(40,255)],[.5,T(130,150)],[1,T(255,10)]);P(g,'M282 440C230 300 250 170 380 110C430 40 600 30 660 110C780 170 780 310 718 440C600 372 400 372 282 440Z');g.strokeStyle=T(255);g.lineWidth=11;for(const d of['M290 420C360 270 470 180 640 150','M330 398C420 290 560 230 730 260','M300 330C330 230 390 150 470 90','M430 376C520 320 640 300 740 340'])g.stroke(new Path2D(d));
  g.fillStyle=T(50,240);el(g,610,110,86,54,-.5);g.fillStyle=T(255);el(g,600,120,40,18,-.5);g.stroke(new Path2D('M540 150C560 60 680 30 700 90C700 140 610 160 540 150Z'));
  // heavy eyelids
  for(const s of[-1,1]){const x=500+s*88;g.fillStyle=T(0,255);el(g,x,508,50,20);g.fillStyle=T(255);el(g,x+Math.sin(t*.4)*9,506,17,17);g.fillStyle=T(120,170);g.beginPath();g.ellipse(x,494,56,30,0,3.14,6.2832);g.lineTo(x+56,506);g.lineTo(x-56,506);g.fill();g.strokeStyle=T(255);g.lineWidth=9;g.beginPath();g.moveTo(x-58,506);g.quadraticCurveTo(x,518,x+58,506);g.stroke();g.lineWidth=12;g.beginPath();g.arc(x,520,96,3.95,5.45);g.stroke();
   g.lineWidth=9;g.strokeStyle=T(0,255);g.beginPath();g.arc(500+s*214,650,42+4*Math.sin(t*1.6),0,6.3);g.stroke()}
  g.fillStyle=T(190,130);P(g,'M470 520C462 580 440 600 458 618C480 634 520 634 542 618C560 600 538 580 530 520L518 520C520 580 516 596 500 598C484 596 480 580 482 520Z');
  g.fillStyle=T(255);P(g,`M424 668C460 646 480 652 500 660C520 652 540 646 576 668C550 ${694+m*60} 450 ${694+m*60} 424 668Z`);if(m>.15){g.fillStyle=T(0,240);g.fillRect(456,664,88,9)}g.restore();
  // the record
  g.save();g.translate(800,860);g.fillStyle=T(255);el(g,0,0,190,190);g.rotate(calmSpin(t));g.strokeStyle=T(120,110);g.lineWidth=5;for(const r of[90,115,140,165]){g.beginPath();g.arc(0,0,r,.2,1.5);g.stroke();g.beginPath();g.arc(0,0,r,3.4,4.6);g.stroke()}g.fillStyle=T(0,255);el(g,0,0,62,62);g.fillStyle=T(255);el(g,0,0,10,10);g.fillRect(-40,-34,60,8);g.fillRect(-34,24,44,8);g.restore()},
 hop(g,t,m,b){// Stack Smash: flat brim, gold RAM on a chain
  const nod=Math.abs(Math.sin(t*2.3))*14;g.fillStyle=G(g,120,760,900,1000,[0,T(110,170)],[.4,T(220,50)],[1,T(255,5)]);P(g,'M40 1100C50 880 190 810 370 770L630 770C810 810 950 880 960 1100Z');g.strokeStyle=T(0,220);g.lineWidth=8;g.stroke(new Path2D('M430 800L410 1000M570 800L590 1000'));
  g.strokeStyle=T(255);g.lineWidth=30;g.stroke(new Path2D('M350 780C370 950 450 960 500 960C550 960 630 950 650 780'));g.setLineDash([17,8]);g.strokeStyle=T(0,255);g.lineWidth=17;g.stroke(new Path2D('M350 780C370 950 450 960 500 960C550 960 630 950 650 780'));g.setLineDash([]);
  g.save();g.translate(500,960);g.rotate(Math.sin(t*2.3)*.06);g.fillStyle=T(255);g.fillRect(-142,-12,284,104);g.fillStyle=T(20,255);g.fillRect(-132,-2,264,84);g.fillStyle=T(255);for(let i=0;i<4;i++)g.fillRect(-116+i*62,10,46,38);for(let i=0;i<16;i++)g.fillRect(-126+i*16,64,8,18);g.restore();
  g.save();g.translate(0,nod);g.fillStyle=G(g,390,680,610,790,[0,T(90,200)],[1,T(240,80)]);g.fillRect(396,680,208,110);
  g.fillStyle=R(g,430,520,50,300,[0,T(10,245)],[.62,T(50,225)],[1,T(200,140)]);P(g,'M300 390C292 540 300 640 350 706C400 770 600 770 650 706C700 640 708 540 700 390Z');
  g.fillStyle=T(235,40);P(g,'M304 560C312 650 330 690 372 730C420 784 580 784 628 730C670 690 688 650 696 560C676 640 640 668 590 668L410 668C360 668 324 640 304 560Z');
  for(const s of[-1,1]){g.fillStyle=T(60,225);el(g,500+s*208,540,28,50);g.fillStyle=T(0,255);el(g,500+s*212,586,10,10)}
  // shades
  g.fillStyle=T(255);g.beginPath();g.roundRect(306,452,184,92,20);g.roundRect(510,452,184,92,20);g.rect(480,462,40,18);g.fill();g.save();g.beginPath();g.roundRect(316,460,164,76,16);g.roundRect(520,460,164,76,16);g.clip();const u=(t*.22%1.7)*620+200;g.fillStyle=T(0,220);g.beginPath();g.moveTo(u,440);g.lineTo(u+38,440);g.lineTo(u-14,560);g.lineTo(u-52,560);g.fill();
  g.fillStyle=T(0,255);b.forEach((v,i)=>{const h=8+v*50;g.fillRect((i<6?328:532)+(i%6)*25,530-h,15,h)});g.restore();
  g.fillStyle=T(180,120);P(g,'M476 548C470 590 446 606 462 622C484 636 516 636 538 622C554 606 530 590 524 548Z');
  g.fillStyle=T(255);P(g,`M408 676C450 664 550 664 604 660C598 ${712+m*56} 560 ${724+m*62} 500 ${722+m*62}C450 ${722+m*56} 420 ${706+m*30} 408 676Z`);g.fillStyle=T(0,255);P(g,'M424 680C470 672 550 672 590 669L584 692C540 698 470 698 434 694Z');g.fillStyle=T(255);for(let i=1;i<6;i++)g.fillRect(430+i*27,672,5,24);
  // cap, brim to the side
  g.fillStyle=G(g,280,150,740,400,[0,T(80,220)],[.4,T(190,80)],[1,T(255,8)]);P(g,'M286 408C270 230 360 130 500 130C640 130 730 230 714 408C600 372 400 372 286 408Z');g.fillStyle=T(255);P(g,'M280 400C420 350 620 350 726 392L880 350C900 372 880 404 850 412L690 436C560 402 420 402 292 436Z');g.fillStyle=T(20,240);P(g,'M700 398L872 358C884 372 872 390 846 396L706 416Z');g.fillStyle=T(0,255);g.fillRect(430,214,34,92);g.fillRect(430,214,86,20);g.fillRect(430,250,86,18);g.fillRect(430,288,86,20);g.fillRect(500,224,20,34);g.fillRect(500,262,20,38);g.fillRect(546,214,24,94);g.fillRect(546,214,66,20);g.fillRect(546,252,56,18);g.fillRect(546,288,66,20);g.fillStyle=T(255);el(g,500,130,20,11);g.restore();mic(g,250,880,.86,-.3)},
 talk(g,t,m,b){// Doctor Deadlock, and more phones than anyone needs
  g.fillStyle=G(g,150,760,880,1000,[0,T(20,250)],[.45,T(70,220)],[1,T(230,60)]);P(g,'M110 1100C120 900 230 830 390 790L610 790C770 830 880 900 890 1100Z');g.fillStyle=T(255);P(g,'M400 780L500 930L600 780L640 812L520 1010L480 1010L360 812Z');g.fillStyle=T(0,240);P(g,'M432 792L500 896L568 792Z');g.strokeStyle=T(255);g.lineWidth=8;g.stroke(new Path2D('M360 812L300 900L372 920L330 1100M640 812L700 900L628 920L670 1100'));
  g.fillStyle=G(g,410,680,590,800,[0,T(40,250)],[1,T(220,150)]);g.fillRect(424,680,152,122);
  // hair pulled back hard enough to hurt
  g.fillStyle=G(g,280,120,740,600,[0,T(190,90)],[.4,T(255,20)],[1,T(255)]);el(g,500,122,112,96);P(g,'M296 540C270 330 330 180 500 180C670 180 730 330 704 540L680 600L320 600Z');g.strokeStyle=T(90,190);g.lineWidth=6;for(const d of['M340 380C390 260 440 220 490 200','M660 380C610 260 560 220 510 200','M430 110C460 70 540 70 570 110'])g.stroke(new Path2D(d));g.strokeStyle=T(0,255);g.lineWidth=12;g.beginPath();g.moveTo(380,60);g.lineTo(640,170);g.stroke();
  g.fillStyle=R(g,450,490,50,290,[0,T(0,255)],[.65,T(20,255)],[1,T(170,220)]);P(g,'M326 420C330 340 400 300 500 300C600 300 670 340 674 420C684 560 640 680 560 748C520 778 480 778 440 748C360 680 316 560 326 420Z');
  // cat-eye glasses, one eyebrow that has heard it before
  for(const s of[-1,1]){const x=500+s*92;g.fillStyle=T(0,255);P(g,`M${x-s*66} 470L${x+s*92} 428C${x+s*96} 520 ${x+s*50} 548 ${x} 546C${x-s*50} 544 ${x-s*68} 520 ${x-s*66} 470Z`);const bl=t%4.1<.12;g.fillStyle=T(255);if(bl)g.fillRect(x-34,494,68,8);else{el(g,x+Math.sin(t*.5)*12,496,19,22);g.fillStyle=T(110,220);g.fillRect(x-48,462,98,18)}g.strokeStyle=T(255);g.lineWidth=17;g.stroke(new Path2D(`M${x-s*66} 470L${x+s*92} 428C${x+s*96} 520 ${x+s*50} 548 ${x} 546C${x-s*50} 544 ${x-s*68} 520 ${x-s*66} 470Z`));g.lineWidth=13;g.beginPath();const y=s>0?384-m*14:412;g.moveTo(x-s*48,y+16);g.quadraticCurveTo(x+s*10,y-(s>0?30:8),x+s*70,y+4);g.stroke()}
  g.lineWidth=12;g.beginPath();g.moveTo(436,474);g.lineTo(564,474);g.stroke();g.strokeStyle=T(200,150);g.lineWidth=9;g.stroke(new Path2D('M508 520C520 580 530 596 520 606C510 614 494 614 484 608'));
  g.fillStyle=T(255);P(g,`M436 676C466 654 488 660 500 666C512 660 534 654 564 676C540 ${694+m*64} 460 ${694+m*64} 436 676Z`);g.fillStyle=T(255);el(g,574,640,6,6);
  // handsets
  const ring=(x,y,r,k)=>{const j=(t*1.3+k)%4<.8?Math.sin(t*60)*.05:0;g.save();g.translate(x,y);g.rotate(r+j);g.fillStyle=T(255);g.beginPath();g.roundRect(-46,-190,92,380,44);g.fill();for(const s of[-1,1]){g.beginPath();g.roundRect(-58,s*150-56,150,112,38);g.fill();g.fillStyle=T(0,215);for(let i=0;i<6;i++)el(g,40+(i%3)*18-6,s*150-12+(i/3|0)*22,5,5);g.fillStyle=T(255)}g.fillStyle=T(20,190);g.fillRect(-28,-120,13,240);g.restore()};
  ring(238,640,.1,0);ring(838,820,.55,2);g.lineCap='round';for(const[c,w]of[[T(255),22],[T(60,210),7]]){g.strokeStyle=c;g.lineWidth=w;g.beginPath();for(let i=0;i<=90;i++){const q=i/90,x=210+q*560,y=890+Math.sin(q*3.14)*90+Math.sin(q*95)*20;i?g.lineTo(x,y):g.moveTo(x,y)}g.stroke()}},
 synth(g,t,m,b){// Vera Volt, driving, with the city going past on her glasses
  g.save();g.translate(Math.sin(t*1.7)*4,Math.sin(t*5)*2);
  g.fillStyle=G(g,150,760,880,1000,[0,T(150,130)],[.45,T(235,30)],[1,T(255,5)]);P(g,'M90 1100C100 900 220 830 390 790L610 790C780 830 900 900 910 1100Z');g.fillStyle=T(200,110);P(g,'M390 780L300 830L430 1000L500 900L570 1000L700 830L610 780L500 860Z');
  g.fillStyle=G(g,410,680,590,800,[0,T(40,250)],[1,T(230,120)]);g.fillRect(424,680,152,130);
  // a bob, cut with a ruler
  g.fillStyle=G(g,230,150,780,600,[0,T(150,130)],[.3,T(255,30)],[1,T(255)]);P(g,'M236 700C210 330 270 130 500 126C730 130 790 330 764 700L640 716L640 400L360 400L360 716Z');
  g.fillStyle=R(g,450,500,50,280,[0,T(0,255)],[.62,T(24,250)],[1,T(190,190)]);P(g,'M338 380L662 380C676 540 650 660 566 738C526 772 474 772 434 738C350 660 324 540 338 380Z');
  g.fillStyle=T(255);P(g,'M318 250L682 250L694 442L306 442Z');g.strokeStyle=T(90,190);g.lineWidth=6;for(let i=0;i<9;i++){g.beginPath();g.moveTo(340+i*40,270);g.lineTo(332+i*42,428);g.stroke()}
  // one long visor
  g.fillStyle=T(255);g.beginPath();g.roundRect(300,458,400,96,34);g.fill();g.save();g.beginPath();g.roundRect(310,467,380,78,28);g.clip();for(let i=0;i<7;i++){const q=((i/7+t*(.10+.5*Math.min(1,m+.1))))%1,x=500+(q*q*340+8)*(i%2?1:-1),h=6+q*q*62;g.fillStyle=T(0,255);g.fillRect(x-3-q*8,506-h/2,6+q*16,h)}g.fillStyle=T(0,130);g.fillRect(310,505,380,3);g.restore();
  g.strokeStyle=T(200,150);g.lineWidth=8;g.stroke(new Path2D('M506 560C516 600 524 612 514 620C506 626 494 626 486 620'));g.fillStyle=T(255);P(g,`M440 674C468 652 488 658 500 666C512 658 532 652 560 674C538 ${700+m*56} 462 ${700+m*56} 440 674Z`);g.fillStyle=T(0,220);el(g,478,680,16,5);
  g.fillStyle=T(0,255);for(let i=0;i<4;i++)g.fillRect(676,620+i*26,9,18);g.restore();
  // the wheel, and rain
  g.strokeStyle=T(255);g.lineWidth=46;g.beginPath();g.arc(500,1190,330,3.5,5.93);g.stroke();g.strokeStyle=T(20,215);g.lineWidth=9;g.beginPath();g.arc(500,1190,338,3.55,5.88);g.stroke();g.fillStyle=G(g,190,860,320,980,[0,T(10,255)],[1,T(190,130)]);el(g,262,936,62,48,-.7);el(g,738,936,62,48,.7);
  g.globalCompositeOperation='lighter';g.strokeStyle='rgb(0,0,150)';g.lineWidth=6;for(let i=0;i<26;i++){const x=(i*173)%1000,y=(i*97+t*(120+i%5*60))%1050;g.beginPath();g.moveTo(x,y);g.lineTo(x-6-10*m,y+26+i%3*14);g.stroke()}g.globalCompositeOperation='source-over'},
 null(g,t,m,b){// nobody, wearing a hood
  const s=Math.sin(t*.5)*8;g.save();g.translate(s,0);g.fillStyle=G(g,200,300,820,900,[0,T(130)],[.45,T(235)],[1,T(255)]);P(g,'M40 1100C70 860 190 780 300 730C220 520 270 210 500 170C730 210 780 520 700 730C810 780 930 860 960 1100Z');
  g.fillStyle=T(255);P(g,'M330 690C280 500 320 290 500 270C680 290 720 500 670 690C620 780 380 780 330 690Z');g.fillStyle=R(g,500,420,20,330,[0,T(255,0)],[.72,T(255,0)],[1,T(200,70)]);P(g,'M356 670C316 500 350 320 500 304C650 320 684 500 644 670C600 748 400 748 356 670Z');
  g.fillStyle=T(0,255);if(m>.08||t%1.1<.62)g.fillRect(446,520-m*26,108,17+m*52);g.strokeStyle=T(90,120);g.lineWidth=7;for(const k of[-1,1]){g.beginPath();g.moveTo(500+k*60,800);g.quadraticCurveTo(500+k*74,900,500+k*52,980+Math.sin(t+k)*8);g.stroke()}g.restore()}
 }})();
