-- Use the cabinet menu, then alternate after both players launch.
-- Only the drains are seeded. Check the other player's grid survives.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local function str(a,n,s)
 local r=""
 for i=1,n do r=r..string.char(u(a)) a=a+(s or 1) end
 return r
end
local f=0
local first,board,scores,turn=0,nil,nil,0
local function getgrid()
 return str(u(0xed88)+256*u(0xed89),234)
end
local function drain()
 w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
end
local function check()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 or f==760 then dial:set_value((u(0xc47c)+20)%256) end
 if f==850 or f==856 then sys["2 Players Start"]:set_value(f==850 and 1 or 0) end
 if f==830 then scores=str(0xc751,38) end
 if f<1500 then return end
 assert(u(0xc701)==2 and u(0xc680)==3 and u(0xc700)==0 and u(0xc6ca)==0,"shared Tournament")
 assert(str(0xc751,38)==scores,"parked records")
 if u(0xc448)>0 and u(0xc4a5)==228 and first==0 then
  turn=turn+1
  assert(u(0xed6f)==(turn==2 and 7 or 5) and u(0xed71)==(turn==3 and 2 or 3),"turn "..turn)
  assert(u(0xed83)==117 and u(0xed72)==0,"Tournament opener")
  if turn==1 then board=getgrid() else assert(getgrid()==board,"restored grid") end
  if turn==3 then
   print("PASS tourpair - both players launched Tournament, alternating boards, lives and parked records")
   m:exit()
   return
  end
  first=f
  fire:set_value(1)
 end
 if first>0 and f-first==4 then fire:set_value(0) end
 if first>0 and f-first==8 then
  assert(u(0xc448)==0 and u(0xc4a5)<228)
  drain()
 end
 if first>0 and f-first==90 then first=0 end
end
emu.register_frame_done(function()
 local ok,err=pcall(check)
 if not ok then print("FAILED",f,err) m:exit() error(err) end
end)
