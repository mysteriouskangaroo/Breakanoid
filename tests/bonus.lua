-- Use a real roof rebound, then approach a single row from below.
-- Check awards on both sides of the row-18 grid boundary.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,x) mem:write_u8(a,x) end
local function bonus()
 for _,slot in ipairs({2,5,6,7,8,9,15}) do
  if u(0xc47d+4*slot)==248 then return true end
 end
 return false
end
local function bcd(a) return (u(a)>>4)*10+(u(a)&15) end
local function score() return 10000*bcd(0xc4d7)+100*bcd(0xc4d8)+bcd(0xc4d9) end
local function cell(i) return i<234 and 0xed8b+i or 0xc710+i-234 end
local rows={{4,21,7},{8,5,5},{12,13,3},{15,29,1},{21,29,1}}
local function approach(row,id)
 for i=0,298 do w(cell(i),i//13==row-1 and id or 0) end
 w(0xed83,14)
 local y=24+row*8+7
 w(0xc4a5,y) w(0xc446,y) w(0xc4a6,116) w(0xc447,116)
 w(0xc440,2) w(0xc443,0) w(0xc448,0) w(0xc707,1)
end
local f,index,expected=0,1,0
local short,drain=false,false
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f<1046 then return end
 if drain then
  if u(0xed6f)==7 and u(0xed83)==105 and u(0xc448)>0 and u(0xc4a5)==0 then
   assert(u(0xc706)==0 and not bonus(),"bonus carried to player two")
   -- The ball is hidden a few frames before the Vaus finishes forming.
   if u(0xc43a)-u(0xc43b)~=16 then return end
   print("PASS bonus - normal and short awards for every color and both grids, no score wipe and player switch")
   m:exit()
  end
  return
 end
 if f==1046 then
  assert(not bonus() and u(0xc706)==0)
  approach(rows[1][1],rows[1][2])
  return
 end
 if index==0 then
  if u(0xc706)==0 then return end
  short=true
  index=1
  -- Cross 10,000 with the first bonus award.
  w(0xc4d8,9) w(0xc4d9,0x99) expected=999
  approach(rows[1][1],rows[1][2])
  return
 end
 assert(not bonus() and (u(0xc706)==1)==short,"short bat or unwanted text "..f)
 assert(u(0xc6a7)==0 and u(0xc6a8)==0,"score changed floor")
 if index>#rows then
  w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
  drain=true
  return
 end
 if u(0xed83)==14 then return end
 expected=expected+rows[index][3]+(short and 1 or 0)
 assert(u(0xed83)==13 and score()==expected,"row "..rows[index][1].." expected "..expected.." actual "..score().." at "..f)
 index=index+1
 if index<=#rows then
  approach(rows[index][1],rows[index][2])
 elseif not short then
  index=0
  w(0xc4a5,33) w(0xc446,33) w(0xc440,2)
 else
  -- Pause one frame after crossing 10,000.
  w(0xc4a5,48) w(0xc446,48) w(0xc440,12)
 end
end)
