-- Verify the floor, lighting, opening bands and HUD throughout each change.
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
local function approach(row,x)
 w(0xc707,1)
 place(0,39+8*row,x or 124,2)
end
local function clearLast(scene)
 board(-1,0)
 w(0xed8b+3*13+6,21) w(0xed83,2)
 approach(3)
 for k=1,10 do
  step()
  if u(0xed83)==1 then break end
 end
 assert(u(0xed83)==1 and u(0xc6ae)==1,"pending refill")
 for k=1,60 do
  park() step()
  assert(u(0xc6a7)==scene and u(0xc6a8)==0,"early color change")
 end
end
local function checkTiles(scene,left)
 local base=({0x86,0x92,0xa2,0xb2})[scene+1]
 local color=({0xe1,0xe9,0xe9,0xf1})[scene+1]
 local icons=0
 local painted=29-left//2
 local spares=tostring(u(0xed71)-1)
 for x=0,25 do
  local column=base+4*((25-x)%(scene==0 and 3 or 4))
  for y=0,28 do
   local p=0xe706+2*y-64*x
   local attr,tile=u(p),u(p+1)
   local i=y*13+x//2
   local id=0
   if i<234 then id=u(0xed8b+i) elseif i<299 then id=u(0xc710+i-234) end
   if id~=0 then
    assert(tile==94+2*(id//4)+x%2 and attr==(id==29 and 201 or 193),"brick "..i.." frame "..f)
   elseif y==28 and x<2 then
    assert(attr==0xf9 and tile==0x85-x%2,"life icon")
    icons=icons+1
   elseif y==28 and x>=2 and x<2+#spares then
    assert((attr==0xe0 or attr==0xe8 or attr==0xf1) and
     tile==(attr==0xf1 and 0xc2 or 2)+tonumber(spares:sub(x-1,x-1)),"spares "..f.." tile "..tile)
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
   elseif y==28 and x>=21 and u(0xc6fc)>0 then
    if x<=23 then assert(attr==0x9f and tile==0x4c+x-21,"bonus brick")
    else assert(tile==(attr==0xf1 and 0xc2 or 2)+(x==24 and u(0xc6fc)//16 or 0),"permanent bonus") end
   else
    assert(tile>=0x86 and tile<0xc2,"black or stale tile at "..x..","..y)
    if y<painted then
     local expected=column+(y+u(0xc70b))%4
     assert(tile==expected and (attr==color or attr==color-0xb8),"pattern "..x..","..y.." frame "..f)
     if y>=24 then assert(attr==(x==0 and color-0xb8 or color),"floor lighting "..x..","..y.." frame "..f) end
    end
   end
  end
 end
 assert(icons==2)
end
local function run()
 assert(tap)
 local holds=0
 for clear=1,10 do
  local scene=math.min(clear-1,3)
  local target=math.min(clear,3)
  checkTiles(scene,0)
  if clear<=4 then m.video:snapshot() end
  -- Remove the other bricks from the test pattern before the final collision.
  local base=({0x86,0x92,0xa2,0xb2})[scene+1]
  local color=({0xe1,0xe9,0xe9,0xf1})[scene+1]
  for x=0,25 do
   for y=0,22 do
    local p=0xe706+2*y-64*x
    w(p,(x==0 or y==0) and color-0xb8 or color)
    w(p+1,base+4*((25-x)%(scene==0 and 3 or 4))+(y+u(0xc70b))%4)
   end
  end
  if clear==9 then
   -- At +80 the ceiling adds only ten. The permanent balance stays at 80.
   board(-1,0)
   place(0,33,143,2) step(4)
   assert(u(0xc706)==1 and u(0xe23f)==0xc7 and u(0xe13f)==0xcb and u(0xc6fc)==0x80,"short Vaus cap")
  end
  local function score()
   local function dec(a) return (u(a)>>4)*10+(u(a)&15) end
   return dec(0xc4d7)*10000+dec(0xc4d8)*100+dec(0xc4d9)
  end
  local before=score()
  clearLast(scene)
  local bonus=math.min(9,clear-1+2*u(0xc706))
  assert(score()-before==7+bonus,"blue award on clear "..clear)
  assert(u(0xc6fc)==math.min(clear,9)*16 and u(0xc6fe)==0 and u(0xed71)==3+clear,"bonus cap or missing life "..clear)
  if clear==8 or clear==10 then m.video:snapshot() end
  place(0,228,124,12) step(2)
  assert(u(0xc6a7)==target and u(0xed83)==105,"return "..clear)
  local left=u(0xc6a8)
  if clear<=3 then
   assert(left>=56 and left<=58,"missing transition")
   local hold=false
   for i=1,90 do
    checkTiles(target,left)
    local row=29-left//2
    local near=row==17 and not hold and left%2==0
    local y=near and 160 or row<17 and 208 or 130
    place(0,y,124,2) step()
    local after=u(0xc6a8)
    if near then
     assert(after==left,"painted through ball")
     holds=holds+1 hold=true
    else
     assert(after==left-1,"wipe timing "..left.." to "..after)
    end
    left=after
    if left==0 then break end
   end
  end
  assert(left==0 and u(0xc6a7)==target,"unfinished or repeated change")
  checkTiles(target,0)
 end
 assert(holds==3 and u(0xc6fc)==0x90 and sounds[0x10]==10,table.concat({holds,u(0xc6fc),sounds[0x10] or 0},","))
 print("PASS fade - ten all-clears, combined +90 cap including short Vaus, three changes on return, paused near ball, permanent red")
 m:exit()
end
local play=coroutine.create(run)
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 then dial:set_value(18) end
 if f==756 then dial:set_value(36) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<1045 or coroutine.status(play)=="dead" then return end
 local ok,err=coroutine.resume(play)
 if not ok then print("FAILED at",f,err) m:exit() error(err) end
end)
