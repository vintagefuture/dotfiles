local icons = require("icons")
local colors = require("colors")

-- Now playing (Spotify): cover art, title/artist and a popup with controls.
--
-- macOS 15.4+ stopped giving third-party apps MediaRemote now-playing data,
-- so SketchyBar's built-in "media_change" event no longer fires. Instead we
-- listen to Spotify's own distributed notification, and fetch the cover from
-- Spotify's public oEmbed endpoint (the notification carries no artwork).
--
-- SketchyBar opens a popup on the *active* display, not the one clicked, so
-- the widget is built once per display, each copy pinned to its own screen.
-- Displays are counted at load: after plugging in a screen, reload the bar.
sbar.add("event", "spotify_change", "com.spotify.client.PlaybackStateChanged")

local cover_dir = (os.getenv("TMPDIR") or "/tmp/") .. "sketchybar_covers"
sbar.exec("mkdir -p '" .. cover_dir .. "'")

local function display_count()
  local p = io.popen("sketchybar --query displays 2>/dev/null")
  local out = p and p:read("*a") or ""
  if p then p:close() end
  local n = select(2, out:gsub('"arrangement%-id"', ""))
  return n > 0 and n or 1
end

-- One widget instance on one display.
local function build(display)
  local prefix = "media." .. display .. "."
  local self = {}

  self.cover = sbar.add("item", prefix .. "cover", {
    position = "right",
    display = display,
    background = {
      image = { scale = 0.4, corner_radius = 4 },
      color = colors.transparent,
    },
    label = { drawing = false },
    icon = { drawing = false },
    drawing = false,
    updates = true,
    popup = {
      align = "center",
      horizontal = true,
    }
  })

  self.artist = sbar.add("item", prefix .. "artist", {
    position = "right",
    display = display,
    drawing = false,
    padding_left = 3,
    padding_right = 0,
    width = 0,
    icon = { drawing = false },
    label = {
      width = 0,
      font = { size = 9 },
      color = colors.with_alpha(colors.white, 0.6),
      max_chars = 18,
      y_offset = 6,
    },
  })

  self.title = sbar.add("item", prefix .. "title", {
    position = "right",
    display = display,
    drawing = false,
    padding_left = 3,
    padding_right = 0,
    icon = { drawing = false },
    label = {
      font = { size = 11 },
      width = 0,
      max_chars = 16,
      y_offset = -5,
    },
  })

  local function button(name, icon, command)
    return sbar.add("item", prefix .. name, {
      position = "popup." .. self.cover.name,
      icon = { string = icon },
      label = { drawing = false },
      click_script = command,
    })
  end
  self.back = button("back", icons.media.back, "nowplaying-cli previous")
  -- Shows pause while playing and play while paused. The play state is
  -- unknown until Spotify's first event after a reload: play/pause until then.
  self.toggle = button("toggle", icons.media.play_pause, "nowplaying-cli togglePlayPause")
  self.next = button("next", icons.media.forward, "nowplaying-cli next")

  -- Title/artist slide out on hover and when a track starts.
  local interrupt = 0
  local function animate_detail(detail)
    if (not detail) then interrupt = interrupt - 1 end
    if interrupt > 0 and (not detail) then return end
    sbar.animate("tanh", 30, function()
      self.artist:set({ label = { width = detail and "dynamic" or 0 } })
      self.title:set({ label = { width = detail and "dynamic" or 0 } })
    end)
  end

  function self.peek()
    animate_detail(true)
    interrupt = interrupt + 1
    sbar.delay(5, animate_detail)
  end

  local function close_popup()
    self.cover:set({ popup = { drawing = false } })
  end

  self.cover:subscribe("mouse.clicked", function(env)
    if env.BUTTON == "right" then
      sbar.exec("open -a Spotify")
      return
    end
    self.cover:set({ popup = { drawing = "toggle" } })
  end)

  -- Close the controls once the mouse has left both the cover and the popup,
  -- after a short grace period for moving between the cover and the buttons.
  local hovered = {}
  local function close_if_idle()
    for _, h in pairs(hovered) do if h then return end end
    close_popup()
  end
  local function track(item, on_enter, on_exit)
    item:subscribe("mouse.entered", function()
      hovered[item.name] = true
      if on_enter then on_enter() end
    end)
    item:subscribe("mouse.exited", function()
      hovered[item.name] = false
      if on_exit then on_exit() end
      sbar.delay(0.4, close_if_idle)
    end)
  end
  track(self.cover,
    function() interrupt = interrupt + 1; animate_detail(true) end,
    function() animate_detail(false) end)
  for _, item in ipairs({ self.back, self.toggle, self.next }) do
    track(item)
  end
  self.cover:subscribe("mouse.exited.global", function()
    close_popup()
  end)

  return self
