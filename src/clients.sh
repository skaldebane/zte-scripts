#!/bin/bash

# List devices connected to the ZTE MF283V.

ZTE_IP="${ZTE_IP:-192.168.0.1}"
ZTE_PASS="${ZTE_PASS:-admin}"
COOKIE_JAR=$(mktemp /tmp/zte_cookie.XXXXXX)
trap 'rm -f "$COOKIE_JAR"' EXIT

pass_b64=$(printf '%s' "$ZTE_PASS" | base64)
curl -s --connect-timeout 5 --max-time 10 \
    -c "$COOKIE_JAR" \
    "http://$ZTE_IP/goform/goform_set_cmd_process" \
    -H "Content-Type: application/x-www-form-urlencoded; charset=UTF-8" \
    -H "Referer: http://$ZTE_IP/index.html" \
    -H "X-Requested-With: XMLHttpRequest" \
    -d "isTest=false&goformId=LOGIN&password=$pass_b64" > /dev/null 2>&1

STOK=$(grep stok "$COOKIE_JAR" | awk '{print $NF}')
if [ -z "$STOK" ]; then
    echo "Failed to connect to $ZTE_IP" >&2
    exit 1
fi

wifi_resp=$(curl -s --connect-timeout 3 --max-time 5 -b "stok=$STOK" \
    "http://$ZTE_IP/goform/goform_get_cmd_process?isTest=false&cmd=station_list" \
    -H "Referer: http://$ZTE_IP/index.html" \
    -H "X-Requested-With: XMLHttpRequest" 2>/dev/null)

lan_resp=$(curl -s --connect-timeout 3 --max-time 5 -b "stok=$STOK" \
    "http://$ZTE_IP/goform/goform_get_cmd_process?isTest=false&cmd=lan_station_list" \
    -H "Referer: http://$ZTE_IP/index.html" \
    -H "X-Requested-With: XMLHttpRequest" 2>/dev/null)

wifi_count=$(echo "$wifi_resp" | jq -r '.station_list | if type == "array" then length else 0 end')
lan_count=$(echo "$lan_resp" | jq -r '.lan_station_list | if type == "array" then length else 0 end')

if [ "$wifi_count" -gt 0 ]; then
    echo "WiFi:"
    printf "  %-15s  %-17s  %s\n" "IP Address" "MAC Address" "Hostname"
    echo "$wifi_resp" | jq -r '.station_list[] | "  \(.ip_addr)  \(.mac_addr)  \(if .hostname == "*" then "(unknown)" else .hostname end)"'
    echo ""
fi

if [ "$lan_count" -gt 0 ]; then
    echo "LAN:"
    printf "  %-15s  %-17s  %s\n" "IP Address" "MAC Address" "Hostname"
    echo "$lan_resp" | jq -r '.lan_station_list[] | "  \(.ip_addr)  \(.mac_addr)  \(if .hostname == "*" then "(unknown)" else .hostname end)"'
    echo ""
fi

total=$((wifi_count + lan_count))
if [ "$total" -eq 0 ]; then
    echo "No clients connected"
else
    echo "Total: $total device(s)"
fi
