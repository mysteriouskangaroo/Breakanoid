-- On the last life the boss ending must take priority over game over.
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
local result
local f=0
emu.register_frame_done(function()
 f=f+1
 if f<1180 or f>=1505 then
  local tile=u(0xe27f)
  assert(not screen(0xe27f,"NEXT") and not (tile>=16 and tile<=28 and u(0xe23f)==tile+1),"NEXT outside play "..f)
  assert(u(0xe13e)~=0x9b and u(0xe13e)~=0xa3 and u(0xe13e)~=0xab,"pill outside play "..f)
 end
 if f==680 then w(0xc4c1,u(0xc4c1)&254) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(68) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1500 then w(0xed72,31) w(0xed83,0) end
 if f==1600 or f==1610 then fire:set_value(f==1600 and 1 or 0) end
 if f==1630 then
  assert(u(0xed72)==32 and u(0xecfd)==255 and u(0xc6cb)==1)
  result=clock(0xc6b5)+18000
  w(0xed71,1)
  w(0xc6b1,183) w(0xc6b2,0)
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
 end
 if f==1700 then
  assert(u(0xe827)==0xe6 and u(0xed71)==1,"final penalty notice")
  m.video:snapshot()
 end
 if f>=1700 then
  assert(u(0xc6cb)==0 and clock(0xc6b0)==18000 and clock(0xc6cc)==result,"wrong final time")
 end
 if f==2000 then
  assert(u(0xe827)~=0xe6 and u(0xc4ce)==0,"notice or hatch during explosion")
  m.video:snapshot()
 end
 if f>=3600 then fire:set_value(f%30<10 and 1 or 0) end
 if f==3800 then
  assert(u(0xef7c)==255 and screen(0xe369,"ALL") and screen(0xe5e9,"003:00.23"))
  m.video:snapshot()
  print("PASS bosscost - final life at 2:55, notice, automatic boss ending, capped ALL time")
  m:exit()
 end
end)
