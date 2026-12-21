#!/usr/bin/env bash

if pkill -x fuzzel 2>/dev/null; then
    exit 0
fi

fuzzel_cmd=(
    fuzzel --dmenu
    --anchor=top-right
    --x-margin=14
    --y-margin=46
    --width=30
    --lines=8
    --prompt="  "
    --background=181825f0
    --text-color=cdd6f4ff
    --selection-color=89b4faff
    --selection-text-color=1e1e2eff
    --border-color=89b4fa40
    --border-width=1
    --border-radius=10
)

power_state=$(bluetoothctl show | awk '/Powered:/ {print $2}')

if [[ "$power_state" != "yes" ]]; then
    choice=$(printf "Turn Bluetooth On" | "${fuzzel_cmd[@]}" --lines=1)
    [[ "$choice" == "Turn Bluetooth On" ]] && bluetoothctl power on
    exit 0
fi

menu_items=""
while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    mac=$(awk '{print $2}' <<< "$line")
    name=$(cut -d' ' -f3- <<< "$line")
    if bluetoothctl info "$mac" | grep -q "Connected: yes"; then
        menu_items+="● $name [$mac]\n"
    else
        menu_items+="○ $name [$mac]\n"
    fi
done < <(bluetoothctl devices Paired)

menu_items+="Scan & Pair New Device\nTurn Bluetooth Off"

choice=$(printf "%b" "$menu_items" | "${fuzzel_cmd[@]}")
[[ -z "$choice" ]] && exit 0

case "$choice" in
    "Turn Bluetooth Off")
        bluetoothctl power off
        ;;
    "Scan & Pair New Device")
        bluetoothctl --timeout 5 scan on >/dev/null 2>&1
        new_list=""
        while IFS= read -r line; do
            [[ -z "$line" ]] && continue
            mac=$(awk '{print $2}' <<< "$line")
            name=$(cut -d' ' -f3- <<< "$line")
            new_list+="+ $name [$mac]\n"
        done < <(bluetoothctl devices)
        pick=$(printf "%b" "$new_list" | "${fuzzel_cmd[@]}")
        if [[ "$pick" == +* ]]; then
            mac=$(sed -n 's/.*\[\(.*\)\].*/\1/p' <<< "$pick")
            bluetoothctl pair "$mac"
            bluetoothctl trust "$mac"
            bluetoothctl connect "$mac"
        fi
        ;;
    ●*)
        mac=$(sed -n 's/.*\[\(.*\)\].*/\1/p' <<< "$choice")
        bluetoothctl disconnect "$mac"
        ;;
    ○*)
        mac=$(sed -n 's/.*\[\(.*\)\].*/\1/p' <<< "$choice")
        bluetoothctl connect "$mac"
        ;;
esac
