#!/usr/bin/env bash

opt_packages(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Installing additional packages...${nocolor}\n"
    read -p 'Do you want to edit pacman package list before installing? [y/N] ' input
    if [[ ${input} == "y" ]]; then
        nano ./assets/opt_pkglist-pacman
    fi
    sudo pacman -S --needed - < <(grep -Ev '^[[:space:]]*(#|$)' ./assets/opt_pkglist-pacman)
    echo
    read -p "Press any key to resume ..."
}

opt_flatpaks(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Installing additional flatpak packages...${nocolor}\n"
    read -p 'Do you want to edit flatpak package list before installing? [y/N] ' input
    if [[ ${input} == "y" ]]; then
        nano ./assets/opt_pkglist-flatpak
    fi
    # Resolve a short name (e.g. "gimp") to a full Flatpak app ID via flathub
    resolve_flatpak_id() {
        local name="$1"
        # Already a full ID (contains a dot) -> use as-is
        [[ "$name" == *.* ]] && { print -r -- "$name"; return 0; }

        # Search flathub, match the application ID's last segment case-insensitively
        flatpak remote-ls --user --app --columns=application flathub 2>/dev/null \
            | grep -i -m1 -E "\.${name}\$"
    }
    while read -r app; do
        id="$(resolve_flatpak_id "$app")"
        if [[ -z "$id" ]]; then
            echo "Could not resolve Flatpak: $app" >&2
            continue
        fi
        flatpak install --user -y flathub "$id" < /dev/null
    done < <(grep -Ev '^[[:space:]]*(#|$)' ./assets/opt_pkglist-flatpak)
    echo
    read -p "Press any key to resume ..."
}

install_nsl(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Install NonSteamLaunchers On Steam Deck...${nocolor}\n"
    cd ~/.cache/steamos-customizer
    /bin/bash -c 'export logged_in_home=$(eval echo "~$(whoami)"); curl -Ls https://raw.githubusercontent.com/moraroy/NonSteamLaunchers-On-Steam-Deck/main/NonSteamLaunchers.sh | nohup /bin/bash'
    cd ${pwd}
    echo
    read -p "Press any key to resume ..."
}

install_decky(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Install Decky Loader...${nocolor}\n"
    cd ~/.cache/steamos-customizer
    sh -c 'rm -f /tmp/user_install_script.sh; if curl -S -s -L -O --output-dir /tmp/ --connect-timeout 60 https://github.com/SteamDeckHomebrew/decky-installer/releases/latest/download/user_install_script.sh; then bash /tmp/user_install_script.sh; else echo "Something went wrong, please report this if it is a bug"; read; fi'
    echo
    cd ${pwd}
    read -p "Press any key to resume ..."
}

install_emudeck(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Install EmuDeck...${nocolor}\n"
    if [ -f "$HOME/Applications/EmuDeck.AppImage" ]; then
        echo -e "\n${white}[+] ${blue}EmuDeck already installed, starting it...${nocolor}\n"
        $HOME/Applications/EmuDeck.AppImage
    else
        cd ~/.cache/steamos-customizer
        sh -c 'curl -L https://raw.githubusercontent.com/dragoonDorise/EmuDeck/main/install.sh | bash'
        echo
        cd ${pwd}
    fi
    read -p "Press any key to resume ..."
}

