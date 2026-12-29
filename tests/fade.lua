-- Trigger twenty score milestones via native brick hits while following the ball.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local f=0
local function checkTiles(scene,left)
 local base=({0x86,0x92,0xa2,0xb2})[scene+1]
 local color=({0xe1,0xe9,0xe9,0xf1})[scene+1]
 local black,icons=0,0
 for x=0,25 do
  local column=base+4*((25-x)%(scene==0 and 3 or 4))
  for y=0,28 do
   local p=0xe706+2*y-64*x
   local attr,tile=u(p),u(p+1)
   local i=y*13+x//2
   local id=0
   if i<234 then id=u(0xed8b+i) elseif i<325 then id=u(0xc710+i-234) end
   if id~=0 then
    assert(tile==94+2*(id//4)+x%2 and attr==(id==29 and 201 or 193),"brick "..i.." frame "..f)
   elseif y==28 and x<4 then
    assert(attr==0xf9 and tile==0x85-x%2,"life icon")
    icons=icons+1
   elseif tile>=0xc2 and tile<=0xcf then
    black=black+1
   else
    local expected=column+(y+u(0xc70b))%4
    assert(tile==expected and (attr==color or attr==color-0xb8),"pattern "..x..","..y.." frame "..f)
    if y>=26 then assert(attr==(x==0 and color-0xb8 or color),"floor lighting "..x..","..y.." frame "..f) end
    assert(left~=32,"incomplete blackout")
   end
  end
 end
 assert(icons==4 and (left~=0 or black==0))
 return black
end
local last
local nextBand,prev,phase,mid,hits,shifts=1,0,0,0,0,0
local function arm(n)
 -- One ten-point unit short. Only a real contact can cross the threshold.
 w(0xc4d7,(n-1)//10)
 w(0xc4d8,((n-1)%10)*16+9)
 w(0xc4d9,0x99)
end
emu.register_frame_done(function()
 f=f+1
 if f==1035 or f==1039 then fire:set_value(f==1035 and 1 or 0) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1034 then
  assert(u(0xc6a7)==0 and u(0xc6a8)==0)
  checkTiles(0,0)
  arm(1)
 end
 if f>1034 then
  local y,x=u(0xc4a5),u(0xc4a6)
  if y>0 and y<232 then
   local delta=x-(u(0xc43a)+u(0xc43b))/2-4
   dial:set_value((u(0xc47c)+math.max(-22,math.min(22,delta)))%256)
  end
  local scene,left=u(0xc6a7),u(0xc6a8)
  local expected=(nextBand-1)%4
  if u(0xc708)~=phase then
   assert(left==prev,"fade tick during wall move")
   phase=u(0xc708)
   checkTiles(scene,left)
   if left>0 then shifts=shifts+1 end
  elseif prev>0 then
   assert(left==prev-1,"missed fade tick")
   if u(0xed83)~=last then hits=hits+1 end
  elseif left>0 then
   assert(left==63 and u(0xc4d9)~=0x99,"early transition")
  end
  if left<32 and (prev>0 or left>0) then expected=nextBand%4 end
  assert(scene==expected and u(0xed72)==0 and u(0xed71)==3,"game state "..f)
  if left==32 or left==48 or left==16 or (left==0 and prev>0) then
   local dark=checkTiles(scene,left)
   if left==32 then mid=mid+1 else assert(left==0 or dark>0) end
   if nextBand==1 or (nextBand<=4 and left==0) then m.video:snapshot() end
  end
  if prev>0 and left==0 then
   print("scene",f,nextBand,scene,shifts,hits)
   if nextBand==20 then
    assert(mid==20 and hits>0 and shifts>0,"missing overlap")
    print("PASS fade - twenty thresholds, black midpoints, patterns, wall advances and hits")
    m:exit()
   else
    nextBand=nextBand+1
    arm(nextBand)
   end
  end
  prev=left
  last=u(0xed83)
 end
end)
