-- Real Speed Mode contacts and pickups. Seed the target row and
-- approach to control which bricks break, without writing pill state.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local f,shots=0,0
local tap=mem:install_write_tap(0xe982,0xe991,"laser",function(_,v)
 if f>=1500 and v==6 then shots=shots+1 end
end)
local function step(n)
 for i=1,n or 1 do
  -- Keep roaming enemies out of the scripted ball and laser lanes.
  w(0xef64,0)
  for a=0xc4fe,0xc504,3 do w(a,0) end
  coroutine.yield()
 end
end
local function balls()
 return u(0xc46b)+u(0xc46c)+u(0xc46d)
end
local function place(i,y,x,angle)
 local p,q=0xc4a5+4*i,0xc43d+12*i
 w(p,y) w(p+1,x) w(q+9,y) w(q+10,x)
 w(q+3,angle) w(q+6,0) w(q+11,0)
end
local function park()
 for i=0,2 do
  if u(0xc46b+i)~=0 then place(i,175,106+32*i,2) end
 end
end
local function wait(n)
 for i=1,n do park() step() end
end
local function board(id)
 for i=0,233 do w(0xed8b+i,i//13==7 and id or 0) end
 w(0xed83,14)
end
local function hit(id)
 board(id)
 park()
 place(0,95,124,2)
 step(5)
 assert(u(0xed71)==3 and u(0xc6cb)==1,"life or timer")
end
local faces={[2]=0x31,[3]=0x11,[6]=0x41,[1]=0x21}
local function preview(id)
 for i=1,4 do assert(u(0xe27e-64*(i-1))==0xe0 and u(0xe27f-64*(i-1))==15+i,"NEXT label") end
 assert(u(0xe13f)==faces[id] and u(0xe0ff)==faces[id]-1,"preview "..id.." got "..u(0xe13f))
end
local function drop(id)
 preview(id)
 hit(1)
 assert(u(0xed83)==13 and u(0xc658)==128+id,"wrong drop "..id.." got "..u(0xc658))
 assert(u(0xc4a1)>=80 and u(0xc4a1)<86 and u(0xc4a2)==120,"drop position")
end
local function catch(id)
 local n=balls()
 local power=id==6 and u(0xc659) or id
 for k=1,160 do
  if u(0xc4a1)==0 then break end
  assert(balls()==n,"pills clobbered balls")
  park() step()
  if u(0xc4a1)==140 then m.video:snapshot() end
 end
 assert(u(0xc4a1)==0 and u(0xc659)==power and u(0xc658)==power,"catch "..id.." active "..u(0xc659))
 wait(2)
 assert(balls()==(id==6 and 3 or n),"count after "..id)
end
local function ammo(n)
 if n==0 then
  for x=11,17 do
   local p=0xe73e-64*x
   assert(u(p)==0xe1 and u(p+1)==0x86+4*((25-x)%3),"laser floor "..x)
  end
  return
 end
 assert(u(0xe47e)==0x9b and u(0xe47f)==0x21 and u(0xe43e)==0x9b and u(0xe43f)==0x20,"laser icon")
 assert(u(0xe3fe)==0xe7 and u(0xe3ff)==0x2e,"times symbol")
 for i=0,3 do
  local p=0xe3be-64*i
  assert(u(p)==0xe0 and u(p+1)==2+math.floor(n/10^(3-i))%10,"ammo "..n.." digit "..i.." tile "..u(p+1))
 end
end
local function run()
 assert(tap and u(0xc6ca)==1 and u(0xc6cb)==1 and balls()==1)
 ammo(0)
 preview(2)
 hit(255)
 assert(u(0xc658)==0 and u(0xc6d1)==0 and u(0xed83)==14,"gold emitted")
 hit(7)
 assert(u(0xc658)==0 and u(0xc6d1)==0 and u(0xed83)==14,"first silver hit")
 assert(u(0xed8b+7*13+6)==3,"silver damage")
 park() place(0,95,124,2) step(5)
 assert(u(0xed83)==13 and u(0xc658)==130 and u(0xc6d1)==1,"final silver")
 local y=u(0xc4a1)
 hit(2)
 assert(u(0xed83)==13 and u(0xc658)==130 and u(0xc6d1)==1 and u(0xc4a1)==y+5,"overlapping drop")
 catch(2)
 wait(45)
 assert(u(0xc465)==2,"extend")
 drop(3) catch(3)
 wait(45)
 drop(6) catch(6)
 assert(u(0xc469)==2 and u(0xc46a)==2 and u(0xc465)==3,"triple keeps Sticky")
 drop(1) catch(1)
 assert(u(0xc6fc)==0x10,"initial ammo")
 wait(48)
 ammo(10) preview(2) m.video:snapshot()
 -- Fire faster than the two volley slots can clear. Ten requests
 -- must reach the sound queue, with neither dry presses nor an eleventh.
 board(0)
 for k=1,420 do
  fire:set_value(k%4==1 and 1 or 0)
  wait(1)
  local left=10-shots
  assert(shots<=10 and u(0xc6fc)==(left//10)*16+left%10,"volley "..shots.." left "..u(0xc6c4))
  ammo(left)
  if k==50 or k==85 then m.video:snapshot() end
  assert(balls()==3,"lost ball during laser")
 end
 fire:set_value(0)
 assert(shots==10 and u(0xc659)==0 and u(0xc465)==0,"laser expiry "..shots)
 drop(2) catch(2)
 wait(50)
 assert(u(0xc465)==2 and balls()==3,"multiball extend")
 drop(3) catch(3)
 wait(50)
 assert(u(0xc465)==3 and balls()==3,"multiball sticky")
 -- Two balls stick at different points, with the third still moving.
 park() place(0,228,116,12) place(1,228,132,12) step(3)
 assert(u(0xc448)>0 and u(0xc454)>0 and u(0xc460)==0,"two holds")
 local gap=u(0xc4aa)-u(0xc4a6)
 assert(gap~=0,"collapsed holds")
 dial:set_value((u(0xc47c)+5)%256) step(3)
 assert(u(0xc4aa)-u(0xc4a6)==gap,"sticky offsets")
 dial:set_value((u(0xc47c)-5)%256)
 local movingY,movingAngle=u(0xc4ad),u(0xc458)
 local function releaseAll()
  fire:set_value(1) step() fire:set_value(0) step()
  assert(u(0xc448)==0 and u(0xc454)==0 and u(0xc460)==0,"one edge releases every hold")
  assert(balls()==3 and u(0xc659)==3 and u(0xc6cb)==1,"retained Sticky and clock")
  step(4)
  for i=0,2 do assert(u(0xc4a5+4*i)<228,"ball still parked "..i) end
 end
 releaseAll()
 assert(u(0xc4ad)<movingY and u(0xc458)==movingAngle,"free ball was redirected")
 -- Separate catch frames produce distinct timeouts. The first should
 -- expire alone, then one button press should release all three.
 park() place(0,228,116,12) step(3)
 place(1,228,124,12) step(3)
 place(2,228,132,12) step(3)
 assert(u(0xc448)>0 and u(0xc454)>u(0xc448) and u(0xc460)>u(0xc454),"three staggered holds")
 w(0xc448,1) step(2)
 assert(u(0xc448)==0 and u(0xc454)>0 and u(0xc460)>0,"timeout released other holds")
 place(0,228,116,12) step(3)
 assert(u(0xc448)>0 and u(0xc454)>0 and u(0xc460)>0,"three holds before fire")
 releaseAll()
 wait(5)
 preview(1)
 assert(u(0xc6d1)==2,"preview advanced cursor")
 drop(1)
 assert(u(0xc6d1)==0,"D skip failed")
 catch(1)
 assert(u(0xc6fc)==0x10,"refill ammo")
 wait(50)
 ammo(10) preview(2)
 -- A laser break can emit the next pill even with three balls out.
 -- Both beams may hit on the same update. Only one pill can appear.
 board(1)
 fire:set_value(1) wait(2) fire:set_value(0)
 for i=1,50 do
  wait(1)
  if u(0xc658)==130 then break end
 end
 assert(shots==11 and u(0xc6c4)==9 and u(0xc658)==130 and u(0xc6d1)==1,"laser drop")
 assert(u(0xc65d)==0xc6 and u(0xc65e)==0xc6 and balls()==3,"laser sprite conflict")
 ammo(9) m.video:snapshot()
 catch(2) wait(50)
 ammo(9) m.video:snapshot()
 drop(3) catch(3) wait(50)
 preview(1)
 park() place(1,248,132,12) step(3)
 assert(balls()==2,"drain one")
 preview(6)
 drop(6) catch(6)
 assert(u(0xc6d1)==3 and balls()==3,"two to three")
 preview(1)
 ammo(9)
 drop(1) catch(1)
 wait(40)
 ammo(19) m.video:snapshot()
 assert(u(0xc6fc)==0x19 and u(0xc6fd)==0,"accumulated supply")
 assert(u(0xed71)==3 and u(0xed72)==0,"end state")
 print("PASS speedpills - final silver, gold excluded, single drop, E C D L, ten volleys, numeric supply, 9 banked then 19 on next L, one press releases two and three Sticky catches, independent expiry, preview, D skip and refill")
 m:exit()
end
local play=coroutine.create(run)
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 then dial:set_value(68) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<1500 or coroutine.status(play)=="dead" then return end
 local ok,err=coroutine.resume(play)
 if not ok then print("FAILED",f,err) m:exit() error(err) end
end)
