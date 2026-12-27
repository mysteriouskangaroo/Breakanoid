-- Play one qualifying game in each mode. Seed only the score, last ball
-- and bonus threshold. The original ranking code inserts both records.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local function chars(a,n,stride)
 local s=""
 for i=1,n do s=s..string.char(u(a)) a=a+(stride or 1) end
 return s
end
local function screen(a,s) return chars(a,#s,-64)==s end
local f,coin,game=0,700,1
local factory,progress,classic
local sawClassic,sawBoth=false,false
local function live() return chars(0xef79,35)..chars(0xc4df,3) end
local function parked() return chars(0xc681,38) end
local function verify(mode)
 local shown=mode==0 and classic or progress
 local saved=mode==1 and classic or progress
 assert(u(0xc680)==mode and live()==shown and parked()==saved,"table "..f)
 assert(screen(0xe4c3,mode==0 and "  5678" or "  1234"),"HUD "..f)
end
emu.register_frame_done(function()
 f=f+1
 local t=f-coin
 if t==0 or t==6 then sys["Coin 1"]:set_value(t==0 and 1 or 0) end
 if game==3 then
  if t==40 then verify(0) dial:set_value(84) end
  if t==60 then verify(1) dial:set_value(40) end
  if t==80 then
   verify(0)
   print("PASS ranks - independent HUD, initials, top five, attract cycle and dial changes")
   m:exit()
  end
  return
 end
 if t==40 and game==1 then
  factory=live()
  assert(factory:sub(1,7)==string.char(0,0x50,0,5).."SSB")
  dial:set_value(36)
 end
 if t==65 then
  if game==1 then
   assert(parked()==factory and live()==string.rep(string.rep("\0",4).."   ",5).."\0\0\0")
  else
   assert(live()==factory and parked()==progress and screen(0xe4c3,"  5000"))
  end
 end
 if t==80 or t==86 then sys["1 Player Start"]:set_value(t==80 and 1 or 0) end
 if t==801 then
  assert(u(0xc700)==2-game)
  w(0xed71,1) w(0xed76,1) w(0xef6d,0x90)
  w(0xc4d8,game==1 and 0x12 or 0x56) w(0xc4d9,game==1 and 0x34 or 0x78)
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
 end
 if t==1080 then
  assert(screen(game==1 and 0xe50b or 0xe4cb,game==1 and "BREAKANOID" or "ARKANOID"),"entry "..f)

 end
 if t==1120 and game==2 then dial:set_value(52) end
 if t>=1150 and t<=1220 then fire:set_value((t-1150)%30<10 and 1 or 0) end
 if t==1235 then
  print("entry",game,f,chars(0xef7d,3),u(0xef7a),u(0xef7b))
  m.video:snapshot()
  if game==1 then
   progress=live()
   assert(progress:sub(1,7)==string.char(0,0x12,0x34,1).."AAA" and parked()==factory)
  else
   classic=live()
   assert(classic:sub(1,4)==string.char(0,0x56,0x78,1) and classic:sub(8,35)==factory:sub(1,28))
   assert(parked()==progress and classic:sub(5,7)=='BAA')
  end
 end
 if game==1 and t>1235 and u(0xc700)==0 then
  game=2 coin=f+120
 elseif game==2 and t>1350 and u(0xef66)==1 and screen(0xe6e9,"1ST") and screen(0xe501,"HIGH SCORE") then
  if not sawClassic and screen(0xe659,"FIGHTERS OF ARKANOID") then
   verify(0)
   assert(screen(0xe229,"BAA"))
   sawClassic=true
   m.video:snapshot()
  elseif sawClassic and not sawBoth and screen(0xe699,"FIGHTERS OF BREAKANOID") then
   verify(1)
   assert(screen(0xe229,"AAA"))
   sawBoth=true
   m.video:snapshot()
   game=3 coin=f+30
  end
 end
 if f==13000 then error("timeout "..game) end
end)
