local M = {}

-- Apps
M.terminal      = "kitty"
M.fileManager   = "dolphin"
M.menu          = "rofi -show drun"
M.menu_window   = "rofi -show window -theme $HOME/.config/rofi/window-switcher.rasi"
M.browser       = "firefox"
M.lock          = "hyprlock"
M.logout        = "wlogout -b 5 -c 0 -r 0 -p layer-shell"
M.awww          = "awww-daemon"
M.jp_input      = "fcitx5-remote -r & fcitx5 -d --replace"

-- quickshell
M.qs_shell = "qs -p $HOME/.config/quickshell/shell.qml"
M.qs_book = "qs -p $HOME/.config/quickshell/book/shell.qml"
M.qs_wallpaper = "qs -p $HOME/.config/quickshell/wallpaper/shell.qml"
M.qs_wallpaper_toggle = "qs -p $HOME/.config/quickshell/wallpaper/shell.qml ipc call wallpaper toggle"

-- Scripts
local scripts = "$HOME/.config/hypr/scripts/"
M.change_wallpaper = scripts .. "change_wallpaper.sh"
M.show_keys = scripts .. "show_keys.sh"

return M
