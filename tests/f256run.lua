-- For tests/f256run.sh: runs t.pgz from the SD card on MAME's F256K and writes what the
-- program printed.  MAME cannot type on this machine, so the keys of the matrix are
-- pressed one after the other: "/- t" and Enter at SuperBASIC's prompt (pexec loads it).
-- F256_CHROUT and F256_EXIT are the addresses of f256.chrout and of the program's end
-- (from its label list): each character that goes through the first is written to
-- F256_OUT, and the run ends at the second.  The loader runs at such addresses too, before
-- the program is there: an address counts only while the program's first bytes (from
-- F256_PGZ, the file) are in memory.  F256_SCREEN names a file that gets the text
-- screen at the end.  F256_KEYS are typed at F256_KEYS_AT seconds: \n is Enter, # is
-- Backspace, ^ } < > are the cursor keys up, down, left and right, { is F1, and ~ and |
-- are the first joystick's up and its button; _ in front of a key holds it down for a
-- second (60 frames).
local m = manager.machine
local cpu = m.devices[":maincpu"]
local space = cpu.spaces["program"]
local out = io.open(os.getenv("F256_OUT") or "out.txt", "w")
local screen = os.getenv("F256_SCREEN")
local chrout = tonumber(os.getenv("F256_CHROUT") or "")
local exit_at = tonumber(os.getenv("F256_EXIT") or "")
local t_end = tonumber(os.getenv("F256_SECONDS") or "60")
local keys = (os.getenv("F256_KEYS") or ""):gsub("\\n", "\n")
local keys_at = tonumber(os.getenv("F256_KEYS_AT") or "4")

-- the first segment of the .pgz: "Z", a 3 byte address, a 3 byte length, the bytes
local sig_at, sig = nil, ""
do
  local f = io.open(os.getenv("F256_PGZ") or "", "rb")
  if f then
    local head = f:read(7)
    sig_at = head:byte(2) + head:byte(3) * 256
    sig = f:read(16) or ""
    f:close()
  end
end
local function loaded()
  if not sig_at then return true end
  for i = 1, #sig do
    if space:read_u8(sig_at + i - 1) ~= sig:byte(i) then return false end
  end
  return true
end

local fields = {}
for tag, port in pairs(m.ioport.ports) do
  for name, field in pairs(port.fields) do
    if tag:sub(1, 4) == ":ROW" then fields[name] = field end
    if tag:sub(1, 4) == ":JOY" then fields[name] = field end
  end
end
local names = { ["\n"] = "ENTER", [" "] = "SPACE", ["^"] = "↑", ["<"] = "←", [">"] = "RIGHT", ["{"] = "F1", ["#"] = "BKSP",
                ["}"] = "↓", ["~"] = "Atari Joystick P1 Up", ["|"] = "Atari Joystick P1 Button 1" }
local queue = {}
local function push(text)
  local long = false
  for i = 1, #text do
    local c = text:sub(i, i)
    local n = names[c] or c:upper()
    if c == "_" then
      long = true
    elseif long then
      queue[#queue + 1] = { n, frames = 60 }
      long = false
    elseif c:match("%u") then
      queue[#queue + 1] = { "L SHIFT", keep = true }
      queue[#queue + 1] = { n }
      queue[#queue + 1] = { release = "L SHIFT" }
    else
      queue[#queue + 1] = { n }
    end
  end
end
local held, phase = nil, 0
local function typing()
  phase = phase + 1
  if held then
    if phase >= (held.frames or 4) then
      if not held.keep then for _, n in ipairs(held) do if fields[n] then fields[n]:set_value(0) end end end
      if held.release then fields[held.release]:set_value(0) end
      held = nil
      phase = 0
    end
  elseif phase >= 4 and #queue > 0 then
    held = table.remove(queue, 1)
    for _, n in ipairs(held) do if fields[n] then fields[n]:set_value(1) end end
    phase = 0
  end
end

local function dump_screen()
  local old = space:read_u8(1)
  space:write_u8(1, 2)
  local f = io.open(screen, "w")
  for row = 0, 59 do
    local s = {}
    for col = 0, 79 do
      local c = space:read_u8(0xc000 + row * 80 + col)
      if c < 32 or c > 126 then c = (c == 0) and 32 or 46 end
      s[#s + 1] = string.char(c)
    end
    f:write((table.concat(s):gsub("%s+$", "")), "\n")
  end
  f:close()
  space:write_u8(1, old)
end

local started, ended = false, false
-- (the handles are kept in globals: a tap that is collected stops without a word)
if chrout then
  -- An interrupt taken at chrout reads its first byte twice and does not run it; the
  -- instruction is fetched again afterwards.  So a character counts when the byte after
  -- it is read too, which only the instruction that runs does.
  local pending = nil
  tap_chrout = space:install_read_tap(chrout, chrout + 1, "chrout", function(offset, data, mask)
    if offset == chrout then
      if started and cpu.state["PC"].value == chrout and loaded() then pending = cpu.state["A"].value end
    elseif pending then
      out:write(string.char(pending))
      pending = nil
    end
  end)
end
if exit_at then
  tap_exit = space:install_read_tap(exit_at, exit_at, "exit", function(offset, data, mask)
    if started and cpu.state["PC"].value == exit_at and loaded() then ended = true end
  end)
end

-- F256_SNAP_AT: a picture of the screen at that many seconds (MAME writes it into its
-- snapshot directory; f256run.sh copies it to F256_SNAP)
local snap_at = tonumber(os.getenv("F256_SNAP_AT") or "")
local snapped = false

local typed, keyed, done = false, false, false
subscription = emu.add_machine_frame_notifier(function()
  local t = m.time:as_double()
  if snap_at and not snapped and t >= snap_at then snapped = true; m.video:snapshot() end
  if not typed and t >= 3 then typed = true; started = true; push("/- t\n") end
  if keys ~= "" and not keyed and t >= keys_at then keyed = true; push(keys) end
  typing()
  if not done and (ended or t >= t_end) then
    done = true
    if not ended and exit_at then out:write("\n(not ended)\n") end
    out:close()
    if screen then dump_screen() end
    m:exit()
  end
end)
