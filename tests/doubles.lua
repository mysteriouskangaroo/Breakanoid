local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f=0
local p2=false
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f==855 or f==1360 then
  local player=f==855 and 1 or 2
  assert(u(0xe803)==0x38 and u(0xe827)==0xde and u(0xed6f)==3+player*2)
  assert(u(0xc491)==192 and u(0xc49d)==192 and u(0xc4a0)==0xca+player,"player prompt")
 end
 if f==994 then assert(u(0xc700)==1 and u(0xed6f)==5 and u(0xed71)==3 and u(0xed83)==105) end
 if f>994 and u(0xed6f)==7 and u(0xed83)==105 then
  assert(u(0xed71)==3 and u(0xed76)==2 and u(0xc709)==0)
  p2=true
 end
 if p2 and u(0xed6f)==5 and u(0xed71)==2 and u(0xed83)==104 then
  print("PASS doubles - alternate player grid, life and reentry")
  m:exit()
 end
end)
