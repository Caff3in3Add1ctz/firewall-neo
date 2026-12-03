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

valid_ip() {
    local addr="${1%/*}" mask=""
    [[ "$1" == */* ]] && mask="${1#*/}"
    [[ "$addr" =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]] || return 1
    for octet in "${BASH_REMATCH[@]:1}"; do
        [ "$octet" -le 255 ] || return 1
    done
    if [ -n "$mask" ]; then
        [[ "$mask" =~ ^[0-9]+$ ]] && [ "$mask" -le 32 ] || return 1
    fi
    return 0
}

echo "${CYAN}${BOLD}Presets:${RESET}"
echo "${CYAN}1) ssh    (tcp 22)"
echo "2) http   (tcp 80)"
echo "3) https  (tcp 443)"
echo "4) dns    (udp 53)"
echo "5) ntp    (udp 123)"
echo "6) smtp   (tcp 25)"
echo "7) rdp    (tcp 3389)"
echo "8) ping   (icmp echo-request)${RESET}"
ask "Pick a preset: " pick

port=""; icmptype=""
case "$pick" in
    1) proto="tcp"; port=22 ;;
    2) proto="tcp"; port=80 ;;
    3) proto="tcp"; port=443 ;;
    4) proto="udp"; port=53 ;;
    5) proto="udp"; port=123 ;;
    6) proto="tcp"; port=25 ;;
    7) proto="tcp"; port=3389 ;;
    8) proto="icmp"; icmptype="echo-request" ;;
    *) echo "${RED}${BOLD}Invalid preset.${RESET}"; exit 1 ;;
esac

ask "Mode (add/delete): " mode
ask "Action (allow/block): " action
ask "Direction (in/out): " dir
ask "Source or destination IP (blank for any): " ip

case "$mode" in
    add|delete) ;;
    *) echo "${RED}${BOLD}Invalid mode.${RESET}"; exit 1 ;;
esac

case "$action" in
    allow) target="ACCEPT"; rich="accept" ;;
    block) target="DROP";   rich="drop" ;;
    *) echo "${RED}${BOLD}Invalid action.${RESET}"; exit 1 ;;
esac

if [ -n "$ip" ] && ! valid_ip "$ip"; then
    echo "${RED}${BOLD}Invalid IP Address.${RESET}"
    exit 1
fi

if [ "$mode" = "add" ]; then
    rich_flag="--add-rich-rule"; direct_flag="--add-rule"
else
    rich_flag="--remove-rich-rule"; direct_flag="--remove-rule"
fi

case "$dir" in
    in)
        if [ "$proto" = "icmp" ]; then
            match="icmp-type name=\"$icmptype\""
        else
            match="port port=\"$port\" protocol=\"$proto\""
        fi
        rule="rule family=\"ipv4\""
        [ -n "$ip" ] && rule="$rule source address=\"$ip\""
        rule="$rule $match $rich"
        echo "${RED}${BOLD}Rich rule ($mode): $rule${RESET}"
        ask "Apply this rule? (y/n): " confirm
        if [ "$confirm" = "y" ]; then
            firewall-cmd --permanent $rich_flag="$rule" && firewall-cmd --reload && echo "${GREEN}${BOLD}Done.${RESET}"
        else
            echo "${RED}${BOLD}Cancelled.${RESET}"
        fi
        ;;
    out)
        if [ "$proto" = "icmp" ]; then
            args="ipv4 filter OUTPUT 0 -p icmp --icmp-type $icmptype"
        else
            args="ipv4 filter OUTPUT 0 -p $proto --dport $port"
        fi
        [ -n "$ip" ] && args="$args -d $ip"
        args="$args -j $target"
        echo "${RED}${BOLD}Direct rule ($mode): $args${RESET}"
        ask "Apply this rule? (y/n): " confirm
        if [ "$confirm" = "y" ]; then
            firewall-cmd --permanent --direct $direct_flag $args && firewall-cmd --reload && echo "${GREEN}${BOLD}Done.${RESET}"
        else
            echo "${RED}${BOLD}Cancelled.${RESET}"
        fi
        ;;
    *) echo "${RED}${BOLD}Invalid direction.${RESET}"; exit 1 ;;
esac
