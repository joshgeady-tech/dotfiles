hl.on("hyprland.start", function ()
  hl.exec_cmd('mpvpaper -vs -o "no-audio loop hwdec=auto" ALL ~/Videos/Movies/Hollow_Knight_Silksong_Brightened_4K.mp4')
  hl.exec_cmd("quickshell")
  os.execute("hypridle &")
end )

