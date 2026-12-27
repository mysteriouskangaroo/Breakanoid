-- Direct cabinet inputs only. Follow the ball using the dial.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f,returns,phase,boosts=0,0,0,0
local last={}
local explosions,played=0,0
-- The native dispatcher stores the accepted effect ID at E883.
local channelTap=mem:install_write_tap(0xe883,0xe883,"enemy_play",function(_,command)
 if f>1480 and command==0x14 then played=played+1 end
end)
local soundTap=mem:install_write_tap(0xe982,0xe991,"enemy_sound",function(_,command)
 if f>1480 and command==0x14 then explosions=explosions+1 end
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
local function verifyBoard()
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
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==765 then
  assert(u(0xe41d)==62 and u(0xc701)==1)
  m.video:snapshot()
 end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1450 then
  assert(u(0xc700)==1 and u(0xed83)==105 and u(0xc462)==4 and u(0xed71)==3)
  for i=0,324 do
   assert((cell(i)~=0)==(i<52 or (i>=104 and i<156)))
  end
  verifyBoard()
  m.video:snapshot()
 end
 if f>1480 then
  local y,x=u(0xc4a5),u(0xc4a6)
  if y>0 and y<232 then
   local delta=x-(u(0xc43a)+u(0xc43b))/2-4
   dial:set_value((u(0xc47c)+math.max(-22,math.min(22,delta)))%256)
  end
  assert(u(0xc658)==0 and u(0xc659)==0,"power-up")
  for a=0xc4fe,0xc504,3 do assert(u(a)==0,"enemy") end
  assert(u(0xed71)==3 and u(0xed72)==0 and u(0xed86)==0 and u(0xed8a)==0,"unexpected transition")
  local n=u(0xc704)
  if u(0xc705)==1 then boosts=boosts+1 end
  if n==returns then
   for i=0,324 do
    local old=last[i]
    if old and old~=0 and cell(i)==0 then
     earned=earned+points[old]
     hits[old]=true
    end
   end
  end
  if n~=returns then
   assert(score()==earned,"scoring "..score().." expected "..earned.." frame "..f)
   local expected=returns+1
   if boosts>0 then expected=math.max(expected,28) end
   assert(n==expected,"counter "..n)
   local speed=boosts>0 and 9 or n>=12 and 7 or n>=4 and 6 or 5
   assert(u(0xc462)==speed,"speed "..n)
   local move=n>=48 or (n>=20 and n%2==0) or (n>=8 and n%4==0)
   if move then
    phase=phase+1
    for i=13,324 do assert((cell(i)==0)==(last[i-13]==0),"hole "..i) end
    for i=0,12 do assert((cell(i)==0)==((phase-1)%8<4),"band "..i) end
    verifyBoard()
    print("shift",phase,n,speed,f)
   end
   returns=n
  end
  assert(soundTap and explosions==phase,"enemy sounds "..explosions.." advances "..phase)
  assert(u(0xc708)==phase,"wrong phase "..n)
  for i=0,324 do last[i]=cell(i) end
  if phase==14 and n==40 and f%5==0 and not captured then m.video:snapshot() captured=true end
  assert(channelTap and played<=phase and played>=phase-1,"started "..played.." advances "..phase)
  if phase==24 and played==24 then
   assert(n>=48 and boosts>0 and low)
   for id in pairs(points) do assert(hits[id],"missing tier "..id) end
   print("PASS field - 24 advances, 24 enemy sounds, complete video and collision grids")
   m:exit()
  end
 end
end)
