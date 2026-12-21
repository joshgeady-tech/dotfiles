hl.on("hyprland.start", function ()
  hl.exec_cmd('mpvpaper -vs -o "no-audio loop hwdec=auto" ALL ~/Videos/Movies/Hollow_Knight_Silksong_Brightened_4K.mp4')
  hl.exec_cmd(os.getenv("HOME") .. "/.config/waybar/autohide.py")
  hl.exec_cmd("nm-applet")
  hl.exec_cmd("blueman-applet")
end )

