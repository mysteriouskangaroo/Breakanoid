-- Select the timed Tournament with the dial. Seed a clear and final loss
-- after real launches. Return to the menu to check the independent bests.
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
local entry,time,first
local function check()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 or f==760 or f==780 then dial:set_value((u(0xc47c)+20)%256) end
 if f==850 or f==856 then sys["1 Player Start"]:set_value(f==850 and 1 or 0) end
 if f==835 then
  assert(u(0xc701)==3 and u(0xc680)==4 and str(0xe4c3,9,-64)=="---:--.--","selection")
  m.video:snapshot()
 end
 if f==1500 then
  assert(u(0xc700)==0 and u(0xc6ca)==1 and u(0xc6cb)==0 and u(0xc448)>0,"parked")
  assert(u(0xed83)==117 and u(0xedbf)==7 and u(0xe13f)==0x31,"Tournament and E")
  assert(str(0xe6c3,9,-64)=="000:00.00","timer")
  m.video:snapshot()
  fire:set_value(1)
 end
 if f==1504 then fire:set_value(0) end
 if f==1516 then
  assert(u(0xc6cb)==1 and u(0xc6ce)>0,"timed launch")
  first=u(0xc6ce)
  w(0xed83,0)
 end
 if f==1690 then
  assert(u(0xed72)==1 and u(0xed71)==4 and u(0xc448)>0 and u(0xc6cb)==0,"next lap")
  assert(u(0xc6ce)==first and u(0xc6b2)==0 and u(0xe13f)==0x31,"saved lap and NEXT")
  m.video:snapshot()
  fire:set_value(1)
 end
 if f==1694 then fire:set_value(0) end
 if f==1705 then
  assert(u(0xc6cb)==1 and u(0xc6b2)>0)
  w(0xed71,1) w(0xed76,1)
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
 end
 if f>1705 and not entry and str(0xe5cb,16,-64)=="SPEED TOURNAMENT" then
  entry=f
  assert(u(0xef7c)==2 and u(0xc6b0)==0 and u(0xc6b1)==192,"failed lap")
  m.video:snapshot()
 end
 if not entry then return end
 local age=f-entry
 if age==10 then assert(str(0xe2c3,8,-64)=="03:00.00","failed lap HUD") end
 if age>=60 and age<165 then fire:set_value(age%30<6 and 1 or 0) end
 if age==165 then
  fire:set_value(0)
  time=str(0xef79,35)
  assert(str(0xef7d,3)=="AAA" and str(0xe5e9,7,-64)=="096:00.","ranked time and initials")
 end
 if age==970 or age==976 then sys["Coin 1"]:set_value(age==970 and 1 or 0) end
 if age>=1020 and age<=1100 and age%20==0 then
  local i=(age-1020)//20
  local k=({4,3,2,3,4})[i+1]
  assert(u(0xc680)==k,"bank "..i)
  if k==4 then
   assert(str(0xef79,35)==time and str(0xe4c3,7,-64)=="096:00.","timed Tournament record")
  else
   assert(str(0xc7b8,35)==time,"parked timed Tournament")
   if k==2 then assert(str(0xe4c3,9,-64)=="---:--.--","ordinary timer table") end
   if k==3 then assert(str(0xe4c3,6,-64)=="  5000","Tournament score bank") end
  end
  if i==4 then
   print("PASS tourrace - timed Tournament, E preview, lap, spare, failed lap, initials and separate times")
   m:exit()
  else dial:set_value((u(0xc47c)+(i<2 and -22 or 22))%256) end
 end
end
emu.register_frame_done(function()
 local ok,err=pcall(check)
 if not ok then print("FAILED",f,err) m.video:snapshot() m:exit() error(err) end
end)
