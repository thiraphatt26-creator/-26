create table if not exists arb_secret(hash text);
insert into arb_secret select md5('123') where not exists(select 1 from arb_secret);
create table if not exists arb_rooms(code text primary key, status text default 'waiting', duration int default 600,
  left_sec int default 600, ends_at timestamptz, msg text default '');
create table if not exists arb_teams(room text references arb_rooms on delete cascade, team text,
  pin text, score int default 0, qidx int default 0, attempts int default 0, correct int default 0,
  locked bool default false, seen timestamptz, offer text, answer text, primary key(room,team));
create table if not exists arb_questions(id serial primary key, stage int, icon text, prompt text, choices text[], answer int);
alter table arb_secret enable row level security;
alter table arb_rooms enable row level security;
alter table arb_teams enable row level security;
alter table arb_questions enable row level security;
create or replace function arb_state(p_room text,p_team text,p_pin text) returns json
language plpgsql security definer set search_path=public as $$
declare t arb_teams; r arb_rooms; q arb_questions; s int;
begin
  update arb_teams set seen=now() where room=p_room and team=p_team and pin=p_pin returning * into t;
  if not found then return null; end if;
  select * into r from arb_rooms where code=p_room;
  s := case when r.status='running' then greatest(0,extract(epoch from r.ends_at-now())::int) else r.left_sec end;
  select * into q from arb_questions order by stage,id offset t.qidx limit 1;
  return json_build_object('status',r.status,'left',s,'msg',r.msg,'score',t.score,'qidx',t.qidx,
    'attempts',t.attempts,'locked',t.locked,'offer',t.offer,'done',q.id is null,
    'q',case when r.status='running' and s>0 and not t.locked then
      json_build_object('stage',q.stage,'icon',q.icon,'prompt',q.prompt,'choices',q.choices) end);
end $$;

create or replace function arb_submit(p_room text,p_team text,p_pin text,p_try int,p_choice int) returns bool
language plpgsql security definer set search_path=public as $$
declare t arb_teams; ok bool;
begin
  select * into t from arb_teams where room=p_room and team=p_team and pin=p_pin for update;
  if t.room is null or t.locked or t.attempts<>p_try or not exists(select 1 from arb_rooms
    where code=p_room and status='running' and ends_at>now()) then return null; end if;
  select answer=p_choice into ok from arb_questions order by stage,id offset t.qidx limit 1;
  if ok is null then return null; end if;
  update arb_teams set attempts=attempts+1, score=greatest(0,score+case when ok then 10 else -2 end),
    qidx=qidx+ok::int, correct=correct+ok::int where room=p_room and team=p_team;
  return ok;
end $$;

create or replace function arb_answer(p_room text,p_team text,p_pin text,p_sdp text) returns void
language sql security definer set search_path=public as
$$ update arb_teams set answer=p_sdp where room=p_room and team=p_team and pin=p_pin $$;

create or replace function arb_admin(p_key text,p_room text,p_cmd text,p_team text default null,p_val text default null)
returns json language plpgsql security definer set search_path=public as $$
begin
  if not exists(select 1 from arb_secret where hash=md5(p_key)) then raise exception 'รหัสผู้ดูแลไม่ถูกต้อง'; end if;
  if p_cmd='create' then
    insert into arb_rooms(code) values(p_room) on conflict do nothing;
    insert into arb_teams(room,team,pin) select p_room,x,(floor(random()*900000)+100000)::int::text
      from unnest(array['blue','red']) x on conflict do nothing;
  elsif p_cmd='start' then update arb_rooms set status='running',ends_at=now()+left_sec*interval '1 second'
    where code=p_room and status in('waiting','paused');
  elsif p_cmd='pause' then update arb_rooms set status='paused',
    left_sec=greatest(0,extract(epoch from ends_at-now())::int) where code=p_room and status='running';
  elsif p_cmd='end' then update arb_rooms set status='ended' where code=p_room;
  elsif p_cmd='reset' then
    update arb_rooms set status='waiting',left_sec=duration,msg='' where code=p_room;
    update arb_teams set score=0,qidx=0,attempts=0,correct=0,locked=false where room=p_room;
  elsif p_cmd='msg' then update arb_rooms set msg=p_val where code=p_room;
  elsif p_cmd='lock' then update arb_teams set locked=not locked where room=p_room and team=p_team;
  elsif p_cmd='score' then update arb_teams set score=greatest(0,score+p_val::int) where room=p_room and team=p_team;
  elsif p_cmd='offer' then update arb_teams set offer=p_val,answer=null where room=p_room and team=p_team;
  elsif p_cmd='skip' then update arb_teams t set qidx=(select count(*) from arb_questions where stage<=
    (select stage from arb_questions order by stage,id offset t.qidx limit 1))
    where room=p_room and team=p_team and qidx<(select count(*) from arb_questions);
  end if;
  return (select json_build_object('code',r.code,'status',r.status,'msg',r.msg,
    'left',case when r.status='running' then greatest(0,extract(epoch from r.ends_at-now())::int) else r.left_sec end,
    'teams',(select json_agg(json_build_object('team',team,'pin',pin,'score',score,'correct',correct,'attempts',attempts,
      'locked',locked,'answer',answer,'online',seen>now()-interval '6 seconds')) from arb_teams where room=r.code))
    from arb_rooms r where code=p_room);
end $$;

insert into arb_questions(stage,icon,prompt,choices,answer)
select a,b,c,d::text[],e from (values
(1,'🖥️','อุปกรณ์ใดใช้แสดงภาพ','{จอภาพ,เมาส์,ลำโพง}',0),
(1,'⌨️','อุปกรณ์ใดใช้พิมพ์ตัวอักษร','{เครื่องพิมพ์,แป้นพิมพ์,หูฟัง}',1),
(2,'🧠','สมองของคอมพิวเตอร์คืออะไร','{RAM,CPU,จอภาพ}',1),
(2,'💾','อุปกรณ์ใดใช้เก็บข้อมูล','{พัดลม,ไมโครโฟน,ฮาร์ดดิสก์}',2),
(3,'🌐','ข้อใดคือเว็บเบราว์เซอร์','{Chrome,Word,Paint}',0),
(3,'🔎','ข้อใดใช้ค้นหาข้อมูล','{เครื่องคิดเลข,Google Search,นาฬิกา}',1),
(4,'🎨','วาดภาพควรใช้โปรแกรมใด','{Excel,Paint,Gmail}',1),
(4,'📧','ส่งจดหมายออนไลน์ใช้อะไร','{Gmail,กล้อง,เครื่องเล่นเพลง}',0),
(5,'🔐','รหัสผ่านใดปลอดภัยที่สุด','{123456,ชื่อเล่น,Tg7!mq29Lp}',2),
(5,'⚠️','คนแปลกหน้าขอที่อยู่ ควรทำอย่างไร','{บอกไป,ไม่บอกและแจ้งผู้ใหญ่,ส่งรูปบ้าน}',1),
(6,'🤖','ข้อใดเป็นซอฟต์แวร์','{Windows,เมาส์,คีย์บอร์ด}',0),
(6,'👾','ได้ลิงก์แจกของฟรีน่าสงสัย ควรทำอย่างไร','{กดทันที,ส่งต่อเพื่อน,ไม่กดและถามครู}',2)) v(a,b,c,d,e) where not exists(select 1 from arb_questions);
