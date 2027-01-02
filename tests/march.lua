-- Seed uneven walls, then let the stock explosion and player switch run.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local function w(a,v) mem:write_u8(a,v) end
local f,played,idle,minIdle=0,0,0,10000
local sound=mem:install_write_tap(0xe883,0xe883,"march_audio",function(_,id)
 if id==0x14 then played=played+1 end
end)
local polls=mem:install_read_tap(0xc435,0xc435,"march_idle",function(_,v)
 if v==0 then idle=idle+1 end
end)
local function grid() return u(0xed88)+256*u(0xed89) end
local function color(r)
 if r<=4 then return 21 elseif r<=8 then return 5 elseif r<=12 then return 13 end
 return 29
end
local function run()
 assert(sound and polls and u(0xc700)==1)
 local saved={}
 local function turn(player,phase,depths,expected,clear)
  local other=12-player
  local base=grid()
  local cursor=player==5 and 0xc708 or 0xc709
  local parked=player==5 and 0xc709 or 0xc708
  local inactive=u(parked)
  assert(u(0xed6f)==player and u(0xc448)>0,"outgoing player")
  if not saved[player] then w(0xed71,4) end -- three losses per player
  w(cursor,phase)
  local wall,count={},1
  for i=0,233 do
   local x,r=i%13,i//13+1
   local d=depths[x+1] or 0
   local id=(r<=math.min(4,d) or (r>=9 and r<=d)) and color(r) or 0
   if d>12 and r>=9 and r<d then id=0 end -- isolated yellow below a gap
   wall[i]=id
   w(base+i,id)
   if id~=0 then count=count+1 end
   -- Mirror the seeded cells on screen to check the visible movement.
   for h=0,1 do
    local p=0xe706+2*(r-1)-128*x-64*h
    w(p,id==0 and 0xe0 or (id==29 and 201 or 193))
    w(p+1,id==0 and 0x86 or 94+2*(id//4)+h)
   end
  end
  w(0xed83,count)
  if clear then w(player==5 and 0xc6ae or 0xc6af,1) end
  local moves,last,firstSound=0,nil,played
  w(0xc448,0) w(0xc4a5,248) w(0xc446,248) w(0xc440,12)
  for t=1,750 do
   coroutine.yield()
   if u(cursor)~=(phase+moves)%256 then
    assert(u(0xed6f)==player and grid()==base and u(parked)==inactive,"early player switch")
    assert(moves<expected and u(cursor)==(phase+moves+1)%256,"unexpected step "..t)
    if last then assert(f-last==12,"step spacing "..(f-last)) end
    last=f
    minIdle=math.min(idle,minIdle)
    local fill=((phase+moves)&4)~=0
    if fill then count=count+13 end
    for i=233,0,-1 do
     local r,x=i//13+1,i%13
     local full=(i<13 and fill) or (i>=13 and wall[i-13]~=0)
     wall[i]=full and color(r) or 0
     assert(u(base+i)==wall[i],"grid cell "..i)
     for h=0,1 do
      local p=0xe706+2*(r-1)-128*x-64*h
      local brick=u(p)==193 or u(p)==201
      assert(brick==full and (not full or u(p+1)==94+2*(wall[i]//4)+h),"tile "..i)
     end
    end
    assert(u(0xed83)==count,"survivors")
    moves=moves+1
   end
   if u(0xed6f)==other and u(0xc448)>0 and u(0xc4a5)==0 and u(0xc43a)-u(0xc43b)==16 then
    assert(moves==expected and played-firstSound==expected,"moves "..moves.." sounds "..(played-firstSound))
    assert(u(parked)==inactive and u(0xc704)==0,"other player phase or rank")
    if clear then
     for i=0,233 do
      local row=i//13+1
      assert(u(base+i)==((row<=4 or (row>=9 and row<=12)) and color(row) or 0),"clear exemption")
     end
    end
    saved[player]=wall
    if saved[other] then
     for i=0,233 do assert(u(grid()+i)==saved[other][i],"restored cell "..i) end
    end
    return
   end
  end
  error("no switch after "..moves.." moves")
 end
 -- Six columns on the last green row used to turn yellow together.
 turn(5,0,{11,12,12,10,11,11,11,11,12,12,11,12,12},0)
 -- One survivor on the right edge reaches the line after one step.
 turn(7,4,{0,0,0,0,0,0,0,0,0,0,0,0,11},1)
 -- A sparse top band still marches the full distance to green.
 turn(5,0,{4,4,4,4,4,4},8)
 -- A lone yellow below an empty row 12 must block movement and survive.
 turn(7,3,{0,0,0,0,0,0,0,0,0,0,0,0,14},0)
 -- A lone cell on the left edge already at row 12 also blocks a step.
 turn(5,0,{12},0)
 turn(7,0,{},0,true)
 assert(minIdle>=100,"idle polls "..minIdle)
 print("PASS march - 0, 1, 8, 0, 0 and 0 steps, first green limit, isolated yellow retained, normal rows and sound, 12 frames apart, both grids restored, minimum idle polls "..minIdle)
 m:exit()
end
local play=coroutine.create(run)
emu.register_frame_done(function()
 f=f+1
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end
 if f>=1045 and coroutine.status(play)~="dead" then
  local ok,err=coroutine.resume(play)
  if not ok then print("FAILED at",f,err) m:exit() error(err) end
 end
 idle=0
end)
