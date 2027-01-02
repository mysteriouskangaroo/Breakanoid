-- Miss the first return after a clear, then switch players twice.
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
local function grid() return u(0xed88)+256*u(0xed89) end
local function board(row,id)
 local base=grid()
 local low=u(0xed6f)==5 and 0xc710 or 0xc777
 for i=0,298 do
  local p=i<234 and base+i or low+i-234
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
 w(grid()+3*13+6,21) w(0xed83,2)
 approach(3)
 for k=1,10 do
  step()
  if u(0xed83)==1 then break end
 end
 assert(u(0xed83)==1 and u(u(0xed6f)==5 and 0xc6ae or 0xc6af)==1,"pending refill")
 for k=1,60 do
  park() step()
  assert(u(0xc6a7)==scene and u(0xc6a8)==0,"early color change")
 end
end
local function run()
 w(0xc708,7)
 clearLast(0)
 assert(u(0xed71)==4)
 local function drain(player)
  place(0,248,124,12)
  for i=1,600 do
   step()
   if u(0xed6f)==player and u(0xed83)==105 and u(0xc448)>0 and u(0xc4a5)==0 then return end
  end
  error("no restored serve for "..player.." count "..u(0xed83))
 end
 drain(7)
 assert(u(0xc6a7)==0 and u(0xc6a8)==0 and u(0xe50f)==0x8e,"second player's board")
 assert(u(0xc708)==0 and u(0xc6ae)==0 and u(0xc6fc)==0x30 and u(0xc6fd)==0,"refill state")
 drain(5)
 assert(u(0xed71)==3 and u(0xc6a7)==1 and u(0xc6a8)==0 and u(0xe50f)==0x96,"player one green")
 for i=0,233 do
  assert(u(0xed8b+i)==(i<52 and 21 or (i>=104 and i<156) and 13 or 0),"opening grid "..i)
 end
 m.video:snapshot()
 -- Spend lives between all-clears, so a cap on lives in hand would fail.
 -- P1 has earned one and P2 has earned none. Both should reach two.
 local function clearTurn(player,prior)
  assert(u(0xed6f)==player and u(0xc6a7)==prior,"wrong turn or scene")
  local lives=u(0xed71)
  local active=player==5 and 0xc6fc or 0xc6fd
  local other=player==5 and 0xc6fd or 0xc6fc
  local parked=u(other)
  clearLast(prior)
  assert(u(0xed71)==lives+(prior<2 and 1 or 0),"extra life after loss "..player.." clear "..(prior+1))
  assert(u(active)==math.min(prior+1,3)*0x30 and u(other)==parked,"player bonus")
 end
 clearTurn(5,1)
 drain(7) clearTurn(7,0)
 drain(5) clearTurn(5,2)
 drain(7) clearTurn(7,1)
 drain(5) clearTurn(5,3)
 drain(7) clearTurn(7,2)
 print("PASS colors - alternating players, green on next P1 serve, two lifetime awards each across drains, independent bonuses and colors")
 m:exit()
end
local play=coroutine.create(run)
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f<1045 or coroutine.status(play)=="dead" then return end
 local ok,err=coroutine.resume(play)
 if not ok then print("FAILED at",f,err) m:exit() error(err) end
end)
