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
 print("PASS colors - drain before refill, independent boards and colors, green on next P1 serve")
 m:exit()
end
local play=coroutine.create(run)
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(18) end
 if f==756 then dial:set_value(36) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f<1045 or coroutine.status(play)=="dead" then return end
 local ok,err=coroutine.resume(play)
 if not ok then print("FAILED at",f,err) m:exit() error(err) end
end)
