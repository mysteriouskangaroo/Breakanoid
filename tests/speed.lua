-- Feed the native paddle collision repeatedly without touching a brick.
-- The control case in field.lua instead follows a real rally with the dial.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local f=0
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==740 then dial:set_value(36) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<1045 then return end
 if (f-1045)%4~=0 then return end
 local n=(f-1045)//4
 local count=n==33 and 128 or n
 local speed=n>=30 and 7 or 4
 assert(u(0xc704)==count and u(0xc705)==0,"unexpected return or boost "..n.." actual "..u(0xc704).." y "..u(0xc4a5))
 assert(u(0xc462)==speed and u(0xc43f)==speed,"speed at return "..n)
 assert(u(0xc4d9)==0 and u(0xed71)==3,"unexpected contact or loss")
 if n==33 then
  print("PASS speed - slow through 29, fast from return 30, stable on wrap")
  m:exit()
  return
 end
 if n==32 then w(0xc704,255) end
 -- Seed only the approach and the final counter wrap, never the speed.
 w(0xc4a5,228) w(0xc446,228) w(0xc4a6,124) w(0xc447,124)
 w(0xc440,12) w(0xc443,0) w(0xc448,0)
end)
