-- Hit the Vaus with all three balls on the same update at maximum rank.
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
local function run()
 assert(tap and u(0xc700)==1)
 local idle,minIdle=0,10000
 local meter=mem:install_read_tap(0xc435,0xc435,"idle_polls",function(_,v)
  if v==0 then idle=idle+1 end
 end)
 board(-1,0)
 w(0xed83,1)
 w(0xc707,1) w(0xc704,52) w(0xc462,8)
 w(0xc469,2) w(0xc46a,2)
 w(0xc46c,1) w(0xc46d,1) w(0xc6ab,5)
 for i=1,10 do park() step() end
 for flight=1,10 do
  for i=0,2 do place(i,228,116+i*7,12) end
  for elapsed=1,5 do
   idle=0
   step()
   assert(meter and idle>=100,"idle margin "..idle.." on "..flight.."/"..elapsed)
   minIdle=math.min(minIdle,idle)
   assert(u(0xc708)==flight*3//5 and u(0xc704)==52,"one move per five returns")
   assert(u(0xc70f)==0 and u(0xc6ab)==5-flight*3%5 and (sounds[0x14] or 0)==flight*3//5,"pending moves")
  end
  assert(u(0xc43f)==8 and u(0xc44b)==8 and u(0xc457)==8,"speed tiers")
 end
 local phase=6
 local function hit(rank,advance,credit)
  park() place(0,228,124,12) step(2)
  if advance then phase=phase+1 end
  assert(u(0xc708)==phase and sounds[0x14]==phase,"drop or sound at "..rank)
  local balls=u(0xc46b)+u(0xc46c)+u(0xc46d)
  local wait=math.max(0,(balls==3 and 5 or balls==2 and 4 or 0)-credit)
  assert(u(0xc704)==rank and u(0xc6ab)==wait,"rank "..rank.." wait "..wait.." got "..u(0xc6ab))
  if rank==52 then assert(u(0xe33f)==0xc8 and u(0xe33e)==0x87,"full meter") end
  local base=1
  for _,threshold in ipairs({5,9,13,16,19,22,25,28,31,33,35,37,39,41,43,45,47,49,51}) do
   if threshold>rank then base=threshold-rank break end
  end
  local hits=math.max(base,wait)
  assert(u(0xe2bf)==12 and u(0xe27f)==2+hits//10 and u(0xe23f)==2+hits%10,"hits "..hits.." rank "..rank)
 end
 -- Normal returns count toward the same five as threshold contacts.
 local function delayed(rank,spent)
  for credit=spent+1,4 do hit(rank,false,credit) end
  hit(math.min(rank+1,52),true,0)
 end
 -- Freeze at one return before a speed step. No early acceleration.
 w(0xc704,28) w(0xc462,6) w(0xc70c,6)
 for i=1,6 do
  park() place(0,228,124,12) step(2)
  if i==6 then phase=phase+1 end
  assert(u(0xc704)==28 and u(0xc462)==6 and u(0xc708)==phase and u(0xc70c)==6-i,"held rank and speed")
 end
 hit(29,false,1) hit(30,false,2) delayed(30,2)
 assert(u(0xc462)==7,"rank 29 speed")
 w(0xc704,45)
 hit(46,false,1) delayed(46,1)
 assert(u(0xc462)==8 and u(0xc43f)==8 and u(0xc44b)==8 and u(0xc457)==8,"rank 46 speed for three balls")
 w(0xc704,0) w(0xc462,5)
 for i=1,4 do hit(i,false,i) end
 delayed(4,4)
 -- Three to two at one remaining must not refill the wait.
 w(0xc704,52) w(0xc462,8)
 for credit=1,4 do hit(52,false,credit) end
 park() place(2,248,120,12) step(2)
 assert(u(0xc46d)==0 and u(0xc708)==phase and u(0xe23f)==3,"one left on loss")
 hit(52,true,0)
 for credit=1,3 do hit(52,false,credit) end
 hit(52,true,0)
 hit(52,false,1)
 park() place(1,248,124,12) step(2)
 assert(u(0xc46c)==0 and u(0xc708)==phase and u(0xe23f)==3,"last single ball")
 hit(52,true,0) hit(52,true,0)
 -- At rank 42 the next normal threshold is one return away.
 w(0xc704,42) w(0xc462,7) w(0xc70c,1)
 hit(42,true,0)
 for i=1,30 do park() step() end
 assert(u(0xc708)==phase and u(0xc70f)==0 and sounds[0x14]==phase,"extra move without a return")
 hit(43,true,0)
 assert(u(0xed71)==3,"lost life")
 -- Drain actual slots, including both together. Seed the remaining
 -- protection, independent of how close the rank is to a threshold.
 local function loss(rank,start,left,want,frozen)
  w(0xc704,rank) w(0xc6ab,start) w(0xc70c,frozen or 0)
  w(0xc469,2) w(0xc46a,2) w(0xc46c,1) w(0xc46d,1)
  park() place(2,248,120,12)
  if left==1 then place(1,248,124,12) end
  step(3)
  assert(u(0xc46b)+u(0xc46c)+u(0xc46d)==left and u(0xc708)==phase and u(0xc704)==rank,"drain")
  assert(u(0xe27f)==2+want//10 and u(0xe23f)==2+want%10,"loss rank "..rank.." start "..start.." expected "..want.." got "..(u(0xe23f)-2))
 end
 for _,row in ipairs({{4,5},{5,4},{12,4},{13,3},{30,3},{31,2},{42,2},{50,2},{51,1},{52,1}}) do
  local rank,cap=row[1],row[2]
  loss(rank,5,2,math.max(4,cap))
  loss(rank,5,1,cap)
 end
 for n=1,5 do
  loss(52,n,2,math.min(n,4))
  loss(42,n,1,math.min(n,2))
 end
 loss(52,5,2,6,6)
 loss(52,5,1,3,3)
 -- The same three-to-two-to-one path at rank 42. Drop on the
 -- second contact, despite the next threshold being just one away.
 loss(42,5,2,4)
 park() place(1,248,124,12) step(3)
 assert(u(0xe23f)==4 and u(0xc6ab)==2,"single cap")
 park() place(0,228,124,12) step(2)
 assert(u(0xe23f)==3 and u(0xc708)==phase and u(0xc704)==42,"early march")
 hit(43,true,0)
 -- Thaw with two balls near the first rank boundary. The timer
 -- refills at five below 5, then at four once rank 5 is committed.
 loss(4,5,2,1,1)
 park() place(0,228,124,12) step(2)
 phase=phase+1
 assert(u(0xc708)==phase and u(0xe23f)==7 and u(0xc704)==4,"two-ball early refill")
 for i=1,5 do
  park() place(0,228,124,12) step(2)
  assert(u(0xc708)==phase+i//5 and u(0xe23f)==(i==5 and 6 or 7-i),"two-ball threshold "..i)
 end
 assert(u(0xc704)==5 and u(0xc6ab)==4)
 print("PASS multi - 30 simultaneous returns for six drops, five with three, four with two, capped losses at every tier, rank-only speed and 3/2/1 transitions, minimum idle polls "..minIdle)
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
