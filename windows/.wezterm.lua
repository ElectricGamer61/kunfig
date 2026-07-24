-- Windows port of kunchenguid/dotfiles home/.config/wezterm/wezterm.lua.
-- Differences from the macOS original, all deliberate:
--   default_domain      opens straight into WSL instead of a Windows shell
--   font_with_fallback  covers glyphs Hack Nerd Font itself does not ship
--   window_decorations  keeps the title bar; Windows has no macOS traffic lights
--   opaque background    see the note below
local wezterm = require("wezterm")
local config = wezterm.config_builder()

config.default_domain = "WSL:Ubuntu"
config.color_scheme = "rose-pine-moon"
config.font = wezterm.font_with_fallback({
  "Hack Nerd Font",
  "Symbols Nerd Font Mono",
})
config.font_size = 15.0
config.hide_tab_bar_if_only_one_tab = true
config.window_decorations = "TITLE | RESIZE"

-- Kun's config gets its frosted, gradient-looking background from
-- macos_window_background_blur = 50, not from opacity alone. Windows 11's
-- equivalent is the Acrylic system backdrop, which blurs what is behind the
-- window instead of just fading it.
--
-- These two settings work as a pair: the backdrop is only visible where the
-- window background is not painted, so opacity has to be 0 for Acrylic to show
-- through. Text and UI stay fully opaque - this is a blur, not transparency.
config.window_background_opacity = 0
config.win32_system_backdrop = "Acrylic"

return config
