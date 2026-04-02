#!/bin/bash

# Connect, disconnect, or reconnect the ZTE MF283V WAN connection.
# Usage: connect.sh connect|disconnect|reconnect|status

ACTION="${1:-status}"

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

set_cmd() {
    curl -s --connect-timeout 5 --max-time 10 -b "stok=$STOK" \
        "http://$ZTE_IP/goform/goform_set_cmd_process" \
        -H "Content-Type: application/x-www-form-urlencoded; charset=UTF-8" \
        -H "Referer: http://$ZTE_IP/index.html" \
        -H "X-Requested-With: XMLHttpRequest" \
        -d "isTest=false&goformId=$1" 2>/dev/null
}

get_cmd() {
    curl -s --connect-timeout 3 --max-time 5 -b "stok=$STOK" \
        "http://$ZTE_IP/goform/goform_get_cmd_process?isTest=false&cmd=$1&multi_data=1" \
        -H "Referer: http://$ZTE_IP/index.html" \
        -H "X-Requested-With: XMLHttpRequest" 2>/dev/null
}

extract() {
    sed -n 's/.*"'"$1"'":"\([^"]*\)".*/\1/p'
}

case "$ACTION" in
    connect)
        printf "Connecting... "
        resp=$(set_cmd "CONNECT_NETWORK")
        if echo "$resp" | grep -q '"result":"success"'; then
            echo "ok"
        else
            echo "failed"
            echo "  Response: $resp"
            exit 1
        fi
        ;;
    disconnect)
        printf "Disconnecting... "
        resp=$(set_cmd "DISCONNECT_NETWORK")
        if echo "$resp" | grep -q '"result":"success"'; then
            echo "ok"
        else
            echo "failed"
            echo "  Response: $resp"
            exit 1
        fi
        ;;
    reconnect)
        delay="${ZTE_RECONNECT_DELAY:-3}"
        printf "Disconnecting... "
        resp=$(set_cmd "DISCONNECT_NETWORK")
        if echo "$resp" | grep -q '"result":"success"'; then
            echo "ok"
        else
            echo "failed"
            echo "  Response: $resp"
            exit 1
        fi
        printf "Waiting %ss...\n" "$delay"
        sleep "$delay"
        printf "Connecting... "
        resp=$(set_cmd "CONNECT_NETWORK")
        if echo "$resp" | grep -q '"result":"success"'; then
            echo "ok"
        else
            echo "failed"
            echo "  Response: $resp"
            exit 1
        fi
        ;;
    status)
        resp=$(get_cmd "ppp_status")
        ppp=$(echo "$resp" | extract ppp_status)
        case "$ppp" in
            ppp_connected) echo "Connected" ;;
            ppp_disconnected) echo "Disconnected" ;;
            ppp_connecting) echo "Connecting..." ;;
            ppp_disconnecting) echo "Disconnecting..." ;;
            *) echo "$ppp" ;;
        esac
        ;;
    *)
        echo "Usage: zte connect|disconnect|reconnect|status" >&2
        exit 1
        ;;
esac