opt_wireguard(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Copy wireguard activate/deactivate script to ${app_home}/local/bin/wireguard-vpn${nocolor}\n"
    if [ -f "${app_home}/.local/bin/wireguard-vpn" ]; then
        read -r -p 'WireGuard script already exists! Do you want to remove it? [y/N] ' input
        if [[ "${input}" == "y" ]]; then
            # Bring the VPN down first if it is currently active
            if nmcli -t -f NAME connection show --active | grep -qxF "WireGuard VPN"; then
                nmcli connection down id "WireGuard VPN"
            fi
            # Remove the NetworkManager connection (only if it exists)
            if nmcli -t -f NAME connection show | grep -qxF "WireGuard VPN"; then
                nmcli connection delete id "WireGuard VPN"
                echo -e "${white}[+] ${blue}NetworkManager connection removed${nocolor}"
            else
                echo -e "${white}[+] ${blue}No NetworkManager connection named 'WireGuard VPN' found${nocolor}"
            fi
            # Remove the toggle script
            rm -v "${app_home}/.local/bin/wireguard-vpn"
            rm -v "${app_home}/.local/share/applications/wireguard-vpn.desktop"
            rm -v "${app_home}/Desktop/wireguard-vpn.desktop"
            # Optionally remove the PATH line that the installer added to .bashrc
            path_line='export PATH="$HOME/.local/bin:$PATH"'
            if grep -qxF "${path_line}" "${app_home}/.bashrc" 2>/dev/null; then
                echo
                read -r -p 'Also remove the ~/.local/bin PATH entry from .bashrc? [y/N] ' input
                if [[ "${input}" == "y" || "${input}" == "Y" ]]; then
                    cp "${app_home}/.bashrc" "${app_home}/.bashrc.bak"
                    grep -vxF "${path_line}" "${app_home}/.bashrc.bak" > "${app_home}/.bashrc"
                    echo -e "${white}[+] ${blue}PATH entry removed (backup: ${app_home}/.bashrc.bak)${nocolor}"
                fi
            fi
        fi
    else
        echo
        read -p "Please provide wg0.conf in import folder of the script and press any key to continue ..."
        echo
        if [ -f ./import/wg0.conf ]; then
            nmcli connection import type wireguard file ./import/wg0.conf
            nmcli connection modify wg0 connection.id "WireGuard VPN"
            mkdir -p "${app_home}/.local/bin"
            cp -v ./assets/opt_wireguard-vpn.sh ${app_home}/.local/bin/wireguard-vpn
            cp -c ./assets/opt_wireguard-vpn.desktop ${app_home}/.local/share/applications
            cp -c ./assets/opt_wireguard-vpn.desktop ${app_home}/Desktop
            # Make sure ~/.local/bin is in PATH for interactive shells
            if ! grep -qs '\.local/bin' "${app_home}/.bashrc"; then
                echo 'export PATH="$HOME/.local/bin:$PATH"' >> "${app_home}/.bashrc"
                echo
                echo -e "${white}[+] ${blue}Added ~/.local/bin to PATH in ${app_home}/.bashrc${nocolor}"
            fi
        else
            echo
            echo -e "\n${red}[+] ${white}./import/wg0.conf not found! Start again.${nocolor}\n"
        fi
    fi
    echo
    read -p "Press any key to resume ..."
}

opt_nas-toggle(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Copy NFS share mount/unmount script to ${app_home}/.local/bin/nas-toggle${nocolor}\n"
    if [ -f "${app_home}/.local/bin/nas-toggle" ]; then
        read -r -p 'NFS share script already exists! Do you want to remove it? [y/N] ' input
        if [[ "${input}" == "y" ]]; then
            rm -v "${app_home}/.local/bin/nfs-toggle"
            rm -v "${app_home}/.local/share/applications/nfs-toggle.desktop"
            rm -v "${app_home}/Desktop/nfs-toggle.desktop"
            # Optionally remove the PATH line that the installer added to .bashrc
            path_line='export PATH="$HOME/.local/bin:$PATH"'
            if grep -qxF "${path_line}" "${app_home}/.bashrc" 2>/dev/null; then
                echo
                read -r -p 'Also remove the ~/.local/bin PATH entry from .bashrc? [y/N] ' input
                if [[ "${input}" == "y" || "${input}" == "Y" ]]; then
                    cp "${app_home}/.bashrc" "${app_home}/.bashrc.bak"
                    grep -vxF "${path_line}" "${app_home}/.bashrc.bak" > "${app_home}/.bashrc"
                    echo -e "${white}[+] ${blue}PATH entry removed (backup: ${app_home}/.bashrc.bak)${nocolor}"
                fi
            fi
        fi
    else
        mkdir -p "${app_home}/.local/bin"
        cp -v ./assets/opt_nas-toggle.sh ${app_home}/.local/bin/nas-toggle
        cp -c ./assets/opt_nas-toggle.desktop ${app_home}/.local/share/applications
        cp -c ./assets/opt_nas-toggle.desktop ${app_home}/Desktop
        # Make sure ~/.local/bin is in PATH for interactive shells
        if ! grep -qs '\.local/bin' "${app_home}/.bashrc"; then
            echo 'export PATH="$HOME/.local/bin:$PATH"' >> "${app_home}/.bashrc"
            echo
            echo -e "${white}[+] ${blue}Added ~/.local/bin to PATH in ${app_home}/.bashrc${nocolor}"
        fi
    fi
    echo
    read -p "Press any key to resume ..."
}

opt_firewall(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Add preconfigured firewalld ruleset ...${nocolor}\n"
    sudo firewall-cmd --set-default-zone=drop
    sudo firewall-cmd --zone=drop --add-interface=lo --permanent
    sudo firewall-cmd --zone=public --add-interface=wg0 --permanent
    sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="192.168.178.0/24" port port="3389" protocol="tcp" accept'
    sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" port port="22000" protocol="tcp" accept'
    firewall-cmd --reload
    echo
    read -p "Press any key to resume ..."
}

