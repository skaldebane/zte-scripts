#!/bin/bash

# Reboot the ZTE MF283V via HTTP API.

ZTE_IP="${ZTE_IP:-192.168.0.1}"
ZTE_PASS="${ZTE_PASS:-admin}"
COOKIE_JAR=$(mktemp /tmp/zte_cookie.XXXXXX)
trap 'rm -f "$COOKIE_JAR"' EXIT

printf "Logging in to %s... " "$ZTE_IP"

pass_b64=$(printf '%s' "$ZTE_PASS" | base64)
login_resp=$(curl -s --connect-timeout 5 --max-time 10 \
    -c "$COOKIE_JAR" \
    "http://$ZTE_IP/goform/goform_set_cmd_process" \
    -H "Content-Type: application/x-www-form-urlencoded; charset=UTF-8" \
    -H "Referer: http://$ZTE_IP/index.html" \
    -H "X-Requested-With: XMLHttpRequest" \
    -d "isTest=false&goformId=LOGIN&password=$pass_b64" 2>/dev/null)

if ! echo "$login_resp" | grep -q '"result":"[04]"'; then
    echo "failed (wrong password or unreachable)"
    exit 1
fi
echo "ok"

STOK=$(grep stok "$COOKIE_JAR" | awk '{print $NF}')
if [ -z "$STOK" ]; then
    echo "Failed to get session token"
    exit 1
fi

printf "Rebooting... "
reboot_resp=$(curl -s --connect-timeout 5 --max-time 10 \
    -b "stok=$STOK" \
    "http://$ZTE_IP/goform/goform_set_cmd_process" \
    -H "Content-Type: application/x-www-form-urlencoded; charset=UTF-8" \
    -H "Referer: http://$ZTE_IP/index.html" \
    -H "X-Requested-With: XMLHttpRequest" \
    -d "isTest=false&goformId=REBOOT_DEVICE" 2>/dev/null)

if echo "$reboot_resp" | grep -q '"result":"success"'; then
    echo "done"
else
    echo "failed"
    echo "  Response: $reboot_resp"
    exit 1
fi
