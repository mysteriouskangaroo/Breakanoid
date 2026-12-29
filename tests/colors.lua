-- Force a drain during a dissolve. Check each player's own score on entry.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local f=0
local turn=0
emu.register_frame_done(function()
 f=f+1
 if f>1000 and turn<3 then fire:set_value(f%30<4 and 1 or 0) end
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f==1045 then w(0xc4d8,0x10) end
 if f==1062 then
  assert(u(0xc6a8)>32)
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
  turn=1
 end
 if turn==1 and u(0xed6f)==7 and u(0xed83)==105 and u(0xc448)>0 and u(0xc4a5)==0 then
  assert(u(0xc6a7)==0 and u(0xc6a8)==0 and u(0xe50f)==0x8e,"second player's board")
  w(0xc4dc,0x30)
  turn=2
 elseif turn==2 and u(0xc6a7)==3 and u(0xc6a8)==0 then
  assert(u(0xe50f)==0xb6,"player two red")
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
  turn=3
 elseif turn==3 and u(0xed6f)==5 and u(0xed71)==2 and u(0xc448)>0 and u(0xc4a5)==0 then
  assert(u(0xc6a7)==1 and u(0xc6a8)==0 and u(0xe50f)==0x96,"player one green")
  print("PASS colors - interrupted dissolve and independent backgrounds on player change")
  m:exit()
 end
end)
