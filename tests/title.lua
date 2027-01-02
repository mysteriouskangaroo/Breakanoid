-- Inspect the unassisted World attract sequence in rotated video RAM.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local f=0
local function tile(addr,attr,id)
    assert(mem:read_u8(addr)==attr and mem:read_u8(addr+1)==id,
        string.format("frame %d at %04x expected %02x%02x got %02x%02x",f,
          addr,attr,id,mem:read_u8(addr),mem:read_u8(addr+1)))
end

local function check_title()
    local reserved={[0x70]=true,[0x71]=true,[0x74]=true,[0x75]=true}
    for row=0,1 do
        local strip=0x340b+17*row
        assert(mem:read_u8(strip)==16)
        for col=0,15 do
            local id=mem:read_u8(strip+1+col)
            assert(id>=0x76 and id<=0xfb and not reserved[id])
            reserved[id]=true
            tile(0xe5da+2*row-64*col,0xb0,id)
        end
    end
    for col=0,24 do
        for row=0,5 do
            local id=0x70+6*col+row
            if reserved[id] then id=32 end
            tile(0xe0cc+64*col+2*row,0xb0+math.floor(id/256),id%256)
        end
    end
    for i=0,23 do
        tile(0xe56c-64*(i%12)+2*math.floor(i/12),1,6+i)
    end
    local line="@ 1986 TAITO COW JAPAN" -- @ is the copyright glyph
    for i=1,#line do tile(0xe6b2-64*(i-1),0,line:byte(i)) end
    assert(mem:read_u8(0xe6f3)==32 and mem:read_u8(0xe6b3-64*#line)==32)
end

emu.register_frame_done(function()
    f=f+1
    if f==620 or f==660 or f==710 then check_title() end
    if f==660 then m.video:snapshot() end
    if f==710 then
        print("PASS title Arkanoid logo, 32 VARIETY tiles, TAITO logo and centered TAITO COW credit")
        m:exit()
    end
end)
