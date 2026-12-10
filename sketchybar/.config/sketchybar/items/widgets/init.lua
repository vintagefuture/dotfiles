-- Right-side items load right-to-left: the first one sits next to the clock.
-- On screen (left → right): now playing | keepass | vpn · wifi | volume | cpu | battery | clock
-- (now playing is loaded after these, from items/init.lua.)
require("items.widgets.battery")  -- power
require("items.widgets.cpu")      -- system load
require("items.widgets.volume")   -- audio
require("items.widgets.wifi")     -- network
require("items.widgets.vpn")
require("items.widgets.keepass")  -- tools
