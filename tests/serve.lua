-- Wait beyond the standard auto-serve interval. Send real fire edges
-- at different times, rearming only the final wait for the sampling loop.
-- Let the last test ball cross seeded rows on both sides of the grid split.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local sys=m.ioport.ports[":SYSTEM"].fields
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local function cell(i) return i<234 and 0xed8b+i or 0xc710+i-234 end
local f,press,count=0,1120,0
local angles,positions={},{}
local function size(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local lastY,launch,returned,scored
local function steer(x)
 local delta=x-(u(0xc43a)+u(0xc43b))/2-6
 dial:set_value((u(0xc47c)+math.max(-22,math.min(22,delta)))%256)
end
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<994 then return end
 local y,x=u(0xc4a5),u(0xc4a6)
 if f<=1120 then
  assert(y==0 and x==0 and u(0xe828)==0 and u(0xe829)==0,"ball on paddle while waiting")
  assert(u(0xc448)>0 and u(0xc704)==0 and u(0xc707)==0)
  if f==1000 then steer(175) end
  if f==1100 then assert(u(0xc43a)~=128) m.video:snapshot() end
 end
 if f==press then
  assert(y==0 and u(0xc448)>0)
  fire:set_value(1)
 elseif f==press+1 then
  fire:set_value(0)
  local a=u(0xc440)
  assert(y==128 and x>=32 and x<=224 and a>=13 and a<=20 and a~=16,"serve coordinates or heading")
  assert(u(0xc446)==y and u(0xc447)==x and u(0xc448)==0 and u(0xc462)==5)
  count=count+1 angles[a]=true positions[x]=true
  if count==96 then
   print("samples",size(positions),size(angles))
   assert(size(positions)>16 and size(angles)==7,"serve variation")
   for col=0,12 do
    w(cell(15*13+col),29) w(cell(22*13+col),29)
   end
   w(0xed83,131)
   launch=f lastY=y
  end
 elseif f==press+2 and not launch then
  assert(y>128 and u(0xc704)==0)
  w(0xc448,120) w(0xc4a5,0) w(0xc4a6,0)
  press=f+3+count%11
 end
 if not launch then return end
 if not returned then
  steer(x)
  assert(u(0xed83)==131 and u(0xc4d9)==0 and u(0xc708)==0)
  for col=0,12 do
   assert(u(cell(15*13+col))==29 and u(cell(22*13+col))==29)
  end
  if u(0xc704)==0 then
   assert(y>=lastY and y<232 and u(0xc707)==0 and f-launch<80)
   lastY=y
  else
   assert(u(0xc704)==1 and u(0xc707)==1 and y>=228)
   returned=f
  end
 elseif not scored then
  assert(f-returned<35,"no brick hit on rebound")
  if u(0xed83)==130 then
   assert(u(0xc4d9)==1 and u(0xc704)==1 and u(0xc6ac)==14)
   scored=f
  end
 elseif u(0xed71)==2 and u(0xc448)>0 and y==0 then
  -- The hit removed one brick from row 23. Losing the life removes
  -- the other twelve, while all thirteen on row 16 must remain.
  assert(u(0xc707)==0 and u(0xc704)==0 and u(0xed83)==118 and u(0xc6ac)==15)
  for col=0,12 do
   assert(u(cell(15*13+col))==29 and u(cell(22*13+col))==0)
  end
  print("PASS serve - hidden idle, 96 fire edges, "..size(positions).." positions, seven angles, both grids untouched until return, scoring and reset")
  m:exit()
 else
  steer(x>128 and 48 or 208)
 end
end)
