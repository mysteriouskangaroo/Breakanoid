-- Feed the native paddle collision repeatedly without touching a brick.
-- The control case in field.lua instead follows a real rally with the dial.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local f,phase=0,0
local moves={5,9,13,
             16,19,22,25,28,31,
             33,35,37,39,41,43,45,47,49,51}
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<1045 then return end
 if (f-1045)%4~=0 then return end
 local n=(f-1045)//4
 local count=math.min(n,52)
 local speed=n>=46 and 8 or n>=29 and 7 or n>=5 and 6 or 5
 if n==moves[phase+1] or n>=52 then phase=phase+1 end
 assert(u(0xc708)==phase,"wall at return "..n.." phase "..u(0xc708).." expected "..phase)
 assert(u(0xc704)==count,"unexpected rank "..n.." actual "..u(0xc704).." y "..u(0xc4a5))
 assert(u(0xc462)==speed and u(0xc43f)==speed,"speed at return "..n)
 if n>0 then
  local plain={0x28,0x58,0x5f,0x60,0x64,0x67,0x68,0x7c}
  local six={0x28,0x5f,0x60,0x64,0x68,0x7c}
  local short={0xa0,0xbc,0xbd,0xbe}
  local ticks={0x2d,0x2c,0x85,0xc4,0xc5,0xc6,0xc7,0x5c}
  local ice={0xda,0x8c,0x8d,0x8e,0x8f,0x90,0x94,0x95}
  local rankMark={0xdb,0xdc,0xdd,0xde,0xdf}
  local fast={0x2d,0x85,0x98,0x9c,0x9e,0x9f}
  local segments={{1,0x8f,short},{5,0xa7,ticks},{13,0xa7,plain},{21,0xa7,ice},
                  {29,0x4f,fast},{35,0x4f,six},{41,0x4f,rankMark},{46,0x87,{0x84,0x86,0x87,0x88,0x96,0x97,0xc8}}}
  for i,band in ipairs(segments) do
   local p=0xe4fe-64*(i-1)
   local index=math.max(1,math.min(#band[3],count-band[1]+1))
   assert(u(p+1)==band[3][index] and u(p)==(count<band[1] and 0xbf or band[2]),"meter "..i.." at "..n)
  end
  local hits=moves[phase+1] and moves[phase+1]-n or 1
  assert(u(0xe2ff)>=0x86 and u(0xe2ff)<0x92 and u(0xe2bf)==12,"gap before drop arrow")
  assert(u(0xe2be)==0xe0 and u(0xe27e)==0xe0,"white arrow at "..n)
  assert(u(0xe53f)>=0x86 and u(0xe53f)<0x92,"floor gap after RANK")
  if n==1 or n==5 or n==13 or n==25 or n==26 or n==29 or n==31 or n==41 or n==46 or n==51 or n==52 then m.video:snapshot() end
  assert(u(0xe27f)==2 and u(0xe23f)==2+hits,"H at "..n)
 end
 assert(u(0xc4d9)==0 and u(0xed71)==3,"unexpected contact or loss")
 if n==80 then
  print("PASS speed - speed 5 to 6 at 5, 7 at 29 and 8 at 46, wall every return at capped 52, all meter segments and countdown")
  m:exit()
  return
 end
 -- Keep the approaching ball clear of the descending wall.
 if n==0 then
  for i=0,233 do w(0xed8b+i,0) end
  w(0xed83,1)
 end
 w(0xc4a5,228) w(0xc446,228) w(0xc4a6,124) w(0xc447,124)
 w(0xc440,12) w(0xc443,0) w(0xc448,0)
end)
