#!/bin/sh
# Runs a program for the SNES (p8c -target snes) in MAME, without a window, and prints
# what it printed.
#
# Usage: tests/snesrun.sh prog.sfc
#        SNES_ROMS    a directory with MAME's ROM files for its snes machine
#                     (snes/spc700.rom or snes.zip in it)
#        SNES_TIME    the limit in seconds of the machine's time (60)
#        SNES_SCREEN  a file for a picture of the screen when the run ends (.png)
#        SNES_PAD     what is held on the first controller from which frame on:
#                     "30:a,40:b+left,50:" (b y select start up down left right a x l r)
#        P8P8_MAME    the emulator (mame)
#
# The library writes every character that is printed to the last byte of the machine's
# RAM as well ($7fffff), and the exit code to the one before it when the program has
# ended: the script that MAME runs watches those two.  The exit status is the
# program's exit code, or 124 when the limit was reached.
rom=$1
if [ -z "$rom" ] || [ ! -f "$rom" ]; then
    echo "usage: snesrun.sh prog.sfc" >&2
    exit 2
fi
if [ -z "$SNES_ROMS" ]; then
    echo "snesrun.sh: SNES_ROMS must name MAME's ROM directory" >&2
    exit 2
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_snesrun.XXXXXX")
trap 'rm -rf "$work"' EXIT
cp "$rom" "$work/prog.sfc"
cat > "$work/run.lua" <<LUA
local mem = manager.machine.devices[":maincpu"].spaces["program"]
local out = io.open("out.txt", "wb")
local frames = 0
local code = nil
local ended = nil
local held = {}
local steps = {}
for frame, names in string.gmatch("$SNES_PAD,", "(%d+):([^,]*),") do
    steps[tonumber(frame)] = names
end
local fields = {
    b = "P1 B", y = "P1 Y", select = "P1 Select", start = "P1 Start",
    up = "P1 Up", down = "P1 Down", left = "P1 Left", right = "P1 Right",
    a = "P1 A", x = "P1 X", l = "P1 L", r = "P1 R",
}
local function find(label)
    for tag, port in pairs(manager.machine.ioport.ports) do
        if port.fields[label] then return port.fields[label] end
    end
    return nil
end
tap = mem:install_write_tap(0x7ffffe, 0x7fffff, "p8p8", function(offset, data, mask)
    if offset == 0x7fffff or (mask & 0xff00) ~= 0 then
        local c = data & 0xff
        if offset == 0x7ffffe then c = (data >> 8) & 0xff end
        if c == 13 then c = 10 end
        if c == 10 or (c >= 32 and c < 127) then out:write(string.char(c)) end
    elseif code == nil then
        code = data & 0xff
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
    if code ~= nil and ended == nil then ended = frames + 2 end      -- (the screen is sent in the next blank)
    if (ended and frames >= ended) or frames >= ${SNES_TIME:-60} * 60 then
        out:close()
        local f = io.open("code", "w"); f:write(code or 124, "\n"); f:close()
        if "$SNES_SCREEN" ~= "" then manager.machine.video:snapshot() end
        manager.machine:exit()
    end
end)
LUA
(cd "$work" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout -s KILL 300 "${P8P8_MAME:-mame}" snes \
    -rompath "$SNES_ROMS" -cart prog.sfc -video none -sound none -nothrottle -skip_gameinfo \
    -snapshot_directory . -autoboot_script run.lua -cfg_directory cfg -nvram_directory nvram \
    > mame.out 2>&1 < /dev/null) 2> /dev/null
[ -f "$work/out.txt" ] && cat "$work/out.txt"
if [ -n "$SNES_SCREEN" ]; then
    shot=$(find "$work/snes" -name '*.png' 2> /dev/null | head -1)
    [ -n "$shot" ] && cp "$shot" "$SNES_SCREEN"
fi
if [ ! -f "$work/code" ]; then
    tail -3 "$work/mame.out" >&2
    exit 125
fi
exit "$(cat "$work/code")"
