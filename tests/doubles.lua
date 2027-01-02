local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local fire=m.ioport.ports[":BUTTONS"].fields["P1 Button 1"]
local sys=m.ioport.ports[":SYSTEM"].fields
local dial=m.ioport.ports[":P1"].fields["Dial"]
local function u(a) return mem:read_u8(a) end
local f=0
local player1,player2,hit,launched=0,0,false,0
emu.register_frame_done(function()
 f=f+1
 fire:set_value(0)
 if f==700 or f==706 or f==730 or f==736 then sys["Coin 1"]:set_value(f%10==0 and 1 or 0) end
 if f==730 or f==744 or f==758 or f==772 then dial:set_value((u(0xc47c)+18)%256) end
 if f==780 or f==786 then sys["2 Players Start"]:set_value(f==780 and 1 or 0) end

 local player=u(0xed6f)
 if u(0xe803)==0x38 and u(0xe827)==0xde and u(0xe814)==192 then
  assert(player==5 or player==7)
  local offset=u(0xc6a7)==3 and 0xc0 or 0
  assert(u(0xe6bf)==u(0xed71)+1+offset and u(0xe5ff)==(offset>0 and 0x54 or 0x24) and u(0xe4ff)==0xa0 and
   u(0xe2bf)==12+offset and u(0xe27f)==2+offset and u(0xe23f)==7+offset,"ready HUD player "..player.." frame "..f)
  assert(u(0xe820)==192 and u(0xe823)==0xca+(player==5 and 1 or 2),"player prompt")
  if player==5 then player1=player1+1 else player2=player2+1 end
 end
 if f<994 then return end
 if f==994 then assert(u(0xc700)==1 and player==5 and u(0xed71)==3 and u(0xed83)==105) end
 if player==7 and u(0xed83)==105 then
  assert(u(0xed71)==3 and u(0xed76)==2 and u(0xc709)==0)
 end
 if u(0xc448)>0 and u(0xc4a5)==0 and u(0xc43a)-u(0xc43b)==16 then
  if player==5 and player2>0 then
   assert(hit and player1>=30 and player2>=30 and launched==2 and u(0xed71)==2 and u(0xed83)==104)
   assert(u(0xc6fc)==0x90 and u(0xc6fd)==0x30 and u(0xe13f)==0xcb and u(0xe0ff)==0xc2,"P1 bonus after switch")
   print("PASS doubles - player prompts, two manual serves, grid, life and separate brick bonuses restored")
   m:exit() return
  end
  if (player==5 and launched==0) or (player==7 and player2>0 and launched==1) then
   if player==5 then
    -- Seed distinct earned totals, then let two real drains switch turns.
    assert(u(0xc6fc)==0 and u(0xc6fd)==0)
    mem:write_u8(0xc6fc,0x90) mem:write_u8(0xc6fd,0x30)
   else
    assert(u(0xe1ff)==0x4c and u(0xe1bf)==0x4d and u(0xe17f)==0x4e and u(0xe13f)==5 and u(0xe0ff)==2,"P2 bonus on serve")
   end
   fire:set_value(1) launched=launched+1
  end
 end
 local y,x=u(0xc4a5),u(0xc4a6)
 if y>0 and y<232 and u(0xc448)==0 then
  if player==5 and u(0xc704)>0 then hit=true end
  local target=player==5 and not hit and x or (x>128 and 48 or 208)
  local delta=target-(u(0xc43a)+u(0xc43b))/2-7
  dial:set_value((u(0xc47c)+math.max(-22,math.min(22,delta)))%256)
 end
end)
