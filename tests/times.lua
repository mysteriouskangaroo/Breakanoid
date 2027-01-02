-- Force each player's last loss with continues enabled. Player 2
-- reaches round 31 and ranks ahead of the shorter round 1 attempt.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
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
 w(0xed71,1)
 w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
end
local p1,p2
local f=0
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(68) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f==1501 then
  w(0xc4c1,u(0xc4c1)&254)
  assert(u(0xed6f)==5 and clock(0xc6cc)>0 and clock(0xc6d2)==0)
  drain()
 end
 if f==1510 then p1=99*6000 end
 if f==1810 then
  assert(clock(0xc6b0)==18000 and clock(0xc6ba)==0 and screen(0xe2c3,"03:00.00"),"P1 failed lap")
  assert(clock(0xc6cc)==p1 and screen(0xe5e9,"099:00.00") and u(0xef7c)==1)
 end
 if f>=1850 and f<=1920 then fire:set_value((f-1850)%30<10 and 1 or 0) end
 if f==2950 then
  assert(u(0xed6f)==15 and u(0xc6ca)==1 and u(0xc700)==0 and u(0xed71)==3)
  assert(clock(0xc6cc)==p1 and clock(0xc6d2)==0 and screen(0xe641,"TOTAL    2UP     LAP"))
 end
 if f==3080 then
  assert(u(0xc6cb)==1 and clock(0xc6d2)>0)
  -- Simulate 30 completed rounds in 45:12.34 before this lap.
  w(0xc6bf,11) w(0xc6c0,76) w(0xc6c1,34)
  w(0xed72,30)
  drain()
 end
 if f==3100 then p2=54*6000+1234 end
 if f>=3430 and f<=3500 then fire:set_value((f-3430)%30<10 and 1 or 0) end
 if f==3520 then
  assert(clock(0xc6b0)==18000 and clock(0xc6ba)==18000 and screen(0xe2c3,"03:00.00"),"P2 failed lap")
  assert(clock(0xc6cc)==p1 and clock(0xc6d2)==p2)
  assert(u(0xef7c)==31 and u(0xef83)==1)
  assert(screen(0xe5e9,"054:12.34") and screen(0xe5ed,"099:00.00"))
  assert(screen(0xe229,"AAA") and screen(0xe22d,"AAA"))
  m.video:snapshot()
 end
 if f==4300 or f==4306 then sys["Coin 1"]:set_value(f==4300 and 1 or 0) end
 if f==4350 then
  assert(u(0xc701)==1 and u(0xc680)==2 and screen(0xe4c3,"054:12.34") and u(0xef83)==1)
  dial:set_value((u(0xc47c)+36)%256)
 end
 if f==4370 or f==4390 then dial:set_value((u(0xc47c)+36)%256) end
 if f==4410 then
  assert(u(0xc680)==1 and u(0xef7a)==0x10 and screen(0xe4c3,"  1000"))
  dial:set_value((u(0xc47c)-36)%256)
 end
 if f==4430 or f==4450 then dial:set_value((u(0xc47c)-36)%256) end
 if f==4470 then
  assert(u(0xc680)==2 and screen(0xe4c3,"054:12.34"))
  dial:set_value((u(0xc47c)-36)%256)
 end
 if f==4490 then
  assert(u(0xc680)==0 and u(0xef7a)==0x50 and screen(0xe4c3,"  5000"))
  print("PASS times - alternating players, separate times, round penalties, fastest first and three banks")
  m:exit()
 end
end)
