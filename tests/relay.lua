-- Seed 099:59.99 and the next pill on P1, then alternate after normal
-- losses. The original task restores each playfield and life count.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local function screen(a,s)
 for i=1,#s do
  if u(a)~=string.byte(s,i) then return false end
  a=a-64
 end
 return true
end
local function clock(a)
 local packed=u(a)*256+u(a+1)
 return (packed//64*60+packed%64)*100+u(a+2)
end
local function drain()
 w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
end
local before1,before2,lapBefore1,lapBefore2
local paused1,paused2,parked,lap1,lap2
local f=0
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(68) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f==1500 then
  w(0xc6cc,24) w(0xc6cd,251) w(0xc6ce,99) w(0xc6d1,2)
 end
 if f==1520 then
  assert(screen(0xe6c3,"100:00.") and u(0xc6cc)==25)
  w(0xc6fc,0x42) w(0xc6fe,1)
  drain()
 end
 if f==1525 then before1,lapBefore1=clock(0xc6cc),clock(0xc6b0) end
 if f==1560 then
  assert(paused1==before1+1000 and lap1==lapBefore1+1000,"P1 ten seconds")
  m.video:snapshot()
 end
 if f==1550 then paused1,lap1=clock(0xc6cc),clock(0xc6b0) end
 if f>=1550 and (f<2700 or u(0xc448)>0) then assert(clock(0xc6cc)==paused1,"P1 clock ran while parked") end
 if f==2300 then
  assert(u(0xed6f)==7 and u(0xed71)==3 and u(0xc6cb)==0)
  assert(u(0xe47f)~=0x21 and u(0xc6fd)==0 and u(0xc6ff)==0,"P1 ammo on P2")
  assert(clock(0xc6ba)==0 and clock(0xc6b0)==lap1)
  assert(clock(0xc6d2)==0 and u(0xc6d7)==0 and u(0xe13f)==0x31)
 end
 if f==2390 then
  assert(clock(0xc6d2)>0 and u(0xc6cb)==1)
  drain()
 end
 if f==2395 then before2,lapBefore2=clock(0xc6d2),clock(0xc6ba) end
 if f==2420 then paused2,lap2=clock(0xc6d2),clock(0xc6ba) end
 if f>=2650 and u(0xed6f)==5 and u(0xc448)>0 then
  assert(clock(0xc6b0)==lap1 and lap1>0 and clock(0xc6ba)==lap2 and lap2>0)
  assert(lap2==lapBefore2+1000 and paused2==before2+1000,"P2 penalty")
  assert(u(0xc6fc)==0x42 and u(0xc6fe)==1 and u(0xe47f)==0x21,"P1 bank not restored")
  assert(u(0xe3bf)==2 and u(0xe37f)==3 and u(0xe33f)==6 and u(0xe2ff)==4,"0142")
  if not parked then m.video:snapshot() end
  parked=true
  assert(u(0xed6f)==5 and u(0xed71)==2 and u(0xc448)>0 and u(0xc6d1)==2 and u(0xe13f)==0x41)
 end
 if parked and u(0xc6cb)==1 and clock(0xc6cc)>paused1 then
  assert(clock(0xc6b0)>lap1 and clock(0xc6ba)==lap2)
  assert(clock(0xc6d2)==paused2 and clock(0xc6cc)>paused1 and u(0xc6cb)==1)
  print("PASS relay - minute rollover, ordinary 2P losses, separate clocks and pill positions, relaunch")
  m:exit()
 end
end)
