-- Hit an orange brick at count 3, then seed low bricks and drain.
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
  -- Replace the green band with orange one row higher.
  for i=0,51 do w(0xed8b+8*13+i,0) end
  w(0xed83,66)
  for i=0,12 do w(0xed8b+7*13+i,5) end
  w(0xc4a5,95) w(0xc446,95) w(0xc4a6,116) w(0xc447,116)
  w(0xc440,2) w(0xc443,0) w(0xc448,0)
  w(0xc707,1) w(0xc704,3)
 end
 if f>1045 and f<=1054 then
  assert(u(0xc462)==5 and u(0xc704)==3 and u(0xc708)==0,"early wall move")
 end
 if f==1054 then
  assert(u(0xc462)==5 and u(0xc4d9)==5 and u(0xed83)==65,"orange hit")
  w(0xc4a5,228) w(0xc446,228) w(0xc4a6,124) w(0xc447,124)
  w(0xc440,12) w(0xc443,0)
 end
 if f==1059 then
  assert(u(0xc462)==5 and u(0xc704)==4 and u(0xc708)==0,"orange skipped a rank")
  assert(u(0xe23f)==3,"one hit left after orange")
  w(0xc4a5,228) w(0xc446,228) w(0xc4a6,124) w(0xc447,124)
  w(0xc440,12) w(0xc443,0)
 end
 if f==1063 then
  assert(u(0xc462)==6 and u(0xc704)==5 and u(0xc708)==1,"scheduled drop at five")
  -- Row 22 must survive while row 23 is cleared. Include both edges.
  for _,i in ipairs({51,52,54,62,64}) do w(0xc710+i,29) end
  w(0xed83,u(0xed83)+5)
  w(0xc777+64,29) -- inactive board
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
 end
 if f>1063 and u(0xed71)==2 and u(0xc462)==5 and u(0xe730-128*12)==201 and u(0xc448)>0 and u(0xc4a5)==0 then
  assert(u(0xed83)==66 and u(0xc710+51)==29 and u(0xc777+64)==29)
  for i=52,64 do
   local p=0xe706+2*(18+i//13)-128*(i%13)
   assert(u(0xc710+i)==0 and u(p)~=201 and u(p-64)~=201,"danger row "..i)
  end
  assert(u(0xc4d9)==5 and u(0xc4d8)==0,"drain awarded points")
  assert(u(0xc704)==0 and u(0xc708)==1)
  print("PASS boundary - orange preserves rank and speed, only row 23 cleared, other board and wall phase intact")
  m:exit()
 end
end)
