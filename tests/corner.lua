-- Clear the opening right-hand stack using native contact and erase.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local f,row,done=0,3,false
local left
local function approach(y,x,angle)
 w(0xc4a5,y) w(0xc446,y) w(0xc4a6,x) w(0xc447,x)
 w(0xc440,angle) w(0xc443,0) w(0xc448,0) w(0xc707,1)
end
local function cleared(y)
 for x=24,25 do
  local p=0xe706+2*y-64*x
  local tile=0x86+4*(25-x)+(y+u(0xc70b))%4
  assert(u(p+1)==tile and (u(p)==0xe1 or u(p)==0x29),
    string.format("row %d column %d still %02x/%02x, expected tile %02x",y,x,u(p),u(p+1),tile))
 end
end
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 then sys["Coin 1"]:set_value(f==700 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["1 Player Start"]:set_value(f==780 and 1 or 0) end
 if f<1045 or done then return end
 if left then
  if u(0xed8b+13*left)~=0 then return end
  if left==1 then assert(u(0xe6c8)==0x29,"missing shadow from first brick") end
  if left==0 then
   assert(u(0xe6c8)==0xe1,"stale shadow below first brick")
   assert(u(0xe706)==0x29 and u(0xe6c6)==0x29,"left ceiling")
   approach(228,124,12)
   left=nil
  else
   left=left-1
   approach(39+left*8,28,2)
  end
  return
 end
 if f==1045 then
  assert(u(0xe107)==0x68 and u(0xe0c7)==0x69 and u(0xed97)==21)
  approach(39+row*8,220,2)
 elseif row>=0 and u(0xed97+13*row)==0 then
  assert(u(0xed83)==101+row and u(0xed96+13*row)==21,"wrong brick count")
  for y=row,3 do cleared(y) end
  row=row-1
  if row>=0 then approach(39+row*8,220,2)
  else
   assert(u(0xc4d9)==0x28,"four blue awards")
   m.video:snapshot()
   assert(u(0xc462)==5 and u(0xc704)==0 and u(0xc708)==0,"blue skipped rank")
   assert(u(0xe106)==0x29 and u(0xe0c6)==0x29,"right ceiling")
   left=3
   approach(39+left*8,28,2)
  end
 elseif row<0 and u(0xc708)==0 then
  local rank=u(0xc704)
  assert(rank<5 and u(0xc462)==5,"blue moved the wall early")
  assert(u(0xe23f)==2+5-rank,"blue changed hits left")
  approach(228,124,12)
 elseif row<0 and u(0xc708)==1 then
  for y=1,4 do cleared(y) end
  assert(u(0xed83)==97 and u(0xc704)==5)
  m.video:snapshot()
  print("PASS corner - both corner stacks, ceiling shadows, first brick shadow before and after removal, scroll")
  done=true
  m:exit()
 end
 if f==1100 then print("timeout",row,u(0xc4a5),u(0xc4a6),u(0xed83)) m:exit() end
end)
