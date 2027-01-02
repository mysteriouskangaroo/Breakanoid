-- Seed brick contacts, pill cursor and clear boundaries. Exercise the
-- native pickup, transition, manual serve, laser and ball slot code.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local f,queued,played=0,0,0
local queue=mem:install_write_tap(0xe982,0xe991,"extra_life",function(_,cmd)
 if f>=1500 and cmd==0x10 then queued=queued+1 end
end)
local audio=mem:install_write_tap(0xe883,0xe883,"extra_life_play",function(_,cmd)
 if f>=1500 and cmd==0x10 then played=played+1 end
end)
local function step(n)
 for j=1,n or 1 do
  w(0xef64,0)
  for a=0xc4fe,0xc504,3 do w(a,0) end
  coroutine.yield()
 end
end
local function balls() return u(0xc46b)+u(0xc46c)+u(0xc46d) end
local function place(i,y,x,angle)
 local p,q=0xc4a5+4*i,0xc43d+12*i
 w(p,y) w(p+1,x) w(q+9,y) w(q+10,x)
 w(q+3,angle) w(q+6,0) w(q+11,0)
end
local function park()
 for i=0,2 do
  if u(0xc46b+i)~=0 then place(i,180,106+32*i,2) end
 end
end
local function wait(n)
 for i=1,n do park() step() end
end
local function pickup(index,id)
 w(0xc6d1,index)
 for i=0,233 do w(0xed8b+i,i//13==7 and 1 or 0) end
 w(0xed83,14)
 park() place(0,95,124,2) step(5)
 assert(u(0xc658)==128+id,"expected pill "..id.." got "..u(0xc658))
 local before=u(0xc659)
 local ammo=u(0xc6fc)
 w(0xc4a1,225) w(0xc4a2,120)
 wait(3)
 local want=id==6 and before or id
 assert(u(0xc659)==want and u(0xc658)==want,"equipped power after "..id)
 if id==6 then
  assert(balls()==3 and u(0xc465)==before and u(0xc6fc)==ammo,"D removed power or ammo")
 end
 wait(70) -- Retract Extend before deploying Laser.
 assert(u(0xc465)==want,"paddle transition "..want.." got "..u(0xc465))
end
local function lose(i)
 park() place(i,248,128,12) step(3)
end
local function clear(power,n,boss)
 local lives,ammo=u(0xed71),u(0xc6fc)
 local round=boss and 31 or u(0xed72)
 local start=queued
 assert(played==start and balls()==n and u(0xc659)==power,"entry state")
 w(0xc6d1,2)
 w(0xed72,round) w(0xed83,0)
 for i=1,360 do
  step()
  if u(0xed72)==round+1 and u(0xc448)>0 and u(0xc4a5)==228 then break end
 end
 step(48)
 assert(u(0xed72)==round+1 and u(0xed71)==lives+1,"life")
 assert(queued==start+1 and played==queued,"1UP requests "..queued.." starts "..played)
 if boss then
  power,n=0,1
  assert(u(0xc6c4)==0 and u(0xc708)==0 and u(0xc709)==0,"boss carry state")
  assert(u(0xe47f)~=0x21,"boss laser display")
 end
 assert(u(0xc659)==power and u(0xc465)==power and u(0xc658)==power,"restore "..power)
 assert(u(0xc448)>0 and u(0xc6cb)==0 and balls()==1 and u(0xc6b2)==0,"parked")
 assert(u(0xc6fc)==ammo and u(0xc6d1)==2,"ammo and sequence")
 if power==2 then assert(u(0xc43a)-u(0xc43b)==32,"extended width") end
 if power==1 then assert(u(0xc6c4)==ammo and u(0xe47f)==0x21,"laser balance") end
 if boss then
  assert(u(0xe13f)~=0x21 and u(0xe13f)~=0x41,"boss NEXT")
 else
  assert(u(0xe13f)==(n==3 and 0x21 or 0x41),"D preview before release")
 end
 m.video:snapshot()
 fire:set_value(1) step(2) fire:set_value(0) step(3)
 assert(u(0xc6cb)==1 and u(0xc448)==0 and balls()==n,"release count "..balls().." expected "..n)
 assert(u(0xc6fc)==ammo and u(0xc708)==0,"launch spent ammo or left a pending split")
 local angles={}
 for i=0,n-1 do
  local a=u(0xc440+12*i)
  assert(not angles[a] and u(0xc4a5+4*i)<228,"launch trajectories")
  angles[a]=true
 end
 m.video:snapshot()
end
local function run()
 assert(queue and audio and u(0xc6ca)==1)
 pickup(0,2) pickup(2,6)
 clear(2,3)
 -- Effective D becomes L without changing the cursor before a break.
 pickup(2,1)
 assert(u(0xc6d1)==0 and u(0xc6fc)==0x10,"skip D with three")
 lose(1)
 pickup(2,6)
 lose(2)
 clear(1,2)
 fire:set_value(1) wait(2) fire:set_value(0)
 assert(u(0xc6fc)==9,"first real volley")
 wait(48)
 pickup(1,3) pickup(2,6)
 lose(2) lose(1)
 clear(3,1)
 place(0,228,124,12) step(3)
 assert(u(0xc448)>0 and u(0xc6cb)==1,"carried Sticky failed to catch")
 fire:set_value(1) step(3) fire:set_value(0) step(2)
 pickup(3,1) pickup(2,6)
 -- Advance into the actual DOH task with a laser and three balls.
 clear(1,3,true)
 assert(queued==4 and played==4,"extra sound")
 print("PASS carry - D preserves E C L, three/two/one on release, preview, laser launch and volley, sticky catch, bare boss, four 1UP sounds")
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
