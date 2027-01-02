-- Direct cabinet inputs only. Follow the ball using the dial.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f,returns,phase=0,0,0
-- The idle loop at 03C5 polls C435 every 29 cycles. Leave at least
-- 100 polls (about 2.9% of a frame) even on consecutive wall moves.
local idle,minIdle=0,10000
local idleTap=mem:install_read_tap(0xc435,0xc435,"idle",function(_,value)
 if value==0 then idle=idle+1 end
end)
local previousSpeed,previousN=5,nil
local pillY,pillID=0,0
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
-- both sides of the seam and the stationary life icon and count.
local function checkFloor()
 -- Score alone must never change the floor.
 local scene,left=u(0xc6a7),u(0xc6a8)
 assert(scene==0 and left==0,"unexpected scene")
 local base=({0x86,0x92,0xa2,0xb2})[scene+1]
 local color=({0xe1,0xe9,0xe9,0xf1})[scene+1]
 local scroll=u(0xc70b)
 assert(scroll==(-phase)%256,"scroll "..f)
 for x=0,25 do
  local column=base+4*((25-x)%(scene==0 and 3 or 4))
  for y=22,28 do
   local p=0xe706+2*y-64*x
   local attr,tile=u(p),u(p+1)
   if y==28 and x<2 then
    assert(attr==0xf9 and tile==0x85-x%2,"life icon "..x)
   elseif y==28 and x==2 then
    assert((attr==0xe0 or attr==0xe8 or attr==0xf1) and
     tile==(attr==0xf1 and 0xc2 or 2)+u(0xed71)-1,"spares "..f.." tile "..tile)
   elseif y==28 and x>=5 and x<=7 then
    local bank=u(0xc70c)
    if bank==0 then
     assert(attr==(u(0xe6be)|7) and tile==(attr==0xf7 and 0x54 or 0x24)+x-5,"RANK "..x.." frame "..f)
    else
     local label={11,bank//10,bank%10}
     assert(attr==u(0xe6be) and tile==(attr==0xf1 and 0xc2 or 2)+label[x-4],"ice counter")
    end
   elseif y==28 and x>=9 and x<=16 then
    local colors={0x8f,0xa7,0xa7,0xa7,0x4f,0x4f,0x4f,0x87}
    local first=({1,5,13,21,29,35,41,46})[x-8]
    local hue=u(0xc70c)>0 and 0x97 or colors[x-8]
    assert((attr&7)==7 and attr==(u(0xc704)<first and 0xbf or hue),"rank meter "..x)
   elseif y==28 and x==18 then
    assert(tile==(attr==0xf1 and 0xcc or 12) and attr==u(0xe27e),"white drop arrow")
   elseif y==28 and x>=19 and x<=20 then
    local grey=attr==0xf1
    local glyph=tile-(grey and 0xc2 or 2)
    assert(grey or attr==0xe0 or attr==0xe8,"counter palette")
    assert(glyph>=0 and glyph<=9,"counter digit")
   elseif y==28 and x>=21 and u(0xc706)==1 then
    if x<=23 then assert(attr==0x9f and tile==0x4c+x-21,"bonus brick")
    else assert(tile==(attr==0xf1 and 0xc2 or 2)+(x==24 and 1 or 0),"temporary +10") end
   elseif y>22 or cell(286+x//2)==0 then
    local match=tile==column+(y+scroll)%4
    local rowColor=color
    if not match and left>0 and y>=29-left//2 then
     local old=(scene+3)%4
     local oldBase=({0x86,0x92,0xa2,0xb2})[old+1]
     rowColor=({0xe1,0xe9,0xe9,0xf1})[old+1]
     match=tile==oldBase+4*((25-x)%(old==0 and 3 or 4))+(y+scroll)%4
    end
    assert(match,"seam "..x..","..y.." at "..f.." scene "..scene.." tile "..tile)
    if y>=23 then
     local shadow=x==0 or (y==23 and cell(286+(x-1)//2)~=0)
     local expected=shadow and rowColor-0xb8 or rowColor
     local incoming=shadow and color-0xb8 or color
     assert(attr==expected or (left>0 and y>=29-left//2 and attr==incoming),
      "floor shadow "..x..","..y.." at "..f.." got "..attr.." expected "..expected)
    end
   end
  end
 end
end
local function verifyBoard()
 checkFloor()
 local count=1
 for i=0,298 do
  local a=cell(i)
  local p=0xe706+2*math.floor(i/13)-128*(i%13)
  if a==0 then
   assert(u(p)~=193 and u(p)~=201 and u(p-64)~=193 and u(p-64)~=201,"phantom "..i)
  else
   count=count+1
   if i>=286 and not low then low=true m.video:snapshot() end
   assert(a==(i<52 and 21 or i<104 and 5 or i<156 and 13 or 29),"special "..i)
   local tile=94+math.floor(a/4)*2
   local color=a>=24 and 201 or 193
   assert(u(p)==color and u(p-64)==color and u(p+1)==tile and u(p-63)==tile+1,"tile "..i.." frame "..f)
  end
 end
 assert(u(0xed83)==count,"remaining count "..count.." / "..u(0xed83))
end
local frozen=0
emu.register_frame_done(function()
 f=f+1
 -- Use a single-ball path through all four colors and the row-23 limit.
 -- The launch frame seeds the route through all four scoring colors.
 if f==1048 or f==1052 then fire:set_value(f==1048 and 1 or 0) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==777 then
  assert(u(0xe6a6)==0xc0 and u(0xc701)==4)
  m.video:snapshot()
 end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 -- At the first GET READY frame, throughout the jingle and until launch.
 if (u(0xe800)==176 and u(0xe803)==0x38) or (f>=855 and f<=994) then
  assert(u(0xe73f)==0x85 and u(0xe6bf)==4 and u(0xe5ff)==0x24,"ready lives and RANK "..f)
  for x=9,16 do
   local empty=({0xa0,0x2d,0x28,0xda,0x2d,0x28,0xdb,0x84})[x-8]
   assert(u(0xe73f-64*x)==empty,"ready meter "..f)
  end
  assert(u(0xe2bf)==12 and u(0xe27f)==2 and u(0xe23f)==7,"ready countdown "..f)
 end
 if f==855 then
  assert(u(0xc47b)&32==0,"menu graphics bank leaked into play")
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
  assert(u(0xc700)==1 and u(0xed83)==105 and u(0xc462)==5 and u(0xed71)==3)
  for i=0,298 do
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
  assert(u(0xc658)==0 and u(0xc659)==0,"Classic power-up")
  for a=0xc4fe,0xc504,3 do assert(u(a)==0,"enemy") end
  assert(u(0xed71)==3 and u(0xed72)==0 and u(0xed86)==0 and u(0xed8a)==0,"unexpected transition")
  local n=u(0xc704)
  local reduced=pillY>=225 and pillY<236 and pillID==0xf0 and u(0xc48d)==0
  pillY,pillID=u(0xc48d),u(0xc663)
  if reduced then
   returns=math.max(0,math.min(returns,52)-7)
  end
  -- A shaded floor tile needs a wall or a live brick above and to its left.
  if u(0xc708)~=phase or u(0xed83)~=previousN then
   for y=0,23 do
    for x=0,25 do
     if y==23 or cell(y*13+x//2)==0 then
      local dark=x==0 or y==0 or cell((y-1)*13+(x-1)//2)~=0
      assert((u(0xe706+2*y-64*x)<0x80)==dark,"shadow at "..x..","..y.." frame "..f)
     end
    end
   end
   previousN=u(0xed83)
  end
  -- Thaw moves the wall on the last protected return without
  -- spending rank. Keep the board and sound checks for that move.
  local thaw=frozen==1 and u(0xc70c)==0
  frozen=u(0xc70c)
  if thaw then assert(n==returns,"thaw changed rank") end
  local advanced=thaw or n~=returns or (n==52 and u(0xc708)~=phase)
  local move=advanced and (thaw or n>=52 or (n>31 and n%2==1)
    or (n>=16 and n<=31 and (n-16)%3==0)
    or n==5 or n==9 or n==13)
  local speed=n>=46 and 8 or n>=29 and 7 or n>=5 and 6 or 5
  assert(u(0xc462)==speed,"speed "..n.." frame "..f)
  if u(0xc707)~=0 then assert(u(0xc43f)==(reduced and speed or previousSpeed),"motion tier "..f) end
  previousSpeed=speed
  if not advanced then
   for i=0,298 do
    local old=last[i]
    if old and old~=0 and cell(i)==0 then
     earned=earned+points[old]+u(0xc706)
     hits[old]=true
    end
   end
  end
  if advanced then
   assert(score()==earned,"scoring "..score().." expected "..earned.." frame "..f)
   assert(n==math.min(returns+(thaw and 0 or 1),52),"counter "..n)
   if move then
    phase=phase+1
    for i=13,298 do assert((cell(i)==0)==(last[i-13]==0),"hole "..i) end
    for i=0,12 do assert((cell(i)==0)==((phase-1)%8<4),"band "..i) end
    verifyBoard()
    if phase==1 then m.video:snapshot() end
    print("shift",phase,n,speed,f)
   end
   returns=n
  end
  assert(soundTap and explosions==phase,"enemy sounds "..explosions.." advances "..phase)
  assert(u(0xc708)==phase,"wrong phase "..n)
  for i=0,298 do last[i]=cell(i) end
  if phase==14 and f%5==0 and not captured then m.video:snapshot() captured=true end
  assert(channelTap and played<=phase and played>=phase-1,"started "..played.." advances "..phase)
  if phase>=24 and played==phase and n==52 and low then
   assert(n>=52 and low)
   -- This dial path reaches all four colors before the end of the test.
   for _,id in ipairs({21,5,13,29}) do assert(hits[id],"missing tier "..id) end
   print("PASS field - "..phase.." advances and enemy sounds, aligned paddle background, video and collision grids, minimum idle polls "..minIdle)
   m:exit()
  end
 end
end)
