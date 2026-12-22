const db = supabase.createClient('https://hhpuaorlhxlyjfoxjpyx.supabase.co',
 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImhocHVhb3JsaHhseWpmb3hqcHl4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc4OTcyMDIsImV4cCI6MjExMzQ3MzIwMn0.chNlAvgG-taidLPTDGp6SxLFUpchH9pn_Ynp1HsuKQM');
const $ = id => document.getElementById(id);
const rtc = () => new RTCPeerConnection({iceServers:[{urls:'stun:stun.l.google.com:19302'}]});
const gathered = pc => new Promise(r => { if (pc.iceGatheringState==='complete') return r();
  pc.onicegatheringstatechange = () => pc.iceGatheringState==='complete' && r(); setTimeout(r,3000); });
const clock = s => Math.floor(s/60)+':'+String(s%60).padStart(2,'0');
const STAGES = ['Computer World','Hardware Hunter','Digital Icon Hunt','App Matching Battle','Digital Mission','Final Digital Boss'];
