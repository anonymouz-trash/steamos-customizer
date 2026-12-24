#!/usr/bin/env bash

update_steamos(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Running SteamOS updates...${nocolor}\n"
    steamos-update
    echo
    read -p "Press any key to resume ..."
}

update_flatpaks(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Running Flatpak updates...${nocolor}\n"
    flatpak update
    echo
    read -p "Press any key to resume ..."
}

update_pacman(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Running Pacman updates...${nocolor}\n"
    sudo pacman -Syu
    echo
    read -p "Press any key to resume ..."
}

clean_steamos(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Cleaning SteamOS...${nocolor}\n"

    local use_pacman=0
    pacman_is_active && use_pacman=1

    cache_size=$(du -sh ~/.cache)
    flatpak_size=$(du -sh ~/.cache/flatpak 2>/dev/null)
    echo -e "${cyan} Size of current user's cache: ${nocolor}  ${cache_size}\n"
    echo -e "${cyan} Size of flatpak cache:        ${nocolor}  ${flatpak_size}\n"

    if (( use_pacman )); then
        paccache_size=$(du -sh /var/cache/pacman/pkg)
        echo -e "${cyan} Size of pacman cache:         ${nocolor}  ${paccache_size}\n"
        echo
        read -p 'Remove ALL cached pacman packages (y) or only uninstalled ones (N)? [y/N] ' input
        if [[ ${input} == "y" ]]; then
            sudo pacman -Scc
        else
            sudo pacman -Sc
        fi

        # Orphans: guard against empty output (wc -l returns 1 for an empty string)
        unused=$(pacman -Qtdq)
        if [[ -n ${unused} ]]; then
            echo -e "\n${cyan} Packages not required by any other package: ${nocolor}\n"
            echo -e "${red}${unused}${nocolor}\n"
            read -p 'Do you want to remove these packages? [y/N] ' input
            if [[ ${input} == "y" ]]; then
                # Use the already collected list instead of calling yay again
                sudo pacman -Rnsc ${unused}
            fi
        fi
    else
        echo -e "${yellow} Pacman is not active (read-only root or no keyring), skipping pacman section.${nocolor}\n"
    fi

    echo
    read -p 'Remove all unused flatpak packages (orphaned runtimes, old SDKs)? [y/N] ' input
    if [[ ${input} == "y" ]]; then
        flatpak uninstall --unused --user
    fi

    echo
    read -p 'Delete the contents of ~/.cache? [y/N] ' input
    if [[ ${input} == "y" ]]; then
        rm -rfv ~/.cache/*
    fi
    clear
    draw_logo
    cache_size=$(du -sh ~/.cache)
    flatpak_size=$(du -sh ~/.cache/flatpak 2>/dev/null)
    echo
    echo -e "${cyan} Size of current user's cache: ${nocolor}  ${cache_size}\n"
    (( use_pacman )) && echo -e "${cyan} Size of pacman cache:         ${nocolor}  $(du -sh /var/cache/pacman/pkg)\n"
    echo -e "${cyan} Size of flatpak cache:        ${nocolor}  ${flatpak_size}\n"
    echo
    read -p "Press any key to resume ..."
    unset paccache_size cache_size flatpak_size unused input use_pacman
}

enable_sudo(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Enable (or change) the 'sudo' password...${nocolor}\n"
    passwd
    echo
    read -p "Press any key to resume ..."
}

create_desktop-shortcut(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Create desktop & start menu shortcut for SteamOS-Customizer...${nocolor}\n"
    if [ -f ${app_home}/.local/share/applications/steamos-customizer.desktop ]; then
        echo
        read -p 'Shortcuts already exists. Do you want to delete them? [y/N] ' input
        if [[ ${input} == "y" ]]; then
            rm -fv ${app_home}/.local/share/applications/steamos-customizer.desktop
            rm -fv ${app_home}/Desktop/steamos-customizer.desktop
        fi
    else
        sed -i "s|^Exec=.*|Exec=konsole -e ${SCRIPT_PATH}/start.sh|" ./assets/app_steamos-customizer.desktop
        cp -v ./assets/app_steamos-customizer.desktop ${app_home}/.local/share/applications/steamos-customizer.desktop
        cp -v ./assets/app_steamos-customizer.desktop ${app_home}/Desktop/steamos-customizer.desktop
    fi
    echo
    read -p "Press any key to resume ..."
}

show_inst_pkg_official() {
    clear
    draw_logo

    local pkglist
    pkglist=$(comm -23 <(pacman -Qeq | sort -u) <(xargs -n 1 pactree -u <<< "${@}" | sort -u))

    if [ -z "$pkglist" ]; then
        echo "No suitable Packets found."
        return
    fi

    printf "%-15s %-35s %s\n" "Size (MB)" "Packet" "Description"
    printf '%s\n' "--------------------------------------------------------------------------------"

    LC_ALL=C pacman -Qi $pkglist | awk -v RS="" -F"\n" '
    {
        name=""; desc=""; size="";
        for (i=1; i<=NF; i++) {
            if ($i ~ /^Name/)            { split($i, a, ": "); name=a[2] }
            if ($i ~ /^Description/)     { split($i, a, ": "); desc=a[2] }
            if ($i ~ /^Installed Size/)  { split($i, a, ": "); size=a[2] }
        }
        split(size, s, " ")
        num=s[1]; unit=s[2]
        if (unit == "KiB")      mb = num/1024
        else if (unit == "MiB") mb = num
        else if (unit == "GiB") mb = num*1024
        else                    mb = 0
        printf "%.2f\t%s\t%s\n", mb, name, desc
    }' | sort -t$'\t' -k1 -n | while IFS=$'\t' read -r size name desc; do
        printf "%-15s %-35s %s\n" "$size" "$name" "$desc"
    done
    echo
    read -p "Press any key to resume ..."
}

show_inst_pkg_flatpak() {
    clear
    draw_logo

    if ! command -v flatpak >/dev/null 2>&1; then
        echo "Flatpak is not installed."
        read -n 1 -s -r -p "Press any key to resume ..."
        return 1
    fi

    local pkglist
    # All arguments are application IDs to exclude from the list
    pkglist=$(LC_ALL=C.UTF-8 flatpak list --app --columns=application,size,description |
        awk -F'\t' -v skip="$*" '
        BEGIN {
            n = split(skip, s, /[[:space:]]+/)
            for (i = 1; i <= n; i++) exclude[s[i]] = 1
        }
        $1 != "" && !($1 in exclude) {
            # Split size into number and unit (flatpak uses a non-breaking space)
            num = $2 + 0
            unit = $2
            gsub(/[^A-Za-z]/, "", unit)

            # Flatpak reports decimal units, convert to MiB like the pacman version
            if (unit == "kB")      bytes = num * 1000
            else if (unit == "MB") bytes = num * 1000 * 1000
            else if (unit == "GB") bytes = num * 1000 * 1000 * 1000
            else if (unit == "TB") bytes = num * 1000 * 1000 * 1000 * 1000
            else                   bytes = num

            printf "%.2f\t%s\t%s\n", bytes / 1048576, $1, $3
        }' | sort -t$'\t' -k1,1n)

    if [ -z "$pkglist" ]; then
        echo "No suitable Packets found."
        read -n 1 -s -r -p "Press any key to resume ..."
        return
    fi

    printf "%-15s %-45s %s\n" "Size (MB)" "Packet" "Description"
    printf '%s\n' "------------------------------------------------------------------------------------------"

    while IFS=$'\t' read -r size name desc; do
        printf "%-15s %-45s %s\n" "$size" "$name" "$desc"
    done <<< "$pkglist"

    echo
    read -n 1 -s -r -p "Press any key to resume ..."
}

show_env_vars(){
    clear
    draw_logo
    echo -e "${white}"
    cat << EOF
========================================================================

  [ System ]

  System OS       = ${system_os}
  Desktop         = ${de,,}
  Shell           = $SHELL (if it's false, reboot)
  User home       = ${app_home}

  [ Script ]

  Script path     = ${SCRIPT_DIR}

========================================================================
EOF
    echo -e "${nocolor}"
    read -p "Press any key to resume ..."
}
