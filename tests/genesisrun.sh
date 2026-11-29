#!/bin/sh
# Runs a program for the Sega Genesis / Mega Drive (p8c -target genesis) in MAME, without
# a window, and prints what it printed.  MAME needs no ROM file for this machine.
#
# Usage: tests/genesisrun.sh prog.gen
#        GENESIS_TIME    the limit in seconds of the machine's time (60)
#        GENESIS_SCREEN  a file for a picture of the screen when the run ends (.png)
#        GENESIS_PAD     what is held on the first controller from which frame on:
#                        "30:a,40:b+left,50:" (a b c start up down left right x y z mode)
#        P8P8_MAME       the emulator (mame)
#
# The library writes every character that is printed to the last byte of the machine's
# RAM as well ($ffffff), and the exit code to the one before it when the program has
# ended: the script that MAME runs watches those two.  The exit status is the
# program's exit code, or 124 when the limit was reached.
rom=$1
if [ -z "$rom" ] || [ ! -f "$rom" ]; then
    echo "usage: genesisrun.sh prog.gen" >&2
    exit 2
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_genesisrun.XXXXXX")
trap 'rm -rf "$work"' EXIT
cp "$rom" "$work/prog.gen"
cat > "$work/run.lua" <<LUA
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local out = io.open("out.txt", "wb")
local frames = 0
local code = nil
local ended = nil
local held = {}
local steps = {}
for frame, names in string.gmatch("$GENESIS_PAD,", "(%d+):([^,]*),") do
    steps[tonumber(frame)] = names
end
local fields = {
    a = "P1 A", b = "P1 B", c = "P1 C", start = "P1 Start",
    up = "P1 Up", down = "P1 Down", left = "P1 Left", right = "P1 Right",
    x = "P1 X", y = "P1 Y", z = "P1 Z", mode = "P1 Mode",
}
local function find(label)
    for tag, port in pairs(manager.machine.ioport.ports) do
        if port.fields[label] then return port.fields[label] end
    end
    return nil
end
-- (a 68000's bus is 16 bits wide: the two bytes are the halves of one word)
tap = mem:install_write_tap(0xfffffe, 0xffffff, "p8p8", function(offset, data, mask)
    if (mask & 0x00ff) ~= 0 then
        local c = data & 0xff
        if c == 13 then c = 10 end
        if c == 10 or (c >= 32 and c < 127) then out:write(string.char(c)) end
    end
    if (mask & 0xff00) ~= 0 and code == nil then
        code = (data >> 8) & 0xff
    end
end)
emu.register_frame_done(function()
    frames = frames + 1
    if steps[frames] then
        for name, field in pairs(held) do field:set_value(0) end
        held = {}
        for name in string.gmatch(steps[frames], "[^+]+") do
            local field = find(fields[name])
            if field then field:set_value(1); held[name] = field end
        end
    end
    if code ~= nil and ended == nil then ended = frames + 2 end      
    if (ended and frames >= ended) or frames >= ${GENESIS_TIME:-60} * 60 then
        out:close()
        local f = io.open("code", "w"); f:write(code or 124, "\n"); f:close()
        if "$GENESIS_SCREEN" ~= "" then manager.machine.video:snapshot() end
        manager.machine:exit()
    end
end)
LUA
(cd "$work" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout -s KILL 300 "${P8P8_MAME:-mame}" genesis \
    -cart prog.gen -video none -sound none -nothrottle -skip_gameinfo \
    -snapshot_directory . -autoboot_script run.lua -cfg_directory cfg -nvram_directory nvram \
    > mame.out 2>&1 < /dev/null) 2> /dev/null
[ -f "$work/out.txt" ] && cat "$work/out.txt"
if [ -n "$GENESIS_SCREEN" ]; then
    shot=$(find "$work/genesis" -name '*.png' 2> /dev/null | head -1)
    [ -n "$shot" ] && cp "$shot" "$GENESIS_SCREEN"
fi
if [ ! -f "$work/code" ]; then
    tail -3 "$work/mame.out" >&2
    exit 125
fi
exit "$(cat "$work/code")"
