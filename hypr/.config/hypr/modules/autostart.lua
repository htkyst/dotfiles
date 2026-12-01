-- See https://wiki.hypr.land/configuring/core/autostart/

local app = require("modules.programs")

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
hl.on("hyprland.start", function () 
    hl.exec_cmd(app.awww)
    hl.exec_cmd(app.jp_input)

--  Quickshell
    hl.exec_cmd(app.qs_shell)
    hl.exec_cmd(app.qs_wallpaper)
end)