end

local widgets = {}
for d = 1, display_count() do
  widgets[#widgets + 1] = build(d)
end

local function each(fn)
  for _, w in ipairs(widgets) do fn(w) end
end

local function show(visible, title, artist)
  each(function(w)
    w.artist:set({ drawing = visible, label = artist or "" })
    w.title:set({ drawing = visible, label = title or "" })
    w.cover:set({ drawing = visible })
    if not visible then w.cover:set({ popup = { drawing = false } }) end
  end)
end

local function set_image(file)
  each(function(w)
    w.cover:set({ background = { image = { string = file or "", drawing = file and true or false } } })
  end)
end

-- Download (once per track), shrink and show the cover for a Spotify track id.
local current_track = nil
local function update_cover(track_id)
  if track_id == current_track then return end
  current_track = track_id
  local id = track_id:match("^spotify:track:([%w]+)$")
  if not id then
    set_image(nil)
    return
  end
  local file = cover_dir .. "/" .. id .. ".jpg"
  local cmd = "[ -s '" .. file .. "' ] || { "
    .. "url=$(curl -s -m 5 'https://open.spotify.com/oembed?url=spotify:track:" .. id .. "'"
    .. " | sed -n 's/.*\"thumbnail_url\":\"\\([^\"]*\\)\".*/\\1/p');"
    .. " [ -n \"$url\" ] && curl -s -m 5 -o '" .. file .. "' \"$url\""
    .. " && sips -Z 64 '" .. file .. "' >/dev/null; }; [ -s '" .. file .. "' ] && echo ok"
  sbar.exec(cmd, function(out)
    if current_track ~= track_id then return end -- track changed meanwhile
    set_image(out and out:find("ok") and file or nil)
  end)
end

-- Events are handled once, by a hidden item, and fanned out to every display.
local events = sbar.add("item", "media.events", { drawing = false, updates = true })

-- Visible while Spotify has a track (playing or paused), hidden once it stops
-- or quits. Title/artist peek out when playback starts.
events:subscribe("spotify_change", function(env)
  local info = type(env.INFO) == "table" and env.INFO or {}
  local state = info["Player State"]
  local visible = state == "Playing" or state == "Paused"

  show(visible, info["Name"], info["Artist"])
  each(function(w)
    w.toggle:set({ icon = state == "Playing" and icons.media.pause or icons.media.play })
  end)
  if visible then update_cover(info["Track ID"] or "") end
  if state == "Playing" then each(function(w) w.peek() end) end
end)

-- Spotify only announces changes, so on load and after wake read the current
-- track via nowplaying-cli (title/artist/artwork still work on macOS 26; the
-- play state does not, so the item is simply shown if Spotify has a track).
events:subscribe({ "forced", "system_woke" }, function()
  local file = cover_dir .. "/nowplaying.jpg"
  sbar.exec("pgrep -x Spotify >/dev/null || exit 0; "
    .. "nowplaying-cli get title artist; "
    .. "nowplaying-cli get artworkData | base64 -D > '" .. file .. "' 2>/dev/null "
    .. "&& sips -Z 64 '" .. file .. "' >/dev/null 2>&1", function(out)
    local title, artist = (out or ""):match("^([^\n]*)\n([^\n]*)")
    if not title or title == "" or title == "null" then
      show(false)
      return
    end
    current_track = "nowplaying"
    show(true, title, artist ~= "null" and artist or "")
    set_image(file)
  end)
end)
