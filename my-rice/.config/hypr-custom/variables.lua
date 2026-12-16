-- Programs
_G.terminal       = "kitty"
_G.browser        = "zen-browser"
_G.secondBrowser  = "brave"
_G.fileManager    = "dolphin"
_G.editor         = "code"
_G.secondEditor   = "pycharm"
_G.systemMonitor  = "btop"
_G.noteEditor     = "vim"
_G.gameCenter     = "steam"

-- Modifier
_G.mainMod = "SUPER"

-- Gaps & Borders
_G.gapsIn     = 8
_G.gapsOut    = 19
_G.borderSize = 2
_G.rounding   = 15

-- Decoration
_G.activeOpacity     = 0.9
_G.inactiveOpacity   = 0.8
_G.roundingPower     = 2.0

-- Shadow
_G.shadowEnabled     = true
_G.shadowRange       = 4
_G.shadowRenderPower = 3
_G.shadowColor       = 0xee1a1a1a

-- Blur
_G.blurEnabled       = true
_G.blurSize          = 3
_G.blurPasses        = 1
_G.blurVibrancy      = 0.17

-- Directions
_G.dirs = {
  { key = "left",  dir = "l" },
  { key = "right", dir = "r" },
  { key = "up",    dir = "u" },
  { key = "down",  dir = "d" },
}

-- Keybinds: Application
_G.kbTerminal       = _G.mainMod .. " + Return"
_G.kbFloatingTerminal = _G.mainMod .. " + ALT + Return"
_G.kbMenu           = _G.mainMod .. " + R"
_G.kbBrowser        = _G.mainMod .. " + B"
_G.kbSecondBrowser  = _G.mainMod .. " + SHIFT + B"
_G.kbFileManager    = _G.mainMod .. " + E"
_G.kbEditor         = _G.mainMod .. " + C"
_G.kbSecondEditor   = _G.mainMod .. " + SHIFT + C"
_G.kbSystemMonitor  = "CTRL + SHIFT + Escape"
_G.kbNoteEditor     = _G.mainMod .. " + N"
_G.kbGameCenter     = _G.mainMod .. " + G"

-- keybinds: window actions
_G.kbCloseWindow         = _G.mainMod .. " + Q"
_G.kbToggleFloat         = _G.mainMod .. " + Space"
_G.kbFullScreen          = _G.mainMod .. " + F"
_G.kbBorderedFullScreen  = _G.mainMod .. " + ALT + F"
_G.kbPinWindow           = _G.mainMod .. " + P"
_G.kbPiP = _G.mainMod .. " + SHIFT + Space"
--Special Workspace
_G.kbToggleSpecialWs     = _G.mainMod .. " + S"

-- Keybinds: Hardware (Volume & Brightness)
_G.kbVolumeUp   = "XF86AudioRaiseVolume"
_G.kbVolumeDown = "XF86AudioLowerVolume"
_G.kbVolumeMute = "XF86AudioMute"

_G.kbBrightUp   = "XF86MonBrightnessUp"
_G.kbBrightDown = "XF86MonBrightnessDown"

-- Keybinds: Quickshell
_G.kbLauncher = _G.mainMod .. " + SUPER_L"
_G.kbPower = _G.mainMod .. " + P"
_G.kbAnnotation = _G.mainMod .. " + CTRL + P"
_G.kbSetting = _G.mainMod .. " + S"

_G.wsGrid  = { cols = 5, rows = 5 }
_G.wsStart = 13

-- Keybinds: Utilities
_G.kbScreenshot      = _G.mainMod .. " + SHIFT + S "
_G.kbSaveScreenshot  = _G.mainMod .. " + CTRL + S "
_G.kbChangeWallpaper = _G.mainMod .. " + W "
_G.kbCopiedHistory   = _G.mainMod .. " + V "
_G.kbReadOnly        = _G.mainMod .. " + R "
_G.kbLockScreen      = _G.mainMod .. " + L "
_G.kbColorPicker     = _G.mainMod .. " + SHIFT + P "
_G.kbTextExtractor   = _G.mainMod .. " + SHIFT + T "

-- Keybinds: Security
_G.kbDebianSandbox = _G.mainMod .. " + SHIFT + Return"
_G.kbArchSandbox   = _G.mainMod .. " + T"
