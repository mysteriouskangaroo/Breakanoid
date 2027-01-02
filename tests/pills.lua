-- Exercise native hits, falling capsules and real catches with seeded shots.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,x) mem:write_u8(a,x) end
local f,sounds=0,{}
local tap=mem:install_write_tap(0xe982,0xe991,"bonus_sounds",function(_,v)
 if f>=1045 then sounds[v]=(sounds[v] or 0)+1 end
end)
local function place(i,y,x,a)
 local p=0xc4a5+4*i
 local q=0xc43d+12*i
 w(p,y) w(p+1,x) w(q+9,y) w(q+10,x)
 w(q+3,a) w(q+6,0) w(q+11,0)
end
local function park()
 for i=0,2 do
  if u(0xc46b+i)~=0 then place(i,170,120+i*24,2) end
 end
end
local function step(n)
 for i=1,n or 1 do coroutine.yield() end
end
local function board(row,id)
 for i=0,298 do
  local p=i<234 and 0xed8b+i or 0xc710+i-234
  w(p,i//13==row and id or 0)
 end
 w(0xed83,14)
end
local function approach(row,roll,x)
 -- Set the type only for the focused multiball and catch checks.
 if roll then
  w(0xc6ac,1)
  w(0xc6aa,((4*roll-83)*205)%256)
 end
 if u(0xc707)==0 then w(0xc707,1) end
 place(u(0xc46b)==1 and 0 or 1,39+8*row,x or 124,2)
end
local function run()
 assert(tap and u(0xc700)==1)
 local function count(n)
  assert(u(0xc46b)+u(0xc46c)+u(0xc46d)==n,"live balls "..n)
 end
 local seed=((8-83)*205)%256
 local function drop(row,id,roll,tile)
  park()
  board(row,id)
  approach(row,roll)
  for i=1,10 do
   step()
   if u(0xed83)==13 then break end
  end
  assert(u(0xed83)==13 and u(0xc490)==tile,"drop row "..row.." expected "..tile.." got "..u(0xc490).." rank "..u(0xc704).." state "..u(0xc707))
  if tile==0 then return end
  assert(u(0xc6ac)==15,"restart at release")
  assert(u(0xc48d)==24+8*row and u(0xc48e)==120,"capsule position")
  local attr=({[0xa0]=0xa9,[0xf0]=0x9b,[0xf8]=0x93})[tile]
  local inFlightSeed=u(0xc6aa)
  local frame,ticks,seen=0,10,0
  assert(u(0xc663)==tile and u(0xc664)==attr,"base pair and palette")
  while u(0xc48d)>0 do
   local y=u(0xc48d)
   assert(u(0xc48f)==attr and u(0xc490)==tile+frame,"rotation frame "..frame.." at "..y)
   assert(u(0xc489)==y+2 and u(0xc48a)==122 and u(0xc48b)==0x40+(attr&3) and u(0xc48c)==tile,"shadow")
   assert(u(0xc661)==ticks and u(0xc662)==frame,"native dwell")
   if u(0xc706)==1 then
    for i,slot in ipairs({6,7,8,9,15}) do
     local p=0xe800+4*slot
     assert(u(p)~=248,"unwanted short Vaus message "..i)
    end
   end
   if seen==255 and frame==0 and ticks==5 and y<196 then m.video:snapshot() end
   seen=seen | (1<<frame)
   if roll~=nil or y<=128 or y>=133 then park() end
   if roll==nil and y==128 then
    board(12,29)
    approach(12,nil)
   end
   step()
   if roll==nil and y==132 then
    assert(u(0xed83)==13,"missing in-flight hit "..u(0xed83))
    assert(u(0xc6ac)==15 and u(0xc6aa)==inFlightSeed,"yellow advanced with a pill falling")
   end
   ticks=ticks-1
   if ticks==0 then
    frame=(frame+1)%8
    ticks=frame==5 and 15 or 7
   end
   if y<225 then assert(u(0xc48d)==y+1,"fall") end
  end
  assert(seen==255,"incomplete spin")
  assert(u(0xc489)==0,"shadow")
 end
 -- Reach the first threshold without writing the countdown. Include
 -- both yellow grids and check an eligible green hit before 15.
 assert(u(0xc6ac)==15,"fresh serve interval")

 w(0xc6aa,seed)
 for i=1,14 do
  local row=({9,12,19})[1+(i-1)%3]
  drop(row,row==9 and 13 or 29,nil,0)
  assert(u(0xc6ac)==15-i and u(0xc6aa)==seed,"progress "..i)
 end
 drop(19,29,nil,0)
 drop(12,29,nil,0)
 assert(u(0xc6ac)==0 and u(0xc6aa)==seed and u(0xc48d)==0,"yellow spent the ready pill")
 drop(9,13,nil,0xa0)
 assert(u(0xc6ac)==15 and u(0xc6aa)==seed,"deferred drop and reset")
 count(3)
 assert(u(0xe27f)==2 and u(0xe23f)==7,"Triple at five must stay at five")
 assert(u(0xc440)~=u(0xc44c) and u(0xc44c)~=u(0xc458),"split angles")
 step(8)
 m.video:snapshot()
 assert(u(0xc4a6)~=u(0xc4aa) and u(0xc4aa)~=u(0xc4ae),"three trajectories")
 -- Check the bonus without a sprite banner during multiball.
 board(-1,0) w(0xed83,1)
 park() place(0,33,143,2) step(4)
 assert(u(0xc706)==1,"missing short Vaus")
 -- On the next complete interval, break 15 itself is orange-red.
 -- Its Triple selection becomes R while three balls are alive.
 for i=1,14 do
  drop(9,13,nil,0)
  assert(u(0xc6ac)==15-i,"second interval "..i)
 end
 w(0xc6aa,((8-83)*205)%256)
 w(0xc704,52) w(0xc462,8)
 drop(6,5,nil,0xf0)
 count(3)
 assert(u(0xc704)==45 and u(0xc462)==7 and sounds[6]==1,"high rank cap")
 assert(u(0xe33f)==0x84 and u(0xe37f)==0xdf,"meter did not fall from max to 45")
 -- At 45 the next drop is due in five contacts with three balls.
 local function remaining(hits,bank)
  assert(u(0xc70c)==bank and u(0xe2bf)==12,"freeze bank "..bank)
  assert(u(0xe2be)==0xe0,"white arrow during Freeze")
  if bank>0 then
   assert(u(0xe5ff)==13 and u(0xe5bf)==2+bank//10 and u(0xe57f)==2+bank%10 and u(0xe53f)>=0x86 and u(0xe53f)<0xc2,"ice count "..bank)
   for i=0,6 do assert(u(0xe4fe-64*i)==0x97,"blue meter "..i) end
  else
   assert(u(0xe5ff)==0x24 and u(0xe4fe)==0x8f and u(0xe37e)==0x4f,"restore RANK and colors")
  end
  assert(u(0xe27f)==2+hits//10 and u(0xe23f)==2+hits%10,"drop count "..hits)
 end
 remaining(5,0)
 drop(3,21,5,0xf8)
 count(3)
 assert(sounds[0x16]==1,"gold sound")
 remaining(6,6)
 m.video:snapshot()
 -- Waiting longer than the previous duration costs nothing.
 for i=1,600 do park() step() end
 remaining(6,6)
 for i=0,2 do place(i,228,117+i*7,12) end
 step(2)
 remaining(3,3)
 m.video:snapshot()
 assert(u(0xc704)==45 and u(0xc6ab)==5 and u(0xc708)==0,"three simultaneous frozen hits")
 drop(3,21,5,0xf8)
 remaining(6,6)
 assert(sounds[0x16]==2,"second gold sound")
 for i=1,6 do
  park() place(0,228,124,12) step(2)
  local due=i==6 and 1 or 0
  assert(u(0xc704)==45 and u(0xc708)==due,"resume with three balls "..i)
  remaining(due==1 and 5 or 6-i,6-i)
 end
 count(3)
 -- All three slots are occupied. Below rank 26 the earned drop waits.
 w(0xc704,25) w(0xc462,6)
 drop(10,13,1,0)
 local held=u(0xc6aa)
 assert(u(0xc6ac)==0 and u(0xc70c)==0,"early Freeze")
 drop(10,13,nil,0)
 assert(u(0xc6ac)==0 and u(0xc6aa)==held,"spent the waiting pill")
 w(0xc704,26)
 drop(10,13,nil,0xf8)
 assert(u(0xc6ac)==15 and u(0xc70c)==6,"Freeze unlock at 26")
 drop(10,13,2,0xf0)
 count(3)
 assert(u(0xc704)==19 and u(0xc462)==6 and sounds[6]==2,"R at 26 with three")
 -- Replenish each empty slot, including a primary ball lost first.
 -- Park the survivors at distinct X positions until the catch.
 for slot=2,0,-1 do
  park() place(slot,248,124,12) step(3)
  count(2)
  -- The native updates at 096B and 08C4 close a primary gap across
  -- two frames. Reference the parked positions after both moves.
  local survivors={}
  for i=0,2 do
   if u(0xc46b+i)~=0 then survivors[#survivors+1]=120+24*i end
  end
  if slot==2 then
   w(0xc704,25)
   drop(10,13,2,0)
   drop(8,13,nil,0)
   assert(u(0xc6ac)==0 and u(0xc6aa)==seed,"lost held two-ball drop")
   w(0xc704,26)
   drop(10,13,nil,0xa0)
  else
   w(0xc704,26)
   drop(10,13,2,0xa0)
  end
  count(3)
  for _,x in ipairs(survivors) do
   local seen=false
   for j=0,2 do
    if math.abs(u(0xc4a6+4*j)-x)<10 then seen=true end
   end
   assert(seen,"survivor lost on refill "..slot.." at "..x)
  end
  assert(u(0xc6ab)==5 and u(0xc70c)==6,"refill preserves freeze")
 end
 park() place(2,248,120,12) step(2)
 count(2)
 w(0xc704,26)
 drop(10,13,1,0xf8)
 drop(10,13,0,0xf0)
 count(2)
 assert(u(0xc704)==19 and u(0xc462)==6 and sounds[6]==3,"R at 26 with two")
 park() place(1,248,124,12) step(2)
 count(1)
 w(0xc704,26)
 drop(8,13,0,0xf0)
 assert(u(0xc704)==19 and sounds[6]==4,"single ball R at 26")
 w(0xc704,26)
 drop(8,13,1,0xf8)
 assert(u(0xc704)==26 and u(0xc70c)==6,"single ball F at 26")
 w(0xc704,25) w(0xc462,6)
 park() step(2)
 assert(u(0xe27f)==2 and u(0xe23f)==8,"both timers reset")
 drop(8,13,1,0xa0)
 count(3)
 assert(u(0xc70c)==6 and u(0xe27f)==2 and u(0xe23f)==8,"Triple must preserve 6")
 for i=1,6 do
  park() place(0,228,124,12) step(2)
  assert(u(0xc708)==(i==6 and 2 or 1),"unexpected move after split on hit "..i)
 end
 -- A banked drop survives repeated hits and ordinary returns before 25.
 w(0xc704,22)
 park() place(2,248,120,12) step(2)
 count(2)
 drop(8,13,2,0)
 assert(u(0xc6ac)==0 and u(0xc6aa)==seed,"not held at two")
 park() place(1,248,124,12) step(2)
 count(1)
 assert(u(0xc707)==2,"missing solo wait")
 for i=1,7 do drop(8,13,nil,0) end
 assert(u(0xc6ac)==0 and u(0xc6aa)==seed,"early D or spent seed")
 for rank=23,24 do
  park() place(0,228,124,12) step(2)
  assert(u(0xc707)==2 and u(0xc704)==rank and u(0xc708)==2,"premature unlock")
  drop(8,13,nil,0)
 end
 park() place(0,228,124,12) step(2)
 assert(u(0xc707)==1 and u(0xc704)==25 and u(0xc708)==3,"solo wall drop")
 drop(12,29,nil,0)
 drop(8,13,nil,0xa0)
 count(3)
 assert(u(0xc704)==25 and u(0xc6aa)==seed,"one ball release at 25")
 -- A simultaneous 3-to-1 waits, but reaching 26 unlocks the full pool.
 park() place(2,248,120,12) place(1,248,124,12) step(2)
 count(1)
 drop(8,13,2,0)
 assert(u(0xc707)==2 and u(0xc6ac)==0,"simultaneous loss")

 park() place(0,228,124,12) step(2)
 assert(u(0xe27f)==2 and u(0xe23f)==4,"two returns before split")
 assert(u(0xc704)==26,"both support pills unlocked")
 drop(8,13,nil,0xa0)
 count(3)
 assert(u(0xe27f)==2 and u(0xe23f)==7,"top up two to five")
 for i=1,5 do
  park() place(0,228,124,12) step(2)
  assert(u(0xc708)==(i==5 and 4 or 3),"late split dropped at "..i)
 end
 assert(u(0xed71)==3 and u(0xc658)==0 and u(0xc659)==0,"life or classic pill")
 print("PASS pills - two 15-break intervals, yellow deferral, no count in flight, eight frames, two-ball hold below 26, released at 26 or after a solo wall drop, D refill in every slot, no D with three, F and R at 26, 52 to 45, six frozen contacts and refresh")
 m:exit()
end
local play=coroutine.create(run)
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<1045 or coroutine.status(play)=="dead" then return end
 local ok,err=coroutine.resume(play)
 if not ok then print("FAILED at",f,err) m:exit() error(err) end
end)
