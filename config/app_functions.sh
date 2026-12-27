#!/usr/bin/env bash
# Get the directory from which the script is started
# This is useful if you plan to start the script via global hotkey
# because of the assets and the the use of relative paths
# pwd=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

# colors section
blue='\033[1;34m'
cyan='\033[1;36m'
magenta='\033[1;35m'
red='\033[1;31m'
white='\033[1;37m'
nocolor='\033[0m'

# check current desktop
de=$XDG_CURRENT_DESKTOP

# check current linux system
if grep -q "steamos" /etc/os-release; then
    system_os="SteamOS"
elif grep -q "Arch Linux" /etc/os-release; then
    system_os="Arch Linux"
elif grep -q "CachyOS" /etc/os-release; then
    system_os="CachyOS"
elif grep -q "EndeavourOS" /etc/os-release; then
    system_os="EndeavourOS"
elif grep -q "Manjaro" /etc/os-release; then
    system_os="Manjaro"
elif grep -q "Garuda" /etc/os-release; then
    system_os="Garuda Linux"
else
    system_os="Something else (use at your own risk)"
fi

# Returns: 0 = update available, 1 = up to date, 2 = check failed
check_update() {
    local behind
    # Never prompt for credentials and give up after 10 seconds
    GIT_TERMINAL_PROMPT=0 timeout 10 git -C "$SCRIPT_DIR" fetch --quiet >/dev/null 2>&1 || return 2
    # Count the commits that exist upstream but not locally
    behind=$(git -C "$SCRIPT_DIR" rev-list --count 'HEAD..@{u}' 2>/dev/null) || return 2
    (( behind > 0 ))
}

update_script() {
    clear
    draw_logo

    local status=0 answer
    echo
    echo -e "${white}[+] Checking for updates...${nocolor}"
    check_update || status=$?

    case $status in
        0)
            echo -e "${blue}[+] Update available. New commits:${nocolor}"
            git -C "$SCRIPT_DIR" --no-pager log --oneline 'HEAD..@{u}'
            echo
            read -rp "Install update now? [y/N] " answer
            if [[ $answer =~ ^[Yy]$ ]]; then
                # Fast-forward only, so local work is never overwritten
                if git -C "$SCRIPT_DIR" merge --ff-only --quiet '@{u}'; then
                    echo -e "${blue}[+] Update installed, restarting...${nocolor}"
                    sleep 2
                    exec bash "$SCRIPT_PATH" "${SCRIPT_ARGS[@]}"
                else
                    echo -e "${red}[+] Update failed. Check 'git status' in ${SCRIPT_DIR}${nocolor}"
                fi
            else
                echo -e "${white}[+] Update skipped.${nocolor}"
            fi
            ;;
        1) echo -e "${blue}[+] Already up to date.${nocolor}" ;;
        *) echo -e "${red}[+] Update check failed (network, git repository or upstream branch missing).${nocolor}" ;;
    esac

    echo
    read -rp "Press Enter to continue..."
}

# Returns 0 only if pacman's DB and cache live on a writable filesystem and the cache dir exists
pacman_is_active(){
    command -v pacman >/dev/null 2>&1 || return 1
    command -v pacman-conf >/dev/null 2>&1 || return 1

    local dbpath cachedir
    dbpath=$(pacman-conf DBPath 2>/dev/null)
    cachedir=$(pacman-conf CacheDir 2>/dev/null | head -n1)

    [[ -n ${dbpath} && -d ${dbpath} ]] || return 1
    [[ -n ${cachedir} && -d ${cachedir} ]] || return 1

    # Check the filesystem that actually holds the pacman DB (-T = containing mount of that path)
    local opts
    for p in "${dbpath}" "${cachedir}"; do
        opts=$(findmnt -no OPTIONS -T "${p}" 2>/dev/null)
        [[ ,${opts}, == *,ro,* ]] && return 1
    done

    return 0
}

draw_logo() {
    echo -e "${blue}"
    cat << "EOF"

   ______                 ____  ____  _____         __             _
  / __/ /____ ___ ___ _  / __ \/ __/ / ___/_ _____ / /____  __ _  (_)__ ___ ____
 _\ \/ __/ -_) _ `/  ' \/ /_/ /\ \  / /__/ // (_-</ __/ _ \/  ' \/ /_ // -_) __/
/___/\__/\__/\_,_/_/_/_/\____/___/  \___/\_,_/___/\__/\___/_/_/_/_//__/\__/_/

EOF
    echo -e "${nocolor}"
}

draw_menu() {
    echo -e "${white}"
    cat << "EOF"
========================================================================

  1) Update SteamOS
  2) Update Flatpaks
  3) Clean SteamOS                (unused pacman + flatpak cache, etc.)

  4) >> System section            (Pacman, Flatpak, Wireguard)
  5) >> SteamOS plugin section    (like Decky Loader, EmuDeck, NSL, ...)
  6) >> KDE Themeing section

  7) Settings / Credits

  q) Exit

========================================================================
EOF
    echo -e "${nocolor}"
}

draw_system_menu() {
    echo -e "${white}"
    cat << "EOF"
========================================================================

  1) Enable (or change) the "sudo" password
  2) (Re-)Enable Pacman
  3) Install Pacman packages
  4) Install Flatpak packages

  5) Install firewall-cmd ruleset (for WLAN & Wireguard)
  6) Add Wireguard config to NetworkManager (+ start/stop script)
  7) Add NFS share toggle script & shortcuts
  8) Add "ISO mount / unmount" right-click option to Dolphin

  9) Create desktop shortcut for Steam Customizer

  b) Back
  q) Exit

========================================================================
EOF
    echo -e "${nocolor}"
}

draw_theme_menu() {
    echo -e "${white}"
    cat << "EOF"
========================================================================

  [ CURSOR ]                        [ GTK ]

    1) Bibata                         4) Lavanda
                                      5) Layan
  [ ICON ]                            6) WhiteSur

    2) Reversal                     [ KDE ]

  [ Terminal ]                        7) Lavanda
                                      8) Layan
    3) Steamfetch                     9) WhiteSur


  b) Back
  q) Exit

========================================================================
EOF
    echo -e "${nocolor}"
}

draw_plugin_menu() {
    echo -e "${white}"
    cat << "EOF"
========================================================================

  1) Decky Loader
  2) EmuDeck
  3) Non-Steam-Launcher

  4) GyroDSU (Steam Deck)
  5) GyroDSU (Steam Controller)
  6) GyroDSU (Combined Service)

  7) CryoUtilities

  8) Add Nintendo Switch 2 to ES-DE (experimental)

  b) Back
  q) Exit

========================================================================
EOF
    echo -e "${nocolor}"
}

draw_settings_menu() {
    echo -e "${white}"
    cat << "EOF"
========================================================================

    1) Show environment variables
    2) Check for script updates

    3) Show installed pacman packages
    4) Show installed flatpak packages

    5) Show credits

  b) Back
  q) Exit

========================================================================
EOF
    echo -e "${nocolor}"
}

draw_credits_menu() {
    echo -e "${white}"
    cat << "EOF"
========================================================================

Credits & Thanks ar going to:

  [   Reversal Icon Theme   ] https://github.com/yeyushengfan258/
  [   GTK/KDE/Icon Themes   ] https://github.com/vinceliuice
  [   Bibata Cursor Theme   ] https://github.com/ful1e5/Bibata_Cursor
  [    NonSteamLaunchers    ] https://github.com/moraroy/NonSteamLaunchers-On-Steam-Deck

  b) Back
  q) Exit

========================================================================
EOF
    echo -e "${nocolor}"
}
