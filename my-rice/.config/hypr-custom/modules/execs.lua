hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpm reload -n")

    hl.exec_cmd("quickshell")
    hl.exec_cmd("wl-paste --watch cliphist store")
    hl.exec_cmd("sh -c 'swaybg -i \"$(cat $HOME/.cache/current-wallpaper)\" -m fill &'")
    hl.exec_cmd("easyeffects")
    hl.dispatch(hl.dsp.focus({ workspace = wsStart }))
end)
