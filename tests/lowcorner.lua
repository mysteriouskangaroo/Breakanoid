-- Use the real flight and bounce routines for lower corner crossings.
-- Seed brick patterns, ball slots and trajectories in an alternating game.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local function cell(i) return i<234 and 0xed8b+i or 0xc710+i-234 end
local function place(y,x,a,s)
 w(0xc4a5,y) w(0xc446,y) w(0xc4a6,x) w(0xc447,x)
 w(0xc440,a) w(0xc443,0) w(0xc448,0) w(0xc707,1)
 w(0xc704,({[5]=0,[6]=6,[7]=30,[8]=50})[s]) w(0xc462,s)
end
local f=0
local function run()
 assert(u(0xc700)==1,'Breakanoid')
 for i=0,298 do w(cell(i),0) end
 w(cell(0),21)
 -- Launch down-left from just above the top edge. The ball is 5x4.
 -- Its bottom spans X+1..X+3. The sprite origin stays in the gap.
 local hits,misses=0,0
 local function skim(r,col,speed,angle,x,hit)
  local top,left=24+8*r,24+16*col
  local brick=cell(13*r+col)
  local p=0xe706+2*r-128*col
  w(brick,29) w(0xed83,3)
  w(p,201) w(p+1,108) w(p-64,201) w(p-63,109)
  w(0xc442,0)
  place(top-5,left+x,angle,speed)
  local desc=string.format("row %d col %d speed %d angle %d offset %d",r+1,col+1,speed,angle,x)
  for k=1,10 do
   coroutine.yield()
   if u(brick)==0 or u(0xc4a5)>=top+8 then break end
  end
  if hit then
   assert(u(brick)==0 and u(0xed83)==2,"visible miss "..desc)
   assert(u(0xc440)==(angle<16 and 16-angle or 48-angle) and u(0xc4a5)<=top,"late or wrong bounce "..desc)
   assert(u(p)~=201 and u(p-64)~=201,"stale brick "..desc)
   hits=hits+1
  else
   assert(u(brick)==29 and u(0xed83)==3,"false hit "..desc)
   assert(u(0xc440)==angle,"unexpected reflection "..desc)
   misses=misses+1
  end
  w(brick,0)
 end
 -- Reproduce the row 22 miss with normal flight from five pixels above.
 skim(21,6,6,17,-1,true)
 for r=12,22 do
  for speed=5,8 do
   for _,col in ipairs({2,6,12}) do
    skim(r,col,speed,17,-1,true)
    skim(r,col,speed,18,0,true)
    skim(r,col,speed,18,-5,false)
    skim(r,col,speed,15,-2,true)
    if col~=12 then skim(r,col,speed,15,16,false) end
   end
  end
 end
 local samples=0
 local function crossing(row,angle,speed,kind)
  local right=angle==12 or angle==14
  local edge=24+row*8
  local x=right and 135 or 120
  local step=right and 1 or -1
  local v=cell(13*row+6)
  local side=cell(13*(row-1)+6+step)
  local diag=cell(13*row+6+step)
  local target=({v,side,diag})[kind]
  if target then w(target,29) end
  w(0xed83,target and 3 or 2)
  place(edge-1,x,angle,speed)
  coroutine.yield()
  local desc=string.format("row %d angle %d speed %d mask %d",row+1,angle,speed,kind)
  assert(u(0xc444)>=edge and (right and u(0xc445)>=136 or not right and u(0xc445)<120),"missed setup "..desc)
  assert(u(v)==0 and u(side)==0 and u(diag)==0 and u(0xed83)==2,"brick contact "..desc)
  local vertical=(angle<16 and 16-angle or 48-angle)
  local sideAngle=(32-angle)%32
  assert(u(0xc440)==({vertical,sideAngle,(angle+16)%32,angle})[kind],"bounce "..desc.." got "..u(0xc440))
  samples=samples+1
 end
 for row=18,22 do
  for speed=5,8 do
   for _,angle in ipairs({12,14,18,20}) do
    for kind=1,4 do crossing(row,angle,speed,kind) end
   end
  end
 end
 -- The side of the lowest row is still hittable on an exit to Y=208.
 for _,row in ipairs({18,19,20,21,22,23}) do
  local side=cell(13*(row-1)+7)
  w(side,29) w(0xed83,3)
  place(24+8*row-1,135,12,8)
  coroutine.yield()
  assert(u(side)==0 and u(0xc440)==20,"side on exit from "..row)
 end
 -- Heading up through the seam can touch the side of the first low row.
 local low=cell(18*13+7)
 w(low,29) w(0xed83,3)
 place(168,135,4,8)
 coroutine.yield()
 assert(u(low)==0 and u(0xc440)==28,"upward seam")
 -- With one low brick still on P1, switch to P2 via a real drain.
 local parked=cell(21*13+6) -- the last row is cleared on a miss
 w(parked,29) w(0xed83,3)
 place(248,124,12,5)
 for i=1,650 do
  coroutine.yield()
  if u(0xed6f)==7 and u(0xc448)>0 and u(0xc4a5)==0 and u(0xc43a)-u(0xc43b)==16 then break end
 end
 assert(u(0xed6f)==7 and u(parked)==29,"player switch")
 -- Let the serve task finish handing control to the flight loop.
 for i=1,10 do coroutine.yield() end
 -- All three sprites skim separate bricks on the bottom row together.
 local idle=0
 local meter=mem:install_read_tap(0xc435,0xc435,"skim_idle",function(_,v)
  if v==0 then idle=idle+1 end
 end)
 w(0xc469,2) w(0xc46a,2)
 w(0xed83,108)
 place(195,55,17,6)
 for i=0,2 do
  local col=2+4*i
  local p=0xe706+44-128*col
  w(0xc777+52+col,29)
  w(p,201) w(p+1,108) w(p-64,201) w(p-63,109)
  w(0xc46b+i,1)
  if i>0 then
   for b=0,11 do w(0xc43d+12*i+b,u(0xc43d+b)) end
   for b=0,3 do w(0xc4a5+4*i+b,u(0xc4a5+b)) end
  end
  w(0xc442+i*12,0)
  w(0xc4a6+i*4,23+16*col) w(0xc447+i*12,23+16*col)
 end
 coroutine.yield()
 assert(u(0xed83)==105 and u(parked)==29,"triple hit "..table.concat({u(0xed83),u(parked),u(0xc4a5),u(0xc4a9),u(0xc4ad),u(0xc440),u(0xc44c),u(0xc458),u(0xc707),idle},","))
 for i=0,2 do
  assert(u(0xc777+54+i*4)==0 and u(0xc440+12*i)==31,"P2 rebound "..i)
 end
 assert(meter and idle>=100,"triple hit idle margin "..idle)
 print("PASS lowcorner - "..hits.." descending hits, "..misses.." clean misses, "..samples.." lower corner crossings, five rows, four speeds, side exits and upward seam, P2 triple hit idle polls "..idle)
 m:exit()
end
local play=coroutine.create(run)
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f<1046 or coroutine.status(play)=="dead" then return end
 local ok,err=coroutine.resume(play)
 if not ok then print("FAILED",f,err) m:exit() error(err) end
end)