-- Seed a fast return and a low brick, then allow a drain and a fresh serve.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f=0
local function w(a,v) mem:write_u8(a,v) end
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1045 then
  w(0xc4a5,228) w(0xc446,228) w(0xc4a6,124) w(0xc447,124)
  w(0xc440,12) w(0xc443,0) w(0xc448,0)
  w(0xc707,1) w(0xc705,1) w(0xc462,7)
 end
 if f==1054 then
  assert(u(0xc462)==7 and u(0xc704)==28 and u(0xc708)==1,"first boost")
  w(0xc710+78,29) w(0xc710+90,29) w(0xed83,u(0xed83)+2)
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
 end
 if f>1054 and u(0xed71)==2 and u(0xc462)==4 and u(0xe736)==201 and u(0xc448)>0 and u(0xc4a5)==0 then
  assert(u(0xed83)==107)
  for _,col in ipairs({0,12}) do
   local p=0xe736-128*col
   assert(u(0xc710+78+col)==29 and u(p)==201 and u(p+1)==108)
   assert(u(p-64)==201 and u(p-63)==109)
  end
  assert(u(0xc704)==0 and u(0xc705)==0 and u(0xc708)==1)
  print("PASS boundary - early promotion, bottom corners and phase restored on new serve")
  m:exit()
 end
end)