opt_enable-pacman(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Enabling pacman ${purple}system-wide normally${blue}...${nocolor}\n"
    sudo steamos-readonly disable
    if [ -d /etc/pacman.d/gnupg ]; then
        sudo rm -rfv /etc/pacman.d/gnupg
    fi
    sudo pacman-key --init
    sudo pacman-key --populate archlinux
    sudo pacman-key --populate holo
    sudo pacman -Syu
    #sudo steamos-readonly enable
    echo
    read -p "Press any key to resume ..."
}

opt_gyrodsu-steamdeck(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Enabling GyroDSU for ${purple}Steam Deck${blue}...${nocolor}\n"
    bash <(curl -sL https://raw.githubusercontent.com/kmicki/SteamDeckGyroDSU/master/pkg/update.sh)
    echo
    read -p "Press any key to resume ..."
}

opt_gyrodsu-steamcontroller(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Enabling GyroDSU for ${purple}Steam Controller${blue}...${nocolor}\n"
    bash <(curl -sL https://raw.githubusercontent.com/dylangmarinus-stack/Steam-Controller-GyroDSU/main/pkg/install.sh)
    echo
    read -p "Press any key to resume ..."
}

opt_gyrodsu-combined(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Enabling GyroDSU ${purple}combined services${blue}...${nocolor}\n"
    cd ~/.cache/steamos-customizer
    git clone https://github.com/korph-jz/steamdeck-dsu-combiner.git
    cd steamdeck-dsu-combiner
    ./install.sh
    echo
    read -p "Press any key to resume ..."
}

opt_cryoutilities(){
    clear
    draw_logo
    echo -e "\n${white}[+] Installing CryoUtilities for ${purple}Steam Deck${nocolor}\n"
    curl https://raw.githubusercontent.com/CryoByte33/steam-deck-utilities/main/install.sh | bash -s --
    echo
    read -p "Press any key to resume ..."
}

opt_isomount(){
    clear
    draw_logo
    echo -e "\n${white}[+] ${blue}Add/Remove mount ISO option to right-click context menu in Dolphin.${nocolor}\n"
    if [ -f "${app_home}/.local/bin/iso-mount" ]; then
        read -r -p 'Context menu entry already exists! Do you want to remove it? [y/N] ' input
        if [[ "${input}" == "y" ]]; then
            ./assets/opt_iso-mount.sh uninstall
        fi
    else
        ./assets/opt_iso-mount.sh install
    fi
    echo
    read -p "Press any key to resume ..."
}

# ---------------------------------------------------------------------------
# Helper: insert a block before the LAST closing tag of an XML file
# Args: file  tag-name  presence-regex  block
# ---------------------------------------------------------------------------
_es_block_insert() {
    local file="$1" tag="$2" marker="$3" block="$4"
    local name last_line backup tmp
    name=$(basename -- "$file")

    if [[ ! -f "$file" ]]; then
        echo -e "\n${white}[+] ${red}Error: ${white}$file not found.${nocolor}" >&2
        return 1
    fi

    # Skip if already present (makes the function safe to re-run)
    if grep -qE "$marker" "$file"; then
        echo -e "\n${white}[+] ${blue}$name: already present - nothing to do.${nocolor}"
        return 0
    fi

    # Line number of the LAST closing tag (case-insensitive)
    last_line=$(grep -n -i "</${tag}>" "$file" | tail -n 1 | cut -d: -f1)
    if [[ -z "$last_line" ]]; then
        echo -e "\n${white}[+] ${red}Error: ${white}no </${tag}> tag found in $name.${nocolor}" >&2
        return 1
    fi

    # Backup before touching the file
    backup="${file}.bak.$(date +%Y%m%d-%H%M%S)"
    cp -- "$file" "$backup" || return 1

    # Rebuild: everything before the tag, the new block, then the rest
    tmp=$(mktemp) || return 1
    {
        head -n $((last_line - 1)) "$file"
        printf '\n%s\n' "$block"
        tail -n +"$last_line" "$file"
    } > "$tmp" && cat -- "$tmp" > "$file"
    rm -f -- "$tmp"

    echo -e "\n${white}[+] ${blue}$name: block inserted before line $last_line.${nocolor}"
    echo -e "${white}[+] ${blue}Backup: $backup${nocolor}"
}

# ---------------------------------------------------------------------------
# Helper: remove an exact block from a file again
# Args: file  presence-regex  block
# ---------------------------------------------------------------------------
_es_block_remove() {
    local file="$1" marker="$2" block="$3"
    local name content variant backup
    name=$(basename -- "$file")

    if [[ ! -f "$file" ]]; then
        echo -e "\n${white}[+] ${red}Error: ${white}$file not found.${nocolor}" >&2
        return 1
    fi

    if ! grep -qE "$marker" "$file"; then
        echo -e "\n${white}[+] ${blue}$name: not present - nothing to remove.${nocolor}"
        return 0
    fi

    # Read the whole file; the trailing "x" keeps trailing newlines intact
    content=$(cat -- "$file"; printf x)
    content=${content%x}

    # Try to remove the block together with the blank line added on insert
    for variant in $'\n'"$block"$'\n' "$block"$'\n' "$block"; do
        if [[ "$content" == *"$variant"* ]]; then
            backup="${file}.bak.$(date +%Y%m%d-%H%M%S)"
            cp -- "$file" "$backup" || return 1
            content=${content/"$variant"/}
            printf '%s' "$content" > "$file"
            echo -e "\n${white}[+] ${blue}$name: block removed.${nocolor}"
            echo -e "${white}[+] ${blue}Backup: $backup${nocolor}"
            return 0
        fi
    done

    echo -e "\n${white}[+] ${red}$name: ${white}entries found, but they differ from the inserted block - please remove them manually.${nocolor}" >&2
    return 2
}

# ---------------------------------------------------------------------------
# Main function: add or remove the Switch 2 setup for ES-DE
# Optional argument: install | remove (otherwise a small menu is shown)
# ---------------------------------------------------------------------------
opt_add-switch2-to-es-de(){
    clear
    draw_logo
    local DIR="${HOME}/ES-DE/custom_systems"
    local RULES_FILE="${DIR}/es_find_rules.xml"
    local SYSTEMS_FILE="${DIR}/es_systems.xml"
    local action="$1" choice

    # ---- Blocks (must stay byte-identical for "remove" to find them) --------
    local RULES_BLOCK
    RULES_BLOCK=$(cat <<'EOF'
    <!-- Eperimental Switch 2 Emulators -->
    <emulator name="EGLANTINE">
        <rule type="systempath">
            <entry>eglantine</entry>
        </rule>
        <rule type="staticpath">
            <entry>~/Applications/eglantine*.appimage</entry>
        </rule>
    </emulator>
    <emulator name="LICHII">
        <rule type="systempath">
            <entry>lichii</entry>
        </rule>
        <rule type="staticpath">
            <entry>~/Applications/lichii*.appimage</entry>
        </rule>
    </emulator>
EOF
)

    local SYSTEMS_BLOCK
    SYSTEMS_BLOCK=$(cat <<'EOF'
  <!-- Experimental Switch 2 Emulators -->
  <system>
	<name>switch2</name>
	<fullname>Nintendo Switch 2</fullname>
	<path>%ROMPATH%/switch2</path>
	<extension>.nup</extension>
	<command label="Eglantine (Standalone)">%INJECT%=%BASENAME%.esprefix %EMULATOR_EGLANTINE% -f -g %ROM%</command>
	<command label="Lichii (Standalone)">%INJECT%=%BASENAME%.esprefix %EMULATOR_LICHII% -f -g %ROM%</command>
	<platform>switch2</platform>
	<theme>switch2</theme>
  </system>
EOF
)

    # ---- Choose action -------------------------------------------------------
    if [[ -z "$action" ]]; then
        echo -e "\n${white}[1] ${blue}Add Switch 2 systems/emulators to ES-DE${nocolor}"
        echo -e "${white}[2] ${blue}Remove them again${nocolor}"
        echo -e "${white}[0] ${blue}Back${nocolor}\n"
        read -r -p "Choice: " choice
        case "$choice" in
            1) action=install ;;
            2) action=remove ;;
            *) return 0 ;;
        esac
    fi

    case "$action" in
        install)
            _es_block_insert "$RULES_FILE"   "ruleList"   'emulator name="(EGLANTINE|LICHII)"' "$RULES_BLOCK"
            _es_block_insert "$SYSTEMS_FILE" "systemList" '<name>switch2</name>'               "$SYSTEMS_BLOCK"
            ;;
        remove)
            _es_block_remove "$RULES_FILE"   'emulator name="(EGLANTINE|LICHII)"' "$RULES_BLOCK"
            _es_block_remove "$SYSTEMS_FILE" '<name>switch2</name>'               "$SYSTEMS_BLOCK"
            ;;
        *)
            echo -e "\n${white}[+] ${red}Unknown action: ${white}$action${nocolor}" >&2
            ;;
    esac

    echo
    read -n 1 -s -r -p "Press any key to resume ..."
}
