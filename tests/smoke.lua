local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local function u(a) return mem:read_u8(a) end
local f,seen,cleared=0,false,false
emu.register_frame_done(function()
 f=f+1
 if f==650 then assert(u(0xed8a)==0 and u(0xe681)==49 and u(0xc432)==0) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==750 then assert(u(0xc432)==1) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1400 then assert(u(0xc448)>0 and u(0xc4a5)==228 and u(0xc4a6)==u(0xc43a),"Classic serve") end
 if f>1000 and u(0xed83)==78 and u(0xedbf)==7 and u(0xed71)==3 then seen=true end
 if seen and u(0xed83)==77 and u(0xc4d9)>0 then cleared=true end
 if f==1800 then
  assert(seen and cleared and u(0xc432)==0 and u(0xed8a)==0 and u(0xed86)==0)
  print("PASS smoke - attract, coin, Classic start, 78 bricks, first hit and score")
  m:exit()
 end
end)
