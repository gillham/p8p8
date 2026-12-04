-- MAME's script for tests/zxrun.sh: types LOAD "" (or what ZX_KEYS has: ENTER at the
-- menu of a 128) and starts the tape, writes what the
-- program sends to port $3f to the file that ZX_OUT names, and stops MAME when the
-- program writes to port $bf (or after ZX_SECONDS seconds of the machine's time, with
-- the text "(not ended)" at the end).
local out = io.open(os.getenv("ZX_OUT"), "wb")
local limit = tonumber(os.getenv("ZX_SECONDS") or "600")
local typed = false
local ended = false
local io_space = manager.machine.devices[":maincpu"].spaces["io"]
-- (kept in a global: a tap that nothing refers to is taken away)
p8p8_tap = io_space:install_write_tap(0, 0xffff, "p8p8", function(offset, data, mask)
    local port = offset & 0xff
    if port == 0x3f then
        out:write(string.char(data & 0xff))
    elseif port == 0xbf then
        ended = true
    end
end)
emu.register_periodic(function()
    local t = manager.machine.time:as_double()
    if not typed and t >= 3 then
        typed = true
        local keys = (os.getenv("ZX_KEYS") or 'j""\\n'):gsub("\\n", "\n")
        manager.machine.natkeyboard:post(keys)
        for tag, c in pairs(manager.machine.cassettes) do c:play() end
    end
    if ended or t >= limit then
        if not ended then out:write("(not ended)\n") end
        out:close()
        if os.getenv("ZX_PICTURE") then manager.machine.video:snapshot() end
        manager.machine:exit()
    end
end)
