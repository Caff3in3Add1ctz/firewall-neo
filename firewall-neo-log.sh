#!/bin/bash

if [ "$EUID" -ne 0 ]; then
    echo "Run as root, use sudo"
    exit 1
fi

RED=$'\e[31m'
GREEN=$'\e[32m'
CYAN=$'\e[36m'
BOLD=$'\e[1m'
RESET=$'\e[0m'

ask() {
    read -rp "${BOLD}$1${RESET} " "$2"
}

echo "${CYAN}${BOLD}Current log-denied setting: $(firewall-cmd --get-log-denied)${RESET}"
echo "${CYAN}1) Set log-denied (all, unicast, broadcast, multicast, off)"
echo "2) Show recent logged packets${RESET}"
ask "Pick an option: " choice

case "$choice" in
    1)
        ask "Value (all/unicast/broadcast/multicast/off): " value
        case "$value" in
            all|unicast|broadcast|multicast|off)
                firewall-cmd --set-log-denied="$value" && firewall-cmd --reload && echo "${GREEN}${BOLD}Log setting changed.${RESET}"
                ;;
            *) echo "${RED}${BOLD}Invalid value.${RESET}"; exit 1 ;;
        esac
        ;;
    2)
        if command -v journalctl >/dev/null 2>&1; then
            journalctl -k --no-pager -n 1000 | grep -E "FINAL_REJECT|_DROP|_REJECT|fw-neo" | tail -20
        else
            dmesg | grep -E "FINAL_REJECT|_DROP|_REJECT|fw-neo" | tail -20
        fi
        ;;
    *) echo "${RED}${BOLD}Invalid choice.${RESET}"; exit 1 ;;
esac
