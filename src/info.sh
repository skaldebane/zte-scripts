#!/bin/bash

# Show ZTE MF283V device info.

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

resp=$(curl -s --connect-timeout 3 --max-time 5 -b "stok=$STOK" \
    "http://$ZTE_IP/goform/goform_get_cmd_process?isTest=false&cmd=wa_inner_version,hardware_version,imei,wan_ipaddr,cr_version,web_version&multi_data=1" \
    -H "Referer: http://$ZTE_IP/index.html" \
    -H "X-Requested-With: XMLHttpRequest" 2>/dev/null)

printf "%-16s %s\n" "Hardware:" "$(echo "$resp" | jq -r '.hardware_version')"
printf "%-16s %s\n" "Firmware:" "$(echo "$resp" | jq -r '.wa_inner_version')"
printf "%-16s %s\n" "Web UI:" "$(echo "$resp" | jq -r '.web_version')"
printf "%-16s %s\n" "IMEI:" "$(echo "$resp" | jq -r '.imei')"
printf "%-16s %s\n" "WAN IP:" "$(echo "$resp" | jq -r '.wan_ipaddr')"
cr=$(echo "$resp" | jq -r '.cr_version // empty')
[ -n "$cr" ] && printf "%-16s %s\n" "CR Version:" "$cr"
