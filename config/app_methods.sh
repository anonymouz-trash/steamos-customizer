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
