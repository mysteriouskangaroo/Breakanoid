-- Force a roof reflection, then sweep every horizontal contact position.
-- Seed a fast return and a low brick, then allow a drain and a fresh serve.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f=0
local function w(a,v) mem:write_u8(a,v) end
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1045 then
  for i=0,51 do w(0xed8b+i,0) end
  w(0xed83,53)
  -- Seed an upward post-return shot, independent of the random serve.
  w(0xc448,0) w(0xc707,1) w(0xc440,2) w(0xc443,7)
  w(0xc4a6,143) w(0xc447,143)
  w(0xc4a5,33) w(0xc446,33)
 end
 if f==1051 then
  assert(u(0xc706)==1 and u(0xc43a)-u(0xc43b)==8)
  m.video:snapshot()
 end
 -- Ball center relative to the left contact limit. Include two misses.
 local pos=f-1054
 if pos>0 and pos<=26 then
  local d=pos-1
  local angle=d==0 and 12 or d<=2 and 26 or d<=7 and 27 or d<=11 and 30
              or d<=16 and 2 or d<=21 and 5 or d<=24 and 6 or 12
  assert(u(0xc440)==angle,"offset "..d.." returned "..u(0xc440))
  assert(u(0xc704)==(angle==12 and 0 or 1))
  if pos==26 then
   print("PASS angles - short Vaus, 24 contact positions, all six angles and two misses")
   m:exit()
  end
 end
 if pos>=0 and pos<26 then
  -- Fix the movement phase. Speed 5 alternates three and two pixels.
  w(0xc442,9)
  local x=u(0xc43b)-4+pos-3
  w(0xc4a5,228) w(0xc446,228) w(0xc4a6,x) w(0xc447,x)
  w(0xc440,12) w(0xc443,0) w(0xc448,0)
  w(0xc707,1) w(0xc704,0) w(0xc462,5)
 end
end)
