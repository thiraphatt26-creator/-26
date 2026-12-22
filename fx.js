const FX = (() => {
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const cv = document.body.appendChild(document.createElement('canvas')); cv.id = 'fx';
  const g = cv.getContext('2d'); let ps = [], audio, combo = 0, ended, muted, status, beat = 0;
  const fit = () => { cv.width = innerWidth; cv.height = innerHeight; }; fit(); addEventListener('resize', fit);
  addEventListener('pointerdown', () => { audio ||= new AudioContext(); audio.resume(); });
  const tone = notes => audio && !muted && notes.forEach((f,i) => { const o = audio.createOscillator(), v = audio.createGain(), t = audio.currentTime+i*.1;
    o.type = 'triangle'; o.frequency.value = f; v.gain.setValueAtTime(.15,t); v.gain.exponentialRampToValueAtTime(.001,t+.25);
    o.connect(v).connect(audio.destination); o.start(t); o.stop(t+.25); });
  const burst = n => { if (!calm) for (let i=0;i<n;i++) ps.push({x:innerWidth/2,y:innerHeight/2,vx:(Math.random()-.5)*18,vy:(Math.random()-.7)*16,h:Math.random()*360,l:80}); };
  (function draw(){ g.clearRect(0,0,cv.width,cv.height);
    ps = ps.filter(p => p.l-- > 0);
    for (const p of ps) { p.x+=p.vx; p.y+=p.vy; p.vy+=.3; g.fillStyle=`hsl(${p.h} 100% 65%)`; g.fillRect(p.x,p.y,7,11); }
    requestAnimationFrame(draw); })();
  const banner = text => { const d = document.body.appendChild(document.createElement('div')); d.className = 'banner'; d.textContent = text; setTimeout(()=>d.remove(),2500); };
  const win = () => { tone([523,659,784,1047,784,1047]); [0,400,800].forEach(t => setTimeout(()=>burst(150),t)); };
  setInterval(() => { if (status==='running') tone([[131,131,165,196][beat++%4]]); }, 500);
  return { banner, win, mute: () => muted = !muted, hover: () => tone([988]), tick: () => tone([1500]),
    next(){ tone([392,262]); banner('⏭️ ข้อต่อไป!'); },
    answer(ok){ if (ok) { combo++; burst(40+combo*15); tone([660,880,1320]); banner(combo>1 ? `🔥 COMBO x${combo}` : '⚡ เยี่ยมมาก!'); }
      else if (ok===false) { combo = 0; tone([220,160]); } },
    state(s){ const p = document.getElementById('prog'), n = s.done ? 6 : (s.q?.stage || 1)-1;
      if (s.done || s.q?.stage) p.innerHTML = STAGES.map((_,i) => `<i class="${i<n?'on':i===n?'now':''}"></i>`).join('');
      if (s.status==='running' && status && status!=='running') { banner('🚀 เริ่ม!'); tone([392,523,659,784,1047]); }
      status = s.status;
      const over = s.done || s.status==='ended';
      if (over && !ended) { banner('🏆 '+s.score+' คะแนน'); win(); }
      ended = over; } };
})();
