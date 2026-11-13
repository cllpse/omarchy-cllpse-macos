-- Scans ~/.config/hypr/hyprland.lua for every hl.bind() call by faking out
-- the hl/o API and `dofile`-ing the live config in a throwaway `lua`
-- process -- no interaction with the running Hyprland session at all. Same
-- sandboxing trick as /usr/share/omarchy/bin/omarchy-menu-keybindings'
-- build_lua_bind_cache(), except this records the verbatim `keys` string
-- rather than a decomposed modmask: hl.unbind() (confirmed live via
-- `hyprctl eval`) requires the exact modifier order a bind was made with,
-- so the literal string is what later needs reproducing, not a normalised
-- form of it.
--
-- Modes (argv[1]):
--   dump                  print every "keys<TAB>description" pair, in the
--                         order encountered (dedup'd on keys).
--   unbinds <keep-file> [dump-file]
--                         print one `hl.unbind("...") -- description` line
--                         per currently-bound keys string that is NOT the
--                         first tab-field of a non-comment line in
--                         <keep-file>. With a dump-file (a `dump` run's
--                         output; # lines are skipped) the binds come from
--                         it instead of a second scan of the config.
--
-- Exits 1, after printing what it has, when the config raises mid-scan: a
-- partial scan misses every bind after the error.
--
-- hl.on callback bodies (the screenshot region-picker's temporary binds in
-- utilities.lua) are never invoked here, since we never fire the
-- "layer.opened" event -- those ephemeral binds correctly never appear.
-- hl.unbind is faked as a no-op so a previous run's generated unbinds don't
-- suppress anything from this scan: every scan recomputes the full live
-- universe from scratch against the current allowlist.

local mode = arg[1]
local keep

if mode == "unbinds" then
  keep = {}
  local keep_file = assert(arg[2], "unbinds mode needs a keep-file path")
  for line in io.lines(keep_file) do
    local trimmed = line:gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed ~= "" and not trimmed:match("^#") then
      local keys = trimmed:match("^([^\t]+)")
      if keys then
        keep[(keys:gsub("%s+$", ""))] = true
      end
    end
  end
end

-- Stand-in for every Hyprland value the config reads while only its binds
-- matter. It has to survive the loops and comparisons a config runs at load
-- time, so it is Omarchy 4.5's own (omarchy-menu-keybindings), not the bare
-- __index/__call one this scan had until 2026-11-13: that one raised on
-- 4.5's qconsole.lua:127 (`mon.scale > 0`) and ended the scan there, before
-- the theme's hyprland.lua and every ~/.config/hypr file.
--
-- A collection answers its first index and `list[#list]` (#list is 0) with the
-- stand-in and every other number with nil, so `while list[i] do` ends, and
-- `ipairs()` over it yields nothing (below). Answering every number made
-- ipairs walk forever over `hl.get_windows()` in looknfeel.lua's video
-- checker, and the scan hung at full CPU (2026-10-11).
local noop
noop = setmetatable({}, {
  __index = function(_, key)
    if type(key) == "number" and key ~= 1 and key ~= 0 then
      return nil
    end
    return noop
  end,
  __call = function()
    return noop
  end,
  __len = function() return 0 end,
  __lt = function() return false end,
  __le = function() return false end,
  __unm = function() return 0 end,
  __add = function() return 0 end,
  __sub = function() return 0 end,
  __mul = function() return 0 end,
  __div = function() return 0 end,
  __mod = function() return 0 end,
  __idiv = function() return 0 end,
  __pow = function() return 0 end,
  __concat = function(left, right)
    if rawequal(left, noop) then
      return tostring(right)
    end
    return tostring(left)
  end,
  __tostring = function() return "" end,
})

local raw_ipairs = ipairs
function ipairs(list)
  if rawequal(list, noop) then
    return function() end, list, 0
  end
  return raw_ipairs(list)
end

-- A dispatcher call (hl.dsp.window.close(), etc.) must return a plain,
-- metatable-free table: helpers.lua's command_from() probes fields like
-- .omarchy/.launch/.webapp/.tui with `if value.field then` to decide how to
-- stringify a dispatcher, and the shared `noop` answers every such probe
-- truthily (its own metatable), which sends it down the wrong branch and
-- then fails trying to concatenate a string with that table.
local function dsp_proxy()
  return setmetatable({}, {
    __index = function()
      return dsp_proxy()
    end,
    __call = function()
      return {}
    end,
  })
end

-- A later hl.bind() for the same combo replaces the earlier one at runtime
-- (that's exactly how window-switcher-bindings.lua turns SUPER+TAB from the
-- default "Next workspace" into "Window switcher: next" -- it's require'd
-- after the defaults). So descriptions are kept last-write-wins, while
-- `order` preserves first-seen position for stable, readable output.
local order = {}
local description_of = {}

hl = setmetatable({
  dsp = dsp_proxy(),
  bind = function(keys, dispatcher, opts)
    opts = opts or {}
    local key = tostring(keys)

    if description_of[key] == nil then
      order[#order + 1] = key
    end
    description_of[key] = opts.description or ""

    return noop
  end,
  unbind = function() end,
  get_config = function()
    return nil
  end,
}, {
  __index = function()
    return noop
  end,
})

local config = os.getenv("HOME") .. "/.config/hypr/hyprland.lua"
local file = io.open(config, "r")
local dump_file = mode == "unbinds" and arg[3] or nil

if dump_file then
  if file then file:close() end
  for line in io.lines(dump_file) do
    local keys, description = line:match("^([^\t#][^\t]*)\t(.*)$")
    if keys then
      if description_of[keys] == nil then
        order[#order + 1] = keys
      end
      description_of[keys] = description
    end
  end
elseif file then
  file:close()
  -- A runaway loop in the config ends here instead of hanging apply.sh.
  debug.sethook(function()
    error("instruction limit exceeded")
  end, "", 50000000)
  local ok, err = pcall(dofile, config)
  debug.sethook()
  if not ok then
    -- A partial scan is worse than none: every bind after the error would be
    -- missing from it, so hypr.sh keeps the previous keybind files instead.
    io.stderr:write("[keybind-scan] the config raised an error mid-scan, so the scan is incomplete: " .. tostring(err) .. "\n")
    os.exit(1)
  end
else
  io.stderr:write("[keybind-scan] " .. config .. " not found\n")
  os.exit(1)
end

for _, key in ipairs(order) do
  local description = description_of[key]

  if mode == "unbinds" then
    if not keep[key] then
      print(string.format("hl.unbind(%q) -- %s", key, description))
    end
  else
    print(key .. "\t" .. description)
  end
end
