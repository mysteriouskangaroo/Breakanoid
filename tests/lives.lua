-- Change cabinet DIP shadow to five lives and allow continues, then use real controls.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f=0
local lives,spares={},{}
local finished=false
local restart=0
emu.register_frame_done(function()
 f=f+1
 if f>=995 then fire:set_value(not finished and f%30<4 and 1 or 0) end
 if f==680 then mem:write_u8(0xc4c1,u(0xc4c1) & 0xde) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f>=994 and not finished then
  assert(u(0xed71)<=3 and (u(0xc4c1)&0x21)==0,"DIP or life count")
  lives[u(0xed71)]=true
  if u(0xc448)>0 and u(0xe5fe)==0xe7 and u(0xed71)>0 then
   local n=u(0xed71)-1
   assert(u(0xe73f)==0x85 and u(0xe6ff)==0x84 and u(0xe6bf)==2+n,"Vaus count "..n.." frame "..f.." tile "..u(0xe6bf))
   assert(u(0xe67f)>=0x86 and u(0xe67f)<0xc2,"missing gap")
   if not spares[n] then m.video:snapshot() end
   spares[n]=true
  end
  if u(0xc700)==0 then
   for i=0,3 do assert(lives[i],"missing life "..i) end
   for i=0,2 do assert(spares[i],"missing spare count "..i) end
   finished=true
   restart=f+120
   print("game over",f)
  end
 end
 if finished then
  local t=f-restart
  if t==0 or t==6 then sys["Coin 1"]:set_value(t==0 and 1 or 0) end
  if t==30 then assert(u(0xc701)==4 and u(0xe6a6)==0xc0,"remember Breakanoid") end
  if t==32 or t==46 or t==60 then assert(u(0xc701)==4-(t-32)//14) dial:set_value((u(0xc47c)-36)%256) end
  if t==76 then assert(u(0xc701)==1) dial:set_value((u(0xc47c)-36)%256) end
  if t==90 then assert(u(0xc701)==0 and u(0xe70a)==0xc0) end
  if t==100 or t==106 then sys["1 Player Start"]:set_value(t==100 and 1 or 0) end
  if t==770 then
   assert(u(0xc700)==0 and u(0xed71)==5 and u(0xedbf)==7 and u(0xed83)==78)
   print("PASS lives - three serves, return to Classic with five lives")
   m:exit()
  end
 end
end)
