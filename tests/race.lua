-- Seed single-row collisions, clear, and final drain. The native game
-- still decides drop eligibility, spawns the pill and handles transitions.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local function screen(a,s)
 for i=1,#s do
  if u(a)~=string.byte(s,i) then return false end
  a=a-64
 end
 return true
end
local function clock(a)
 local packed=u(a)*256+u(a+1)
 return (packed//64*60+packed%64)*100+u(a+2)
end
local function drain()
 w(0xed71,1)
 w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
end
local function approach()
 for i=0,233 do w(0xed8b+i,i//13==7 and 2 or 0) end
 w(0xed83,14) w(0xc4d9,1) w(0xc658,0) w(0xc659,0)
 w(0xc4a5,95) w(0xc446,95) w(0xc4a6,116) w(0xc447,116)
 w(0xc440,2) w(0xc443,0) w(0xc448,0)
end
local stopped,final,launch
local emitted=0
local order={0x82,0x83,0x86,0x82}
local f=0
emu.register_frame_done(function()
 f=f+1
 if f==680 then w(0xc4c1,u(0xc4c1)&254) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==755 then dial:set_value(68) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==739 then assert(u(0xe6dd)==0x73 and u(0xe39d)==32) end
 if f==750 then assert(u(0xe39d)==0x73 and u(0xe6dd)==32) end
 if f==775 then
  assert(u(0xe5a3)==0x73 and u(0xe39d)==32 and u(0xc680)==2)
  assert(screen(0xe563,"SPEED MODE") and screen(0xe4c3,"---:--.--"))
  m.video:snapshot()
 end
 if f<1400 then return end
 if f==1400 then
  assert(u(0xc6ca)==1 and u(0xc700)==0 and u(0xed83)==78 and u(0xed71)==3)
  assert(u(0xc4a5)==228 and u(0xc4a6)==u(0xc43a),"Speed Mode serve")
  assert(u(0xc448)>0 and clock(0xc6cc)==0 and screen(0xe6c3,"000:00.00") and screen(0xe2c3,"00:00.00"))
  w(0xc4d8,0x90) -- Above the score bonus threshold.
 end
 if f<=1580 then
  if u(0xc6cb)==1 and not launch then launch=f end
  assert(clock(0xc6b0)==clock(0xc6cc),"first lap")
  assert(clock(0xc6cc)==(launch and (f-launch)*1056//625 or 0),"clock "..f)
 end
 if f==1500 then
  assert(launch and launch>1480 and u(0xed71)==3)
  m.video:snapshot()
 end
 -- The stock eligibility gate can skip a hit. Only actual drops advance the cycle.
 if emitted<#order and f>=1501 and f<=1565 and (f-1501)%8==0 then approach() end
 if emitted<#order and f>=1508 and f<=1572 and (f-1508)%8==0 and u(0xc658)>=128 then
  emitted=emitted+1
  assert(u(0xc658)==order[emitted] and u(0xc6d1)==emitted%3,"pill "..emitted)
 end
 if f==1580 then
  assert(emitted==4,"missing pill")
  stopped=clock(0xc6cc)
  w(0xed83,0)
 end
 if f>1580 and f<=1832 then
  assert(u(0xc6cb)==0 and clock(0xc6cc)==stopped,"transition "..f)
 end
 if f==1832 then
  assert(u(0xed72)==1 and u(0xed71)==4 and u(0xed83)==91 and u(0xc448)>0)
  assert(u(0xc6d1)==1,"pill cursor reset")
  assert(clock(0xc6b0)==0 and clock(0xc6b5)==stopped)
 end
 if f==1872 then
  assert(clock(0xc6cc)>stopped and u(0xc6cb)==1)
  drain()
 end
 if f==1875 then final=clock(0xc6cc) end
 if f>=1875 and f<=1992 then assert(u(0xc6cb)==0 and clock(0xc6cc)==final) end
 if f==2182 then
  assert(clock(0xc6cc)==stopped+320*6000 and u(0xef7c)==2)
  assert(screen(0xe50b,"SPEED MODE"))
 end
 if f>=2221 and f<=2291 then fire:set_value((f-2221)%30<10 and 1 or 0) end
 if f>1872 then assert((u(0xc4c1)&1)==0,"continue DIP") end
 if f==2832 then
  assert(u(0xc6ca)==0 and u(0xed6f)==0,"unexpected continue")
  print("PASS race - selection, launch timing, E C D E, clear, life, loss, penalty and no continue")
  m:exit()
 end
end)
