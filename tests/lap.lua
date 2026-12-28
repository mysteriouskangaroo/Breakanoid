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
local first,carry
local function fraction(a) return u(a+3)+256*u(a+4) end
local f=0
emu.register_frame_done(function()
 f=f+1
 if f==680 then w(0xc4c1,u(0xc4c1)&254) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==755 then dial:set_value(68) end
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
  w(0xc6b0,2) w(0xc6b1,123) w(0xc6b2,99) w(0xc6b3,244) w(0xc6b4,1)
  w(0xc6cc,2) w(0xc6cd,128) w(0xc6ce,first-1)
 end
 if f>=1781 and f<=1800 then
  assert(clock(0xc6b0)==60000 and fraction(0xc6b0)==0,"lap exceeded cap")
  assert(clock(0xc6cc)==60000+first and fraction(0xc6cc)==carry,"round added excess time")
  assert(u(0xc6cb)==1 and u(0xed71)==4 and u(0xed72)==1)
 end
 if f==1800 then
  assert(screen(0xe2c3,"10:00.00") and screen(0xe6c3,"010:00.23"))
  m.video:snapshot()
  w(0xed83,0)
 end
 if f==1990 then
  assert(u(0xed72)==2 and u(0xed71)==5 and u(0xc448)>0)
  assert(clock(0xc6cc)==60000+first and clock(0xc6b0)==0)
  assert(screen(0xe2c3,"00:00.00"))
 end
 if f==2090 then
  assert(clock(0xc6cc)>60000+first and clock(0xc6b0)>0,"timer failed to restart")
  print("PASS lap - cap, fractional carry, continued play, new lap and relaunch")
  m:exit()
 end
end)
