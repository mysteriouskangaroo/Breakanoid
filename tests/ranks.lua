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
local function columns(progress)
 assert(screen(0xe565,progress and "   SCORE    NAME" or "SCORE ROUND NAME"))
 if progress then
  assert(screen(0xe4a9,"12340") and screen(0xe4ad,"10000"))
  for i=0,4 do assert(screen(0xe329+4*i,"  "),"unwanted round") end
 else
  assert(screen(0xe2e9,"1") and screen(0xe2ed,"5"))
 end
end
local f,coin,game=0,700,1
local factory,progress,classic
local best=string.char(0,0x10,0)
local empty=string.rep(string.char(0),4).."   "
local initial=best..empty:sub(4)..string.rep(empty,4)..best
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
  if t>=40 and t<=168 and (t-40)%16==0 then
   local panel=4-math.abs(4-(t-40)//16)
   if panel==0 then verify(0) elseif panel==4 then verify(1)
   else assert(u(0xc680)==({2,3,4})[panel]) end
   if t==168 then
    print("PASS ranks - independent HUD, initials, top five, attract cycle and dial changes")
    m:exit()
   else dial:set_value((u(0xc47c)+(t<104 and 36 or -36))%256) end
  end
  return
 end
 if t==30 and game==1 then
  factory=live()
  assert(factory:sub(1,7)==string.char(0,0x50,0,5).."SSB")
 elseif t==30 and game==2 then
  assert(u(0xc701)==4 and u(0xc680)==1)
 end
 if t==30 or t==44 or t==58 or t==72 then
  if (game==1 and t==44) or (game==2 and t==72) then assert(u(0xc701)==1 and u(0xc680)==2) end
  dial:set_value((u(0xc47c)+(game==1 and 18 or -18))%256)
 end
 if t==78 then
  if game==1 then
   assert(parked()==factory and live()==initial and screen(0xe4c3,"  1000"))
  else
   assert(live()==factory and parked()==progress and screen(0xe4c3,"  5000"))
  end
 end
 if t==80 or t==86 then sys["1 Player Start"]:set_value(t==80 and 1 or 0) end
 -- The first game goes directly to the playfield. Classic runs the story.
 local play=t-(game==1 and 345 or 801)
 if play==0 then
  assert(u(0xc700)==2-game)
  w(0xed71,1) w(0xed76,1) w(0xef6d,0x90)
  w(0xc4d8,game==1 and 0x12 or 0x56) w(0xc4d9,game==1 and 0x34 or 0x78)
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
 end
 if play==279 then
  if game==1 then
   m.video:snapshot()
   assert(screen(0xe5c9,"SUPER BREAKANOID") and screen(0xe50d,"PROGRESSIVE"),"entry "..f)
  else
   assert(screen(0xe4cb,"ARKANOID"),"entry "..f)
  end

 end
 if play==319 and game==2 then dial:set_value(52) end
 if play>=349 and play<=419 then fire:set_value((play-349)%30<10 and 1 or 0) end
 if play==434 then
  columns(game==1)
  assert(screen(0xe619,game==1 and "   SCORE     NAME" or "SCORE ROUND  NAME"))
  assert(screen(0xe27f,game==1 and "     " or "ROUND"))
  assert(screen(0xe39d,game==1 and " " or "1"))
  assert(screen(game==1 and 0xe55d or 0xe61d,game==1 and "12340" or "56780"))
  m.video:snapshot()
  if game==1 then
   progress=live()
   assert(progress:sub(1,7)==string.char(0,0x12,0x34,1).."AAA" and parked()==factory)
   assert(progress:sub(8,14)==initial:sub(1,7) and progress:sub(36)==string.char(0,0x12,0x34))
  else
   classic=live()
   assert(classic:sub(1,4)==string.char(0,0x56,0x78,1) and classic:sub(8,35)==factory:sub(1,28))
   assert(parked()==progress and classic:sub(5,7)=='BAA')
  end
 end
 if game==1 and play>434 and u(0xc700)==0 then
  game=2 coin=f+120
 elseif game==2 and t>1350 and u(0xef66)==1 and screen(0xe6e9,"1ST") and screen(0xe501,"HIGH SCORE") then
  if not sawClassic and screen(0xe659,"FIGHTERS OF ARKANOID") then
   verify(0)
   columns(false)
   assert(screen(0xe229,"BAA"))
   sawClassic=true
   m.video:snapshot()
  elseif sawClassic and not sawBoth and screen(0xe519,"FIGHTERS OF") then
   assert(screen(0xe5dd,"SUPER BREAKANOID") and screen(0xe521,"PROGRESSIVE"),"attract "..f)
   verify(1)
   columns(true)
   assert(screen(0xe229,"AAA"))
   sawBoth=true
   m.video:snapshot()
   game=3 coin=f+30
  end
 end
 -- A long attract demo can delay the next pair of ranking screens.
 if f==24000 then error("timeout "..game) end
end)
