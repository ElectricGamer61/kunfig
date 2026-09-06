-- Windows port of kunchenguid/dotfiles home/.config/wezterm/wezterm.lua.
-- Differences from the macOS original, all deliberate:
--   default_prog        opens PowerShell 7 natively (the starship prompt).
--                       install.ps1 -Mode wsl rewrites this one line to
--                       config.default_domain = "WSL:Ubuntu" so the WSL
--                       setup opens instead.
--   font_with_fallback  covers glyphs Hack Nerd Font itself does not ship
--   window_decorations  keeps the title bar; Windows has no macOS traffic lights
--   opaque background    see the note below
local wezterm = require("wezterm")
local config = wezterm.config_builder()

config.default_prog = { "pwsh.exe", "-NoLogo" }
config.color_scheme = "rose-pine-moon"

-- Load fonts straight from the per-user font folder rather than trusting the
-- system to publish them. Fonts installed per-user (no admin) land in
-- %LOCALAPPDATA%\Microsoft\Windows\Fonts and are registered under HKCU, but
-- DirectWrite does not reliably expose them to every application, so WezTerm
-- reports "Unable to load a font" on a fresh session even though the files and
-- registry entries are both present. Pointing font_dirs at that folder makes
-- WezTerm read the files itself and sidesteps system font registration.
local localappdata = os.getenv("LOCALAPPDATA")
-- font_dirs is searched before the system font list, and the system list is
-- still consulted afterwards, so the fallback entries below keep working.
if localappdata then
  config.font_dirs = { localappdata .. "\\Microsoft\\Windows\\Fonts" }
end

config.font = wezterm.font_with_fallback({
  "Hack Nerd Font",
  "Symbols Nerd Font Mono",
})
config.font_size = 15.0
config.hide_tab_bar_if_only_one_tab = true
config.window_decorations = "TITLE | RESIZE"

-- Acrylic (Windows' blur-behind material, closest equivalent to Kun's
-- macos_window_background_blur) is deliberately NOT used here. Windows' DWM
-- compositor swaps Acrylic to a flat, washed-out fallback render whenever the
-- window loses focus (tracked upstream: wezterm/wezterm#6979) - there is no
-- config override for that, it is a Windows compositor limitation, not a
-- WezTerm gap. Flat opacity instead: no blur, but stays legible and identical
-- whether the window is focused or not.
config.window_background_opacity = 0.93

return config
