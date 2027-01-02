-- Clear the upper band and force two ceiling reflections.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f=0
local function w(a,v) mem:write_u8(a,v) end
local ay={}
local reg
local queued=0
local soundTap=mem:install_write_tap(0xe982,0xe991,"request",function(_,v)
 if f>944 and v==9 then queued=queued+1 end
end)
local ayTap=mem:install_write_tap(0xd000,0xd001,"ay",function(a,v)
 if a==0xd000 then reg=v elseif reg then ay[reg]=v end
end)
local incoming={}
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
  for i=0xc43d,0xc448 do incoming[i]=u(i) end
 end
 local step=f-1050
 if step>=0 and step<24 then
  assert(ayTap and soundTap and queued==1)
  local period=0x5d0+16*step
  assert(ay[0]+256*ay[1]==period and ay[2]+256*ay[3]==period+16,"tone "..step)
  assert(ay[7]==60 and ay[8]==15 and ay[9]==15,"mixer "..step)
 end
 if step==24 then assert(ay[8]==0 and ay[9]==0,"cutoff") end
 -- Replay the same approach while short. Confirm a bounce without a retrigger.
 if f==1077 then
  for i,v in pairs(incoming) do w(i,v) end
  w(0xc4a5,33) w(0xc4a6,incoming[0xc447])
 end
 if f==1079 then assert(u(0xc4a5)<=28,"second approach") end
 if f==1087 then
  assert(u(0xc4a5)>33 and u(0xc706)==1 and queued==1,"repeat ceiling")
  print("PASS shrink - reversed 24 AY steps, one request across two roof hits")
  m:exit()
 end
end)
