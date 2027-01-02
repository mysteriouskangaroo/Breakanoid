-- Credit selector with real cabinet inputs, no work RAM overrides.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function screen(a,s)
 for i=1,#s do
  if u(a)~=string.byte(s,i) then return false end
  a=a-64
 end
 return true
end
local f=0
local tips={
 {" 33 ROUNDS. BEAT DOH. ",""},
 {"   RACE THE CLOCK.","    +10S PER MISS."},
 {" 32 TOURNAMENT BOARDS."," CLASSIC RULES APPLY."},
 {" RACE THE TOURNAMENT.","    +10S PER MISS."},
 {"  BRICKS MARCH DOWN.","1UP ON FIRST 2 CLEARS"}
}
local function selected(i,age)
 assert(u(0xc701)==i and u(0xc680)==({0,2,3,4,1})[i+1],"choice "..f)
 assert(u(0xc47b)&32~=0,"selector bank")
 for x=0,13 do assert(u(0xe587-x*64)==0x11+x,"heading") end
 local artwork={8,10,16,18,56,58,64,66,72,74,104,106,112,114,120,122,124,126,152,160,162,168,170,172,174,176,178,184,186,216}
 local labels={16,18,24,26,32,34,40,42,72,74,80,82,88,90,92,96,98,128,130,136,138,140,142,144,152,192,194,196,200,202,204,206,208,210,212,214,216,218,220,222,224,226,228,230,232,234,236,238,240,242}
 for n,p in ipairs({0xe70a,0xe38a,0xe718,0xe398,0xe6a6}) do
  local on=n==i+1
  assert(u(p)==(on and 0xc0 or 0xb8) and u(p+1)==2,"frame "..n)
  for x=0,9 do
   for y=0,1 do
    if x<6 then
     local cell=p-190-64*x+2*y
     assert(u(cell)==(on and 0xc6 or 0xbe) and u(cell+1)==artwork[6*(n-1)+x+1]+y,"art "..n)
    end
    local label=p-(n==5 and 638 or 58)-64*x+2*y
    assert(u(label)==(on and 0x17 or 0xbf) and u(label+1)==labels[10*(n-1)+x+1]+y,"label "..n)
   end
  end
 end
 for _,row in ipairs({2,4,11,18,23,25,27}) do
  for x=0,27 do assert(u(0xe73f-64*x-2*(31-row))==32,"menu row gap "..row) end
 end
 local left=age
 for line,words in ipairs(tips[i+1]) do
  local shown=words:sub(1,left)
  assert(screen(0xe6b1+4*(line-1),shown..string.rep(" ",22-#shown)),"stationary reveal "..line.." frame "..f)
  left=math.max(0,left-#words)
 end
 assert(screen(0xe6fb,"TURN DIAL") and screen(0xe3bb,u(0xc432)==1 and "   1P START" or "1P 2P START"),"controls "..f)
end
emu.register_frame_done(function()
 f=f+1
 if f==690 or f==748 then sys["1 Player Start"]:set_value(f==690 and 1 or 0) end
 if f==700 or f==706 or f==820 or f==826 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==730 then dial:set_value(251) end
 if f==739 then dial:set_value(15) end
 if f==747 then
  assert(u(0xc432)==1,"held start")
  selected(0,31)
  m.video:snapshot()
 end
 if f==760 then dial:set_value(16) end
 if f==764 then dial:set_value(48) end
 if f>=762 and f<=815 then selected(1,f-762) end
 if f==813 then m.video:snapshot() end
 if f==840 then selected(1,79) assert(u(0xc432)==2) end
 if f==852 then dial:set_value(68) end
 if f>=854 and f<=900 then selected(2,f-854) end
 if f==900 then m.video:snapshot() end
 if f==910 then dial:set_value(48) end
 if f>=912 and f<=960 then selected(1,f-912) end
 for k,panel in ipairs({2,3,4,3,2,1}) do
  local t=f-980-55*(k-1)
  if t==0 then dial:set_value((u(0xc47c)+(k<=3 and 22 or -22))%256) end
  if t==52 then selected(panel,50) m.video:snapshot() end
 end
 if f==1357 then
  assert(u(0xc432)==2,"credit consumed")
  selected(1,446)
  sys["2 Players Start"]:set_value(1)
 end
 if f==1363 then sys["2 Players Start"]:set_value(0) end
 if f==1400 then
  assert(u(0xc700)==0 and u(0xc6ca)==1 and u(0xc432)==0,"fresh start")
  print("PASS menu - held Start, dial jitter and wrap, color and grey panels, credits, stationary two-line reveal and restart, fresh two-player start")
  m:exit()
 end
end)
