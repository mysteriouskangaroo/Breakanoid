-- Direct cabinet inputs only. Follow the ball using the dial.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f,returns,phase,boosts=0,0,0,0
-- The idle loop at 03C5 polls C435 every 29 cycles. Leave at least
-- 100 polls (about 2.9% of a frame) even on consecutive wall moves.
local idle,minIdle=0,10000
local idleTap=mem:install_read_tap(0xc435,0xc435,"idle",function(_,value)
 if value==0 then idle=idle+1 end
end)
local previousSpeed=4
local last={}
local explosions,played=0,0
-- The native dispatcher stores the accepted effect ID at E883.
local channelTap=mem:install_write_tap(0xe883,0xe883,"enemy_play",function(_,command)
 if f>1024 and command==0x14 then played=played+1 end
end)
local soundTap=mem:install_write_tap(0xe982,0xe991,"enemy_sound",function(_,command)
 if f>1024 and command==0x14 then explosions=explosions+1 end
end)
local function cell(i)
 if i<234 then return u(0xed8b+i) end
 return u(0xc710+i-234)
end
local points={[21]=7,[5]=5,[13]=3,[29]=1}
local earned=0
local hits={}
local function decimal(a)
 return (u(a)>>4)*10+(u(a)&15)
end
local function score()
 return decimal(0xc4d7)*10000+decimal(0xc4d8)*100+decimal(0xc4d9)
