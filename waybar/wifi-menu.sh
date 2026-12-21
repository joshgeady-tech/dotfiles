#!/usr/bin/env bash

if pkill -x fuzzel 2>/dev/null; then
    exit 0
fi

fuzzel_cmd=(
    fuzzel --dmenu
    --anchor=top-right
    --x-margin=14
    --y-margin=46
    --width=34
    --lines=10
    --prompt="  "
    --background=181825f0
    --text-color=cdd6f4ff
    --selection-color=89b4faff
    --selection-text-color=1e1e2eff
    --border-color=89b4fa40
    --border-width=1
    --border-radius=10
)

wifi_state=$(nmcli radio wifi)

if [[ "$wifi_state" != "enabled" ]]; then
    choice=$(printf "Turn Wi-Fi On" | "${fuzzel_cmd[@]}" --lines=1)
    [[ "$choice" == "Turn Wi-Fi On" ]] && nmcli radio wifi on
    exit 0
fi

wifi_list=$(nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list | awk -F':' '
{
    in_use = $1
    signal = $2
    sec = $3
    ssid = substr($0, length($1 $2 $3) + 4)
    gsub(/\\:/, ":", ssid)
    gsub(/\\\\/, "\\", ssid)
    if (ssid == "" || seen[ssid]++) next
    icon = (in_use == "*") ? "●" : "○"
    lock = (sec != "" && sec != "--") ? " " : ""
    printf "%s %s  [%s%%]%s\n", icon, ssid, signal, lock
}')

menu_items=""
[[ -n "$wifi_list" ]] && menu_items+="$wifi_list\n"
menu_items+="Rescan Networks\nTurn Wi-Fi Off"

choice=$(printf "%b" "$menu_items" | "${fuzzel_cmd[@]}")
[[ -z "$choice" ]] && exit 0

case "$choice" in
    "Turn Wi-Fi Off")
        nmcli radio wifi off
        ;;
    "Rescan Networks")
        nmcli device wifi rescan 2>/dev/null
        exec "$0"
        ;;
    ●*)
        ssid=$(sed -E 's/^● (.*)  \[[0-9]+%\].*/\1/' <<< "$choice")
        nmcli connection down id "$ssid"
        ;;
    ○*)
        ssid=$(sed -E 's/^○ (.*)  \[[0-9]+%\].*/\1/' <<< "$choice")
        if nmcli -t -f NAME connection show | grep -Fxq "$ssid"; then
            nmcli connection up id "$ssid"
        elif [[ "$choice" == *""* ]]; then
            pass=$(printf "" | "${fuzzel_cmd[@]}" --password --lines=0 --prompt="Password ($ssid): ")
            [[ -n "$pass" ]] && nmcli device wifi connect "$ssid" password "$pass"
        else
            nmcli device wifi connect "$ssid"
        fi
        ;;
esac
