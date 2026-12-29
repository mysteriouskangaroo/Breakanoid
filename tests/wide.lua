-- A wide return used to move at 9 even with the fast setting still at 7.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f,previousSpeed,wide=0,4,0
emu.register_frame_done(function()
 f=f+1
 if f==1035 or f==1039 then fire:set_value(f==1035 and 1 or 0) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<=1024 then return end
 local y,x=u(0xc4a5),u(0xc4a6)
 if y>0 and y<232 then
  local delta=x-(u(0xc43a)+u(0xc43b))/2-8
  dial:set_value((u(0xc47c)+math.max(-22,math.min(22,delta)))%256)
 end
 assert(u(0xed71)==3,"missed return")
 if u(0xc707)==1 then
  assert(u(0xc43f)==previousSpeed,"angle changed speed at frame "..f)
  local angle=u(0xc440)&15
  if angle>=6 and angle<=10 and previousSpeed==7 then wide=wide+1 end
 end
 previousSpeed=u(0xc462)
 assert(previousSpeed==4 or previousSpeed==7)
 if wide>=10 then
  print("PASS wide - ten shallow-angle updates at fast speed without extra acceleration")
  m:exit()
 end
end)
