-- Round 1 supplies a real fractional carry. Seed round 2 one
-- hundredth below the cap, then let the real tick cross it.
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
local first,carry,relaunched
local function fraction(a) return u(a+3)+256*u(a+4) end
local f=0
local livesHeard=0
local audio=mem:install_write_tap(0xe883,0xe883,"lap_1up",function(_,id)
 if f>=1500 and id==0x10 then livesHeard=livesHeard+1 end
end)
emu.register_frame_done(function()
 f=f+1
 if f==680 then w(0xc4c1,u(0xc4c1)&254) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(68) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1500 then
  first=clock(0xc6cc)
  carry=fraction(0xc6cc)
  assert(first>0 and carry>0 and first==clock(0xc6b0))
  w(0xed83,0)
 end
 if f==1700 then
  assert(u(0xed72)==1 and clock(0xc6b0)==0 and fraction(0xc6b0)==0)
  assert(clock(0xc6b5)==first and fraction(0xc6b5)==carry)
 end
 if f==1780 then
  assert(u(0xc6cb)==1 and clock(0xc6b0)>0)
  w(0xc6b0,0) w(0xc6b1,187) w(0xc6b2,99) w(0xc6b3,244) w(0xc6b4,1)
  w(0xc6cc,0) w(0xc6cd,192) w(0xc6ce,first-1)
 end
 if f>=1781 and f<=1800 then
  assert(u(0xc4ce)==1,"escape hatch")
  assert(clock(0xc6b0)==18000 and fraction(0xc6b0)==0,"lap exceeded cap")
  assert(clock(0xc6cc)==18000+first and fraction(0xc6cc)==carry,"round added excess time")
  assert(u(0xc6cb)==1 and u(0xed71)==4 and u(0xed72)==1)
 end
 if f==1800 then
  assert(screen(0xe2c3,"03:00.00") and screen(0xe6c3,"003:00.23"))
  -- Enter the hatch with Catch and a second ball. The exit removes
  -- both native slots before it reports the successful transition.
  w(0xc659,3) w(0xc658,3) w(0xc463,3)
  w(0xc469,2) w(0xc46a,2) w(0xc46c,1)
  w(0xc4a9,190) w(0xc4aa,116) w(0xc452,190) w(0xc453,116)
  w(0xc44c,2) w(0xc454,0)
  m.video:snapshot()
 end
 -- Drive through the real gate. No synthetic clear for the capped lap.
 if f>=1800 and f<=1812 then dial:set_value((u(0xc47c)+21)%256) end
 if f==1820 then
  assert(u(0xc46b)==0 and u(0xc4b2)>=217 and u(0xc4ce)==1,"did not enter hatch")
  assert(u(0xc708)==2 and u(0xc46c)==0,"hatch lost surviving count")
  m.video:snapshot()
 end
 if f>1800 and u(0xed72)==1 then assert(clock(0xc6cc)==18000+first) end
 if f>1820 and u(0xed72)==2 and u(0xed71)==5 and u(0xc448)>0 and u(0xe27f)==24 then
  assert(clock(0xc6cc)==18000+first and clock(0xc6b0)==0)
  assert(screen(0xe2c3,"00:00.00") and u(0xc4ce)==0)
  relaunched=true
 end
 if relaunched and clock(0xc6b0)>0 then
  assert(clock(0xc6cc)>18000+first,"timer failed to restart")
  assert(u(0xc46b)+u(0xc46c)+u(0xc46d)==2 and u(0xc465)==3,"hatch carry")
  assert(audio and livesHeard==2,"one 1UP sound per clear")
  print("PASS lap - exact cap, fractional carry, dial through hatch, two 1UP sounds, two-ball Catch relaunch")
  m:exit()
 end
 if f==2500 then error("hatch timeout "..u(0xed72)) end
end)
