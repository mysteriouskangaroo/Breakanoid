local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local function u(a) return mem:read_u8(a) end
local function w(a,x) mem:write_u8(a,x) end
local dial=m.ioport.ports[":P1"].fields["Dial"]
local f=0
local short=false
local reset=false

emu.register_frame_done(function()
 f=f+1
 if f>1100 then fire:set_value(f%30<4 and 1 or 0) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1045 then
    -- Clear the top band for a ceiling rebound. Then put the band back.
    for i=0,51 do w(0xed8b+i,0) end
    w(0xed83,53)
    -- Seed an upward post-return shot, independent of the random serve.
    w(0xc448,0) w(0xc707,1) w(0xc440,2) w(0xc443,7)
    w(0xc4a6,143) w(0xc447,143)
    w(0xc4a5,33) w(0xc446,33) w(0xc4d7,3) w(0xc4d8,0) w(0xc4d9,0)
 end
 if f==1050 then
  assert(u(0xc706)==1 and u(0xc43a)-u(0xc43b)==8 and u(0xc462)==5,"ceiling "..u(0xc706).." speed "..u(0xc462))
  assert(u(0xed71)==3,"bonus life granted")
  assert(u(0xe1ff)==0x4c and u(0xe1bf)==0x4d and u(0xe17f)==0x4e,"BONUS brick on shrink")
  assert(u(0xe13f)==3 and u(0xe0ff)==2 and u(0xc6fc)==0,"temporary +10")
 end
 if f==1051 then
  for i=0,51 do w(0xed8b+i,21) end
  w(0xed83,105)
 end
 if f==1054 then
  assert(u(0xed83)==104 and u(0xc4d9)==8,"short bat blue worth 80")
  assert(u(0xc704)==0 and u(0xc708)==0 and u(0xc462)==5,"early blue speed")
 end
 if f==1066 then
  assert(u(0xc704)==0 and u(0xc708)==0,"extra advance on a repeated blue")
  assert(u(0xed83)<104 and u(0xc43f)==5,"repeated blue hits must not stack")
  assert(u(0xc462)==5 and u(0xc43a)-u(0xc43b)==8)
  for _,slot in ipairs({2,5,6,7,8,9,15}) do assert(u(0xc47d+4*slot)~=248,"short bat text") end
  m.video:snapshot()
 end
 if f>1045 and f<1344 and u(0xc706)==1 then short=true end
 if f>1094 and u(0xed71)==2 and u(0xc706)==0 and u(0xc43a)-u(0xc43b)==16 then
  reset=true
 end
 if f>1094 and u(0xc700)==0 then assert(short and reset and u(0xc700)==0)
  print('PASS roof - seeded roof hit, short bat, unchanged speed, no extra life, reset on loss') m:exit() end
end)
