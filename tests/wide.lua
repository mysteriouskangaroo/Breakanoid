-- A wide return used to move at 9 even with the fast setting still at 7.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f,previousSpeed,wide=0,5,0
local pillY,pillID=0,0
emu.register_frame_done(function()
 f=f+1
 -- Follow the ball until rank 28, then aim off-center for a wide return.
 if f==1043 or f==1047 then fire:set_value(f==1043 and 1 or 0) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<=1024 then return end
 local y,x=u(0xc4a5),u(0xc4a6)
 if y>0 and y<232 then
  local delta=x-(u(0xc43a)+u(0xc43b))/2-(u(0xc704)>=28 and 11 or 6)
  dial:set_value((u(0xc47c)+math.max(-22,math.min(22,delta)))%256)
 end
 assert(u(0xed71)==3,"missed return")
 -- R is processed before movement. Slots 3 and 2 move before slot 1
 -- and may reach a speed threshold before the primary ball moves.
 local reduced=pillY>=225 and pillY<236 and pillID==0xf0 and u(0xc48d)==0
 pillY,pillID=u(0xc48d),u(0xc663)
 local rank=u(0xc704)
 local expected=rank>=46 and 8 or rank>=29 and 7 or rank>=5 and 6 or 5
 if reduced then previousSpeed=expected end
 if u(0xc707)~=0 then
  local splitStep=u(0xc46c)~=0 and u(0xc43f)==expected
  assert(u(0xc43f)==previousSpeed or splitStep,"angle changed speed at frame "..f)
  local angle=u(0xc440)&15
  if angle>=6 and angle<=10 and previousSpeed==7 then wide=wide+1 end
 end
 previousSpeed=u(0xc462)
 assert(previousSpeed==expected)
 if wide>=10 then
  print("PASS wide - ten shallow-angle updates at fast speed without extra acceleration")
  m:exit()
 end
end)
