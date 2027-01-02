-- The final hit, never a scroll or a drain, owns the extra life and brick bonus.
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
local function run()
 assert(tap and u(0xc700)==1)
 local function score()
  local function dec(p) return (u(p)>>4)*10+(u(p)&15) end
  return dec(0xc4d7)*10000+dec(0xc4d8)*100+dec(0xc4d9)
 end
 local clears=0
 local function last(row,id)
  clears=clears+1
  board(-1,0)
  local i=row*13+6
  w(i<234 and 0xed8b+i or 0xc710+i-234,id)
  w(0xed83,2)
  approach(row)
  for k=1,10 do
   step()
   if u(0xed83)==1 then break end
  end
  assert(u(0xed83)==1 and u(0xc6ae)==1,"clear trigger")
  for _,slot in ipairs({2,5,6,7,8,9,15}) do
   assert(u(0xc47d+slot*4)~=248,"unexpected all-clear banner")
  end
  assert(u(0xc6fc)==clears*0x30 and u(0xc6fd)==0,"permanent bonus")
  assert(u(0xe1ff)==0x4c and u(0xe1bf)==0x4d and u(0xe17f)==0x4e and u(0xe13f)==2+math.min(9,3*clears+u(0xc706)) and u(0xe0ff)==2,"brick bonus indicator")
  assert(u(0xe5ff)==0x24 and u(0xe4ff)==0xbe,"RANK and lamps on last hit")
  assert(u(0xe2bf)==12 and u(0xe6bf)==4+math.min(clears,2),"life and countdown during clear")
  assert(u(0xed71)==3+math.min(clears,2) and u(0xed72)==0,"missing life or stock level clear")
 end
 -- Leave the opening background in place of the removed wall.
 for x=0,25 do
  for y=0,11 do
   local p=0xe706+2*y-64*x
   w(p,0xe1) w(p+1,0x86+4*((25-x)%3)+y%4)
  end
 end
 local function refill(before,after)
  assert(u(0xc704)==before and u(0xed83)==1 and u(0xc6ae)==1,"must wait for paddle")
  local previous=score()
  local spare=u(0xed71)
  local counter=u(0xc6ac)
  local phase=u(0xc70b)
  local sound=sounds[0x14]
  park()
  for i=0,2 do
   if u(0xc46b+i)>0 then place(i,228,117+i*7,12) end
  end
  step(2)
  assert(u(0xed83)==105 and u(0xc6ae)==0,"missing restored wall "..u(0xed83))
  assert(u(0xc704)==after and u(0xc708)==0 and u(0xc6ab)==(u(0xc46d)==1 and 5 or 0) and u(0xc70f)==0,"rank or phase "..u(0xc704))
  assert(u(0xc462)==(after>=5 and 6 or 5),"speed after half")
  assert(score()==previous and spare==u(0xed71) and counter==u(0xc6ac),"lost player state")
  assert(phase==u(0xc70b) and sound==sounds[0x14],"refill marched")
  for i=0,298 do
   local id=i<52 and 21 or (i>=104 and i<156) and 13 or 0
   assert(u(i<234 and 0xed8b+i or 0xc710+i-234)==id,"grid "..i)
   for side=0,1 do
    local p=0xe706+2*(i//13)-64*(2*(i%13)+side)
    if id>0 then
     assert(u(p)==0xc1 and u(p+1)==94+2*(id//4)+side,"brick "..i.." side "..side)
    else
     assert(u(p+1)>=0x86 and u(p+1)<0xc2,"gap "..i)
    end
   end
  end
  m.video:snapshot()
 end
 w(0xc4d8,4) w(0xc4d9,0x99)
 w(0xc704,52) w(0xc462,8) w(0xc708,7)
 w(0xc709,5) w(0xc777,29)
 last(22,29)
 assert(score()==500 and sounds[0x10]==1 and u(0xc48d)==0 and u(0xc6ac)==14,"lower clear")
 for i=1,120 do
  park() step()
  if i==5 then m.video:snapshot() end
  assert(u(0xe5ff)==0x24 and u(0xe4ff)==0xbe and u(0xe2bf)==12,"HUD during clear")
  assert(score()==500 and sounds[0x10]==1,"duplicate bonus")
 end
 refill(52,26)
 assert(u(0xc709)==5 and u(0xc777)==29 and u(0xc6af)==0,"changed player two")
 assert(u(0xe23f)==4,"next drop should take two hits")
 w(0xc704,46) w(0xc462,8) w(0xc708,5)
 w(0xc706,1)
 last(3,21)
 assert(score()==511 and sounds[0x10]==2 and u(0xc6ac)==13,"upper clear plus short bat")
 for i=1,120 do park() step() end
 for _,slot in ipairs({2,5,6,7,8,9,15}) do
  assert(u(0xc47d+slot*4)~=248,"leftover message")
 end
 assert(u(0xe5ff)==0x24 and u(0xe4ff)==0xbe and u(0xe2bf)==12,"uninterrupted rank and countdown")
 refill(46,23)
 assert(u(0xc706)==1 and u(0xe23f)==4,"short paddle or countdown")
 -- A regular hit following the refill advances normally.
 park() place(0,228,124,12) step(2)
 assert(u(0xc704)==24 and u(0xed83)==105 and u(0xc708)==0)
 -- Multiple simultaneous returns after a clear restore exactly one
 -- board, even with Freeze active. Retain the banked returns and all three balls.
 w(0xc704,25) w(0xc462,6)
 last(3,21)
 assert(score()==525 and sounds[0x10]==2 and sounds[0x1e]==1,"third clear")
 w(0xc46c,1) w(0xc46d,1) w(0xc469,2) w(0xc46a,2)
 w(0xc70c,5) w(0xc6ab,2)
 refill(25,12)
 assert(u(0xc70c)==5 and u(0xe5ff)==13 and u(0xe57f)==7 and u(0xe53f)>=0x86 and u(0xe53f)<0xc2 and u(0xe2bf)==12 and u(0xe27f)==2 and u(0xe23f)==7 and u(0xc46c)==1 and u(0xc46d)==1,"freeze or multiball lost")
 w(0xc70c,0) w(0xc46c,0) w(0xc46d,0) w(0xc469,0) w(0xc46a,0)
 -- The last brick falling off cannot pay the bonus.
 board(-1,0)
 w(0xc710+52,29) w(0xed83,2)
 w(0xc704,51)
 -- Let the drain handler see the new single-ball state before contact.
 park() step(2)
 assert(u(0xe23f)==3 and u(0xc6ab)==1)
 place(0,228,124,12) step(3)
 assert(u(0xed83)==1 and score()==525 and sounds[0x10]==2 and sounds[0x1e]==1 and u(0xc6ae)==0,"scroll bonus")
 w(0xc710+52,29) w(0xed83,2)
 place(0,248,124,12) step(3)
 assert(u(0xc710+52)==0 and score()==525 and sounds[0x10]==2 and sounds[0x1e]==1,"loss bonus")
 for frame=1,500 do
  step()
  if u(0xed71)==4 and u(0xc448)>0 and u(0xe5ff)==0x54 then break end
 end
 assert(u(0xed71)==4 and u(0xc448)>0 and u(0xc706)==0,"next life")
 assert(u(0xc6fc)==0x90 and u(0xe13f)==0xcb and u(0xe0ff)==0xc2 and u(0xe6bf)==0xc5,"spares and +90 on next life")
 print("PASS clear - both grids, next-return refill, 52 to 26, 46 to 23, three frozen returns 25 to 12, intact 104 bricks, two extra lives total and three +30 bonuses, separate short bonus and 1UP sound, no scroll or loss award")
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
