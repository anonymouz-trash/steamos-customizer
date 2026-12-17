# ---------------------------------------------------------------
# steamfetch - DietPi-style system summary for the Steam Deck
# Pure bash (builtins, /proc and /sys); only df and the optional
# lspci are external. Language independent: LC_ALL=C is set locally.
#
# Paste this block at the END of your ~/.bashrc
# ---------------------------------------------------------------

# Print one disk line: __steamfetch_disk <label> <path>
__steamfetch_disk() {
    local label=$1 path=$2 dev total used avail pct mnt p t10 f10
    { read -r; read -r dev total used avail pct mnt; } < <(df -Pk "$path" 2>/dev/null)
    [[ $total =~ ^[0-9]+$ && $total -gt 0 ]] || return 1
    p=$(( used * 1000 / total ))
    t10=$(( total * 10 / 1048576 ))
    f10=$(( avail * 10 / 1048576 ))
    printf '%s'"$blue"'-'"$rst"' %s : %d.%d%% used : %d.%d GiB free of %d.%d GiB%s\n' \
        "$__sf_white" "$label" $(( p / 10 )) $(( p % 10 )) \
        $(( f10 / 10 )) $(( f10 % 10 )) $(( t10 / 10 )) $(( t10 % 10 )) "$__sf_rst"
}

steamfetch() {
    local LC_ALL=C   # force untranslated output for everything below

    # Colors: Steam blue for the bars, white for the text
    local blue=$'\e[38;5;39m'
    __sf_white=$'\e[97m'
    __sf_rst=$'\e[0m'
    local white=$__sf_white rst=$__sf_rst

    local bar
    printf -v bar '%53s' ''
    bar=${bar// /─}

    # --- OS name (parsed, so /etc/os-release is not sourced) ---
    local os="" k v
    while IFS='=' read -r k v; do
        [[ $k == PRETTY_NAME ]] && { v=${v#\"}; os=${v%\"}; break; }
    done < /etc/os-release
    [[ -n $os ]] || os="Linux"

    # --- Kernel ---
    local kernel
    read -r kernel < /proc/sys/kernel/osrelease

    # --- Device model (DMI product name, mapped to Steam Deck names) ---
    local model="" arch=$HOSTTYPE
    [[ -r /sys/devices/virtual/dmi/id/product_name ]] && read -r model < /sys/devices/virtual/dmi/id/product_name
    case $model in
        Jupiter) model="Steam Deck LCD" ;;
        Galileo) model="Steam Deck OLED" ;;
        "")      model="Unknown" ;;
    esac

    # --- Uptime ---
    local up s d h m uptime_str
    read -r up _ < /proc/uptime
    s=${up%.*}
    d=$(( s / 86400 )); h=$(( s % 86400 / 3600 )); m=$(( s % 3600 / 60 ))
    uptime_str="up"
    (( d > 0 )) && uptime_str+=" $d day$([[ $d -ne 1 ]] && echo s),"
    (( d > 0 || h > 0 )) && uptime_str+=" $h hour$([[ $h -ne 1 ]] && echo s),"
    uptime_str+=" $m minute$([[ $m -ne 1 ]] && echo s)"

    # --- CPU model ---
    local cpu="" key val
    while IFS=: read -r key val; do
        [[ $key == "model name"* ]] && { cpu=${val# }; break; }
    done < /proc/cpuinfo
    cpu=${cpu%% with Radeon*}
    cpu=${cpu//(R)/}
    cpu=${cpu//(TM)/}

    # --- GPU (lspci is optional) ---
    local gpu="n/a" line re='\[([^]]+)\]$'
    if command -v lspci > /dev/null 2>&1; then
        while IFS= read -r line; do
            if [[ $line == *"VGA compatible"* || $line == *"Display controller"* || $line == *"3D controller"* ]]; then
                gpu=${line#*: }
                gpu=${gpu% (rev *}
                [[ $gpu =~ $re ]] && gpu="AMD ${BASH_REMATCH[1]}"
                break
            fi
        done < <(lspci 2>/dev/null)
    fi

    # --- CPU temperature ---
    local temp="" t name c f hw
    for hw in /sys/class/hwmon/hwmon*; do
        [[ -r $hw/name ]] || continue
        read -r name < "$hw/name"
        if [[ $name == k10temp || $name == zenpower || $name == coretemp ]]; then
            [[ -r $hw/temp1_input ]] && { read -r t < "$hw/temp1_input"; break; }
        fi
    done
    [[ -z $t && -r /sys/class/thermal/thermal_zone0/temp ]] && read -r t < /sys/class/thermal/thermal_zone0/temp
    if [[ $t =~ ^[0-9]+$ ]]; then
        c=$(( t / 1000 )); f=$(( c * 9 / 5 + 32 ))
        temp="${c} °C / ${f} °F"
    else
        temp="n/a"
    fi

    # --- RAM (/proc/meminfo field names are never translated) ---
    local mt=0 ma=0 mk mv
    while read -r mk mv _; do
        case $mk in
            MemTotal:)     mt=$mv ;;
            MemAvailable:) ma=$mv ;;
        esac
    done < /proc/meminfo
    local ram_str="$(( (mt - ma) / 1024 )) of $(( mt / 1024 )) MiB ($(( (mt - ma) * 100 / (mt > 0 ? mt : 1) ))%)"

    # --- SD card: first mounted /dev/mmcblk*p* partition ---
    local sd_mount="" dev mnt
    while read -r dev mnt _; do
        if [[ $dev == /dev/mmcblk*p* ]]; then
            sd_mount=$(printf '%b' "$mnt")   # decode \040 etc. in mount paths
            break
        fi
    done < /proc/mounts

    # --- Output ---
    echo
    printf '%s%s%s\n' "$blue" "$bar" "$rst"
    printf '%s%s : %(%H:%M - %a %m/%d/%y)T%s\n' "$white" "$os" -1 "$rst"
    printf '%s%s%s\n' "$blue" "$bar" "$rst"
    printf '%s'"$blue"'-'"$rst"' %-13s: %s (%s)%s\n' "$white" "Device model" "$model" "$arch" "$rst"
    printf '%s'"$blue"'-'"$rst"' %-13s: %s%s\n' "$white" "Kernel"       "$kernel"     "$rst"
    printf '%s'"$blue"'-'"$rst"' %-13s: %s%s\n' "$white" "Uptime"       "$uptime_str" "$rst"
    printf '%s'"$blue"'-'"$rst"' %-13s: %s%s\n' "$white" "CPU"          "$cpu"        "$rst"
    printf '%s'"$blue"'-'"$rst"' %-13s: %s%s\n' "$white" "GPU"          "$gpu"        "$rst"
    printf '%s'"$blue"'-'"$rst"' %-13s: %s%s\n' "$white" "CPU temp"     "$temp"       "$rst"
    printf '%s'"$blue"'-'"$rst"' %-13s: %s%s\n' "$white" "RAM usage"    "$ram_str"    "$rst"
    printf '%s%s%s\n' "$blue" "$bar" "$rst"
    printf '%sDisk Usage :%s\n' "$white" "$rst"
    __steamfetch_disk "/home" /home
    [[ -n $sd_mount ]] && __steamfetch_disk "SD ($sd_mount)" "$sd_mount"
    printf '%s%s%s\n' "$blue" "$bar" "$rst"
    echo
}

# Run only in interactive shells
case $- in
    *i*) steamfetch ;;
esac
