local icons = require("icons")
local colors = require("colors")
local settings = require("settings")

-- GlobalProtect status: connected when a utun interface is an active IPv4 route
-- in `scutil --nwi`. (GlobalProtect keeps utun's address after disconnecting,
-- so ifconfig alone is not reliable.)
local vpn = sbar.add("item", "widgets.vpn", {
  position = "right",
  icon = {
    string = icons.vpn.disconnected,
    color = colors.grey,
    font = { style = settings.font.style_map["Regular"], size = 16.0 },
  },
  label = { drawing = false },
  update_freq = 5,
})

local function update()
  sbar.exec("scutil --nwi | awk '/^IPv6/{exit} $1 ~ /^utun[0-9]+$/ && $2 == \":\" {print $1; exit}'", function(out)
    local connected = out ~= nil and out ~= ""
    vpn:set({
      icon = {
        string = connected and icons.vpn.connected or icons.vpn.disconnected,
        color = connected and colors.green or colors.grey,
      },
    })
  end)
end

vpn:subscribe({ "routine", "forced", "system_woke", "wifi_change" }, update)

-- Open GlobalProtect's menu bar popover by clicking its status item.
-- Needs Accessibility permission for sketchybar.
vpn:subscribe("mouse.clicked", function()
  sbar.exec([[osascript -e 'tell application "System Events" to tell process "GlobalProtect" to click menu bar item 1 of menu bar 2']])
end)

sbar.add("bracket", "widgets.vpn.bracket", { vpn.name }, {
  background = { color = colors.bg1 }
})

sbar.add("item", "widgets.vpn.padding", { position = "right", width = settings.group_paddings })
