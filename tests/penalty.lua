-- Cap an actual loss and check the replacement serve.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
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
local first,carry,relaunched
local function fraction(a) return u(a+3)+256*u(a+4) end
local f=0
emu.register_frame_done(function()
 f=f+1
 if f==680 then w(0xc4c1,u(0xc4c1)&254) end
 if f==700 or f==706 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==740 then dial:set_value(68) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f==1500 then
  -- At 2:55.00 the incoming ten seconds must stop at 3:00.
  for _,p in ipairs({0xc6b0,0xc6cc}) do w(p+1,183) w(p+2,0) end
  w(0xc478,23) w(0xc479,21)
 end
 if f==1503 then
  assert(u(0xc4ce)==0,"stock hatch before three minutes")
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
 end
 if f==1550 or f==1590 then
  assert(clock(0xc6b0)==18000 and clock(0xc6cc)==18000,"penalty cap")
  assert(u(0xc4ce)==0,"opened during death")
  for i=0,6 do
   local p=0xe824+4*i
   assert(u(p)==176 and u(p+1)==72+i*16 and u(p+2)==3 and u(p+3)==0xe6+i,"penalty text "..f.." "..i)
  end
  m.video:snapshot()
 end
 if f>1650 and u(0xe800)==176 then
  assert(u(0xe827)~=0xe6,"notice over next READY")
 end
 if f>1650 and u(0xed71)==2 and u(0xc448)>0 and u(0xe27f)==16 then
  assert(u(0xc4ce)==1 and clock(0xc6b0)==18000 and clock(0xc6cc)==18000,"hatch not armed on replacement serve")
  if not relaunched then m.video:snapshot() end
  relaunched=true
 end
 if relaunched and u(0xc6cb)==1 then
  assert(clock(0xc6b0)==18000 and u(0xc4ce)==1)
  print("PASS penalty - no early hatch, notice during explosion, 2:55 capped at 3:00, hatch on spare")
  m:exit()
 end
 if f==2400 then error("penalty test timeout") end
end)
