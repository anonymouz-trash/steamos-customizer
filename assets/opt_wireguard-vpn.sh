#!/usr/bin/bash

# Specifiy the Wireguard interface (config) name
WG_INTERFACE_NAME=wg0

# First check if the output of 'ip link' contains the Wireguard interface
if [ $(ip l | grep "$WG_INTERFACE_NAME" | wc -l) -eq 0 ]; then
	nmcli connection up "WireGuard VPN"

else
	nmcli connection down "WireGuard VPN"
fi
