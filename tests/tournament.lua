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
-- Drive the dial, serve and load each board through the native task.
-- Seed only the clear boundary, qualifying score and final DOH hit.
local round,boss,factory,entry,finished,record=0
local function grid(i)
 local addr=0x18bf+2*i
 local p=u(addr)+256*u(addr+1)
 local data={}
 while u(p)~=127 do
  local token=u(p)
  p=p+1
  if token<=30 or token==255 then data[#data+1]=token
  else
   local back=u(p)
   p=p+1
   for j=1,token-128 do data[#data+1]=data[#data+1-back] end
  end
  assert(#data<=234)
 end
 assert(#data==234)
 local base=u(0xed88)+256*u(0xed89)
 for j,v in ipairs(data) do
  if v==3 then v=(4+i//2)|3 end
  assert(u(base+j-1)==v,"stage "..(i+1).." cell "..j.." actual "..u(base+j-1).." expected "..v)
 end
end
local function check()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 or f==760 then dial:set_value((u(0xc47c)+20)%256) end
 if f==850 or f==856 then sys["1 Player Start"]:set_value(f==850 and 1 or 0) end
 if f==739 then factory=str(0xef79,35) end
 if f==836 then
  assert(u(0xc701)==2 and u(0xc680)==3 and str(0xef79,35)==factory)
  assert(u(0xe718)==0xc0 and u(0xe718-58)==0x17)
  assert(str(0xe6b1,22,-64)==" 32 TOURNAMENT BOARDS." and str(0xe6b5,21,-64)==" CLASSIC RULES APPLY.")
  m.video:snapshot()
 end
 if f<1500 then return end
 if round<32 then
  if u(0xed72)==round and u(0xc448)>0 and u(0xc4a5)==228 then
   assert(u(0xc680)==3 and u(0xc700)==0 and u(0xc6ca)==0)
   grid(round)
   if round==0 or round==27 or round==31 then m.video:snapshot() end
   round=round+1
   fire:set_value(1)
  elseif round>0 and u(0xc448)==0 then
   fire:set_value(0)
   if u(0xed72)==round-1 and u(0xc4a5)>0 then w(0xed83,0) end
  end
 elseif not boss then
  if u(0xed72)==31 and u(0xc448)==0 then
   fire:set_value(0)
   w(0xc4d8,0x67) w(0xc4d9,0x89) w(0xed83,0)
  elseif u(0xed72)==32 and u(0xc448)>0 and u(0xc4a5)==228 then
   boss=f
   m.video:snapshot()
   fire:set_value(1)
  end
 else
  local t=f-boss
  if t==8 then fire:set_value(0) end
  if t==40 then assert(u(0xecfd)==255) w(0xecfd,0) end
  if not entry and str(0xe50b,10,-64)=="TOURNAMENT" then
   entry=f m.video:snapshot()
  end
  if entry and not finished then
   local age=f-entry
   if age>=60 then fire:set_value(age%30<6 and 1 or 0) end
   if age==165 then
    m.video:snapshot()
    assert(u(0xef7c)==255 and str(0xef7d,3)=="AAA","ALL and initials")
    assert(str(0xe565,16,-64)=="SCORE ROUND NAME","columns")
    assert(str(0xe329,3,-64)=="ALL" or str(0xe369,3,-64)=="ALL","ALL on screen")
    assert(str(0xc751,35)==factory,"overwrote Classic")
    record=str(0xef79,35)..str(0xc4df,3)
    finished=f
    fire:set_value(0)
   end
  end
  if finished then
   local t=f-finished
   if t==800 or t==806 then sys["Coin 1"]:set_value(t==800 and 1 or 0) end
   if t>=850 and t<=1010 and (t-850)%20==0 then
    local i=(t-850)//20
    local panel=({2,1,0,1,2,3,4,3,2})[i+1]
    assert(u(0xc701)==panel and u(0xc680)==({0,2,3,4,1})[panel+1],"bank "..i)
    if panel==2 then
     assert(str(0xef79,35)..str(0xc4df,3)==record and str(0xc751,35)==factory,"Tournament restore")
     assert(str(0xe4c3,6,-64)=="  6789","Tournament best")
    else
     assert(str(0xc751,38)==record,"parked Tournament")
     if panel==0 then assert(str(0xef79,35)==factory,"Classic table") end
     if panel==1 then assert(str(0xef79,35)==string.rep(string.char(0),35),"Speed table") end
     if panel==3 then assert(str(0xef79,35)==string.rep(string.char(0),35),"Speed Tournament table") end
     if panel==4 then assert(u(0xef7a)==0x10,"Breakanoid table") end
    end
    if i==8 then
     print("PASS tournament - 32 grids, DOH, ALL, initials, HUD, five independent tables and restored selection")
     m:exit()
    else dial:set_value((u(0xc47c)+((i<2 or i>=6) and -24 or 24))%256) end
   end
  end
 end

end
emu.register_frame_done(function()
 local ok,err=pcall(check)
 if not ok then print("FAILED",f,err) m.video:snapshot() m:exit() error(err) end
end)
