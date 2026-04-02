#!/bin/bash

# Show ZTE MF283V connection status.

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
    "http://$ZTE_IP/goform/goform_get_cmd_process?isTest=false&cmd=signalbar,network_type,network_provider,ppp_status,simcard_roam,RadioOff,realtime_tx_thrpt,realtime_rx_thrpt,realtime_tx_bytes,realtime_rx_bytes,monthly_tx_bytes,monthly_rx_bytes,data_volume_limit_switch,data_volume_limit_unit,data_volume_limit_size,data_volume_alert_percent&multi_data=1" \
    -H "Referer: http://$ZTE_IP/index.html" \
    -H "X-Requested-With: XMLHttpRequest" 2>/dev/null)

signal=$(echo "$resp" | jq -r '.signalbar // "0"')
net_type=$(echo "$resp" | jq -r '.network_type // ""')
carrier=$(echo "$resp" | jq -r '.network_provider // ""')
ppp=$(echo "$resp" | jq -r '.ppp_status // ""')
roam=$(echo "$resp" | jq -r '.simcard_roam // ""')
wifi=$(echo "$resp" | jq -r '.RadioOff // ""')
tx_thrpt=$(echo "$resp" | jq -r '.realtime_tx_thrpt // "0"')
rx_thrpt=$(echo "$resp" | jq -r '.realtime_rx_thrpt // "0"')
tx_bytes=$(echo "$resp" | jq -r '.realtime_tx_bytes // "0"')
rx_bytes=$(echo "$resp" | jq -r '.realtime_rx_bytes // "0"')
month_tx=$(echo "$resp" | jq -r '.monthly_tx_bytes // "0"')
month_rx=$(echo "$resp" | jq -r '.monthly_rx_bytes // "0"')
limit_sw=$(echo "$resp" | jq -r '.data_volume_limit_switch // "0"')
limit_unit=$(echo "$resp" | jq -r '.data_volume_limit_unit // ""')
limit_size=$(echo "$resp" | jq -r '.data_volume_limit_size // ""')
limit_alert=$(echo "$resp" | jq -r '.data_volume_alert_percent // "100"')

fmt_bytes() {
    local bytes=$1
    if [ -z "$bytes" ] || [ "$bytes" = "0" ]; then echo "0 B"
    elif [ "$bytes" -ge 1073741824 ]; then printf "%.2f GB" "$(echo "$bytes / 1073741824" | bc -l)"
    elif [ "$bytes" -ge 1048576 ]; then printf "%.1f MB" "$(echo "$bytes / 1048576" | bc -l)"
    elif [ "$bytes" -ge 1024 ]; then printf "%.0f KB" "$(echo "$bytes / 1024" | bc -l)"
    else echo "$bytes B"; fi
}

fmt_kbps() {
    local kbps=$1
    if [ -z "$kbps" ] || [ "$kbps" = "0" ]; then echo "0"
    elif [ "$kbps" -ge 1024 ]; then printf "%.1f Mbps" "$(echo "$kbps / 1024" | bc -l)"
    else echo "${kbps} Kbps"; fi
}

# Signal bars
sig_bar=""
for i in $(seq 1 5); do
    if [ "$i" -le "${signal:-0}" ]; then sig_bar="${sig_bar}█"
    else sig_bar="${sig_bar}░"; fi
done

case "$ppp" in
    ppp_connected) conn="Connected" ;;
    ppp_disconnected) conn="Disconnected" ;;
    ppp_connecting) conn="Connecting..." ;;
    ppp_disconnecting) conn="Disconnecting..." ;;
    *) conn="$ppp" ;;
esac

case "$wifi" in
    1) wifi_status="On" ;;
    0) wifi_status="Off" ;;
    *) wifi_status="$wifi" ;;
esac

limit_info=""
if [ "$limit_sw" = "1" ]; then
    if [ "$limit_unit" = "data" ]; then
        total=$(echo "$limit_size" | sed 's/_/*/1' | bc)
        limit_info="Data limit: ${total} MB (${limit_alert}% alert)"
    else
        limit_info="Time limit: ${limit_size} min"
    fi
fi

printf "%-16s %s %s/5\n" "Signal:" "$sig_bar" "$signal"
printf "%-16s %s\n" "Network:" "$net_type"
printf "%-16s %s\n" "Carrier:" "$carrier"
printf "%-16s %s\n" "Connection:" "$conn"
printf "%-16s %s\n" "Roaming:" "$roam"
printf "%-16s %s\n" "WiFi:" "$wifi_status"
echo ""
printf "%-16s ↓ %s  ↑ %s\n" "Throughput:" "$(fmt_kbps "$rx_thrpt")" "$(fmt_kbps "$tx_thrpt")"
printf "%-16s ↓ %s  ↑ %s\n" "Session:" "$(fmt_bytes "$rx_bytes")" "$(fmt_bytes "$tx_bytes")"
printf "%-16s ↓ %s  ↑ %s\n" "Monthly:" "$(fmt_bytes "$month_rx")" "$(fmt_bytes "$month_tx")"
[ -n "$limit_info" ] && echo "" && printf "%-16s %s\n" "Data limit:" "$limit_info"
