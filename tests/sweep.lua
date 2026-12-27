-- Seed the E pickup state in Classic and check the actual AY writes.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local function u(a) return mem:read_u8(a) end
local f=0
local function w(a,v) mem:write_u8(a,v) end
local ay={}
local reg
local queued=0
local soundTap=mem:install_write_tap(0xe982,0xe991,"request",function(_,v)
 if f>1400 and v==9 then queued=queued+1 end
end)
local ayTap=mem:install_write_tap(0xd000,0xd001,"ay",function(a,v)
 if a==0xd000 then reg=v elseif reg then ay[reg]=v end
end)
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end

 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1440 then assert(u(0xc700)==0) w(0xc463,2) end
 local step=f-1444
 if step>=0 and step<24 then
  assert(ayTap and soundTap and queued==1)
  local period=0x740-16*step
  assert(ay[0]+256*ay[1]==period and ay[2]+256*ay[3]==period+16,"tone "..step)
  assert(ay[7]==60 and ay[8]==15 and ay[9]==15,"mixer "..step)
 end
 if step==24 then assert(ay[8]==0 and ay[9]==0,"cutoff") end
 if step==25 then
  print("PASS sweep - native Classic expansion, 24 ascending AY steps")
  m:exit()
 end
end)
