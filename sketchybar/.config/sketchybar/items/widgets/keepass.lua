local colors = require("colors")
local settings = require("settings")
local app_icons = require("helpers.app_icons")

-- Entry name and vault path live in ~/.config/keepass-otp/config (not in git).
-- See ~/.dotfiles/sketchybar/README.md.
local otp_script = os.getenv("HOME") .. "/.config/sketchybar/helpers/keepass_otp.sh"

local keepass = sbar.add("item", "widgets.keepass", {
  position = "right",
  icon = {
    string = app_icons["KeePassXC"],
    font = "sketchybar-app-font:Regular:15.0",
    color = colors.white,
  },
  label = { drawing = false },
  popup = { align = "center" },
})

local popup_width = 130

-- Every popup row: fixed width, centred label, no inherited paddings.
local function popup_row(name, label)
  label.width = popup_width
  label.align = "center"
  label.padding_left = 0
  label.padding_right = 0
  return sbar.add("item", name, {
    position = "popup." .. keepass.name,
    padding_left = 0,
    padding_right = 0,
    icon = { drawing = false },
    label = label,
  })
end

local otp_title = popup_row("widgets.keepass.title", {
  string = "KeePassXC",
  color = colors.grey,
  font = { style = settings.font.style_map["Bold"], size = 12.0 },
})

local otp_code = popup_row("widgets.keepass.code", {
  string = "…",
  color = colors.white,
  font = { family = settings.font.numbers, size = 16.0 },
})

local otp_hint = popup_row("widgets.keepass.hint", {
  string = "click code to copy",
  color = colors.grey,
  font = { size = 10.0 },
})

local current = nil

local function hide()
  keepass:set({ popup = { drawing = false } })
  current = nil
end

local function fetch()
  otp_code:set({ label = { string = "…", color = colors.white } })
  otp_hint:set({ label = { string = "unlocking…" } })
  sbar.exec(otp_script .. "; echo \"|$?\"", function(out)
    local title, code, status = out:match("^(.-)\t(%d+)|(%d+)")
    if not status then status = out:match("|(%d+)%s*$") end
    if status == "0" and code then
      current = code
      otp_title:set({ label = { string = title } })
      local remaining = 30 - (os.time() % 30)
      otp_code:set({ label = { string = code:sub(1, 3) .. " " .. code:sub(4), color = colors.green } })
      otp_hint:set({ label = { string = remaining .. "s · click to copy" } })
    else
      current = nil
      local msg = ({ ["2"] = "no Keychain password", ["3"] = "entry not found", ["4"] = "no local config" })[status] or "unlock failed"
      otp_code:set({ label = { string = "error", color = colors.red } })
      otp_hint:set({ label = { string = msg } })
    end
  end)
end

keepass:subscribe("mouse.clicked", function(env)
  if env.BUTTON == "right" then
    sbar.exec("open -a KeePassXC")
    return
  end
  if keepass:query().popup.drawing == "on" then
    hide()
  else
    keepass:set({ popup = { drawing = true } })
    fetch()
  end
end)

local function copy()
  if not current then return end
  sbar.exec("printf %s " .. current .. " | pbcopy")
  hide()
end

otp_code:subscribe("mouse.clicked", copy)
otp_hint:subscribe("mouse.clicked", copy)
keepass:subscribe("mouse.exited.global", hide)

sbar.add("bracket", "widgets.keepass.bracket", { keepass.name }, {
  background = { color = colors.bg1 }
})

sbar.add("item", "widgets.keepass.padding", { position = "right", width = settings.group_paddings })