end
local low,captured=false,false
-- Compare the lower pattern to the same four-tile phase as the brick
-- field. Check every column on the actual movement frame, including
-- both sides of the seam and the stationary life icons.
local function checkFloor()
 local scroll=u(0xc70b)
 assert(scroll==(-phase)%256,"scroll "..f)
 for x=0,25 do
  local column=0x86+4*((25-x)%3)
  for y=24,28 do
   local p=0xe706+2*y-64*x
   local attr,tile=u(p),u(p+1)
   if y==28 and x<4 then
    assert(attr==0xf9 and tile==0x85-x%2,"life icon "..x)
   elseif y>24 or cell(312+x//2)==0 then
    assert(tile==column+(y+scroll)%4,"seam "..x..","..y.." at "..f)
    if y>=25 then
     local shadow=x==0 or (y==25 and cell(312+(x-1)//2)~=0)
     assert(attr==(shadow and 0x29 or 0xe1),"floor shadow "..x..","..y.." at "..f)
    end
   end
  end
 end
end
local function verifyBoard()
 checkFloor()
 local count=1
 for i=0,324 do
  local a=cell(i)
  local p=0xe706+2*math.floor(i/13)-128*(i%13)
  if a==0 then
   assert(u(p)~=193 and u(p)~=201 and u(p-64)~=193 and u(p-64)~=201,"phantom "..i)
  else
   count=count+1
   if i>=312 then low=true end
   assert(a==(i<52 and 21 or i<104 and 5 or i<156 and 13 or 29),"special "..i)
   local tile=94+math.floor(a/4)*2
   local color=a>=24 and 201 or 193
   assert(u(p)==color and u(p-64)==color and u(p+1)==tile and u(p-63)==tile+1,"tile "..i.." frame "..f)
  end
 end
 assert(u(0xed83)==count,"remaining count "..count.." / "..u(0xed83))
end
emu.register_frame_done(function()
 f=f+1
 if f==1035 or f==1039 then fire:set_value(f==1035 and 1 or 0) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==765 then
  assert(u(0xe39d)==0x73 and u(0xc701)==1)
  m.video:snapshot()
 end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==855 then
  assert(u(0xed83)==105 and u(0xc4e0)==0x10)
  -- GE and T occupy slots 0 and 1. READY uses its native slots.
  local prompt={[0]=0x38,[1]=0x3a,[9]=0x1de,[10]=0x1df,[11]=0x1e0}
  local x=0x5c
  for i=0,15 do
   local a=0xe800+4*i
   if prompt[i] then
    assert(u(a)==176 and u(a+1)==x and u(a+2)*256+u(a+3)==prompt[i],"white prompt "..i)
    x=x+16
   else
    assert(u(a)==0,"unexpected round sprite")
   end
  end
  for i=0,8 do assert(u(0xe52d-64*i)>=0x86,"prompt overwrote background") end
  m.video:snapshot()
 end
 if f==994 then
  assert(u(0xe800)~=176 and u(0xe824)~=176,"prompt still visible")
  assert(u(0xc700)==1 and u(0xed83)==105 and u(0xc462)==4 and u(0xed71)==3)
  for i=0,324 do
   assert((cell(i)~=0)==(i<52 or (i>=104 and i<156)))
  end
  verifyBoard()
  m.video:snapshot()
 end
 if f>1024 then
  assert(idleTap and idle>=100,"idle margin "..idle.." at frame "..f)
  minIdle=math.min(minIdle,idle)
  idle=0
  local y,x=u(0xc4a5),u(0xc4a6)
  if y>0 and y<232 then
   local delta=x-(u(0xc43a)+u(0xc43b))/2-6
   dial:set_value((u(0xc47c)+math.max(-22,math.min(22,delta)))%256)
  end
  assert(u(0xc658)==0 and u(0xc659)==0,"power-up")
  for a=0xc4fe,0xc504,3 do assert(u(a)==0,"enemy") end
  assert(u(0xed71)==3 and u(0xed72)==0 and u(0xed86)==0 and u(0xed8a)==0,"unexpected transition")
  local n=u(0xc704)
  if u(0xc705)==1 then
   if boosts==0 then
    assert(n==returns,"wall moved on a brick")
    local fastHit=false
    for i=0,103 do
     if (last[i]==5 or last[i]==21) and cell(i)==0 then fastHit=true end
    end
    assert(fastHit,"boost without a fast brick")
   end
   boosts=boosts+1
  end
  local speed=(boosts>0 or n>=30) and 7 or 4
  assert(u(0xc462)==speed,"speed "..n.." frame "..f)
  if u(0xc707)==1 then assert(u(0xc43f)==previousSpeed,"motion tier "..f) end
  previousSpeed=speed
  if n==returns then
   for i=0,324 do
    local old=last[i]
    if old and old~=0 and cell(i)==0 then
     earned=earned+points[old]+2*u(0xc706)
     if old==5 or old==21 then assert(boosts>0,"missed boost") end
     hits[old]=true
    end
   end
  end
  if n~=returns then
   assert(score()==earned,"scoring "..score().." expected "..earned.." frame "..f)
   local expected=returns+1
   if boosts>0 then expected=math.max(expected,28) end
   assert(n==expected,"counter "..n)
   local move=n>=48 or (n>=20 and n%2==0) or (n>=8 and n%4==0)
   if move then
    phase=phase+1
    for i=13,324 do assert((cell(i)==0)==(last[i-13]==0),"hole "..i) end
    for i=0,12 do assert((cell(i)==0)==((phase-1)%8<4),"band "..i) end
    verifyBoard()
    if phase==1 then m.video:snapshot() end
    print("shift",phase,n,speed,f)
   end
   returns=n
  end
  assert(soundTap and explosions==phase,"enemy sounds "..explosions.." advances "..phase)
  assert(u(0xc708)==phase,"wrong phase "..n)
  for i=0,324 do last[i]=cell(i) end
  if phase==14 and f%5==0 and not captured then m.video:snapshot() captured=true end
  assert(channelTap and played<=phase and played>=phase-1,"started "..played.." advances "..phase)
  if phase==24 and played==24 then
   assert(n>=48 and boosts>0 and low)
   -- This dial path reaches both fast colors before the end of the test.
   for _,id in ipairs({21,5,13,29}) do assert(hits[id],"missing tier "..id) end
   print("PASS field - 24 advances, 24 enemy sounds, aligned paddle background, video and collision grids, minimum idle polls "..minIdle)
   m:exit()
  end
 end
end)
