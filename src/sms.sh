#!/bin/bash

# SMS management for ZTE MF283V.
# Usage: sms.sh count|list [unread|all|sent|draft] [count]|read <id>|delete <id>

ACTION="${1:-help}"
shift 2>/dev/null || true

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

get_sms_page() {
    curl -s --connect-timeout 5 --max-time 10 -b "stok=$STOK" \
        "http://$ZTE_IP/goform/goform_get_cmd_process?isTest=false&cmd=sms_data_total&page=1&data_per_page=${2}&mem_store=1&tags=${1}&order_by=order+by+id+desc" \
        -H "Referer: http://$ZTE_IP/index.html" \
        -H "X-Requested-With: XMLHttpRequest" 2>/dev/null
}

decode_hex() {
    xxd -r -p | iconv -f UTF-16BE -t UTF-8 2>/dev/null
}

format_date() {
    sed -E 's/^([0-9]+),([0-9]+),([0-9]+),([0-9]+),([0-9]+),([0-9]+).*/20\1-\2-\3 \4:\5:\6/'
}

tag_label() {
    case "$1" in
        1) echo "unread" ;;
        2) echo "sent" ;;
        4) echo "draft" ;;
        *) echo "read" ;;
    esac
}

print_messages() {
    jq -r '.messages // [] | sort_by(.id | tonumber) | reverse | .[] | [.id, .tag, .date, .number, .content] | @tsv' | \
    while IFS=$'\t' read -r id tag date number content; do
        decoded=$(echo "$content" | decode_hex)
        fmt_date=$(echo "$date" | format_date)
        label=$(tag_label "$tag")
        printf "%-4s  %-6s  %-19s  %-15s  %s\n" "$id" "$label" "$fmt_date" "$number" "${decoded:0:80}"
    done
}

case "$ACTION" in
    count)
        unread=$(curl -s --connect-timeout 3 --max-time 5 -b "stok=$STOK" \
            "http://$ZTE_IP/goform/goform_get_cmd_process?isTest=false&cmd=sms_dev_unread_num,sms_sim_unread_num,sms_unread_num&multi_data=1" \
            -H "Referer: http://$ZTE_IP/index.html" \
            -H "X-Requested-With: XMLHttpRequest" 2>/dev/null)
        capacity=$(curl -s --connect-timeout 3 --max-time 5 -b "stok=$STOK" \
            "http://$ZTE_IP/goform/goform_get_cmd_process?isTest=false&cmd=sms_capacity_info" \
            -H "Referer: http://$ZTE_IP/index.html" \
            -H "X-Requested-With: XMLHttpRequest" 2>/dev/null)
        nv_rev=$(echo "$capacity" | jq -r '.sms_nv_rev_total // "0"')
        nv_send=$(echo "$capacity" | jq -r '.sms_nv_send_total // "0"')
        nv_draft=$(echo "$capacity" | jq -r '.sms_nv_draftbox_total // "0"')
        nv_total=$((nv_rev + nv_send + nv_draft))
        printf "%-10s %s / %s\n" "Device:" "$(echo "$unread" | jq -r '.sms_dev_unread_num // "0"')" "$nv_total"
        printf "%-10s %s\n" "SIM:" "$(echo "$unread" | jq -r '.sms_sim_unread_num // "0"')"
        printf "%-10s %s\n" "Unread:" "$(echo "$unread" | jq -r '.sms_unread_num // "0"')"
        ;;
    list)
        mode="${1:-unread}"
        count="${2:-20}"
        case "$mode" in
            unread)
                resp=$(get_sms_page 1 "$count")
                if [ "$(echo "$resp" | jq -r '.messages | length')" = "0" ]; then
                    echo "No unread messages"
                    exit 0
                fi
                printf "%-4s  %-6s  %-19s  %-15s  %s\n" "ID" "Status" "Date" "Number" "Content"
                echo "$resp" | print_messages
                ;;
            sent)
                resp=$(get_sms_page 2 "$count")
                if [ "$(echo "$resp" | jq -r '.messages | length')" = "0" ]; then
                    echo "No sent messages"
                    exit 0
                fi
                printf "%-4s  %-6s  %-19s  %-15s  %s\n" "ID" "Status" "Date" "Number" "Content"
                echo "$resp" | print_messages
                ;;
            draft)
                resp=$(get_sms_page 4 "$count")
                if [ "$(echo "$resp" | jq -r '.messages | length')" = "0" ]; then
                    echo "No drafts"
                    exit 0
                fi
                printf "%-4s  %-6s  %-19s  %-15s  %s\n" "ID" "Status" "Date" "Number" "Content"
                echo "$resp" | print_messages
                ;;
            all)
                # Merge read (0), unread (1), sent (2), draft (3)
                r0=$(get_sms_page 0 "$count")
                r1=$(get_sms_page 1 "$count")
                r2=$(get_sms_page 2 "$count")
                r4=$(get_sms_page 4 "$count")
                merged=$(echo "$r0" "$r1" "$r2" "$r4" | jq -s '.[0].messages + .[1].messages + .[2].messages + .[3].messages | {messages: unique_by(.id)}')
                if [ "$(echo "$merged" | jq -r '.messages | length')" = "0" ]; then
                    echo "No messages"
                    exit 0
                fi
                printf "%-4s  %-6s  %-19s  %-15s  %s\n" "ID" "Status" "Date" "Number" "Content"
                echo "$merged" | print_messages
                ;;
            *)
                echo "Usage: zte sms list [unread|all|sent|draft] [count]" >&2
                exit 1
                ;;
        esac
        ;;
    read)
        id="$1"
        if [ -z "$id" ]; then
            echo "Usage: zte sms read <id>" >&2
            exit 1
        fi
        # Search all message types
        for tags in 0 1 2 4; do
            msg=$(get_sms_page "$tags" 500 | jq -r ".messages[] | select(.id == \"$id\") | [.number, .date, .tag, .content] | @tsv")
            [ -n "$msg" ] && break
        done
        if [ -z "$msg" ]; then
            echo "Message $id not found" >&2
            exit 1
        fi
        IFS=$'\t' read -r number date tag content <<< "$msg"
        decoded=$(echo "$content" | decode_hex)
        fmt_date=$(echo "$date" | format_date)
        label=$(tag_label "$tag")
        echo "From: $number"
        echo "Date: $fmt_date"
        echo "Status: $label"
        echo ""
        echo "$decoded"
        if [ "$tag" = "1" ]; then
            curl -s --connect-timeout 3 --max-time 5 -b "stok=$STOK" \
                "http://$ZTE_IP/goform/goform_set_cmd_process" \
                -H "Content-Type: application/x-www-form-urlencoded; charset=UTF-8" \
                -H "Referer: http://$ZTE_IP/index.html" \
                -H "X-Requested-With: XMLHttpRequest" \
                -d "isTest=false&goformId=SET_MSG_READ&msg_id=${id};&tag=0" > /dev/null 2>&1
        fi
        ;;
    delete)
        id="$1"
        if [ -z "$id" ]; then
            echo "Usage: zte sms delete <id>" >&2
            exit 1
        fi
        printf "Deleting message %s... " "$id"
        resp=$(curl -s --connect-timeout 5 --max-time 10 -b "stok=$STOK" \
            "http://$ZTE_IP/goform/goform_set_cmd_process" \
            -H "Content-Type: application/x-www-form-urlencoded; charset=UTF-8" \
            -H "Referer: http://$ZTE_IP/index.html" \
            -H "X-Requested-With: XMLHttpRequest" \
            -d "isTest=false&goformId=DELETE_SMS&msg_id=${id};" 2>/dev/null)
        if echo "$resp" | grep -q '"result":"success"'; then
            echo "ok"
        else
            echo "failed"
            echo "  Response: $resp"
            exit 1
        fi
        ;;
    *)
        echo "Usage: zte sms <command>"
        echo ""
        echo "Commands:"
        echo "  count               Show unread/total message count"
        echo "  list [type] [count] List messages (unread|all|sent|draft)"
        echo "  read <id>           Read a message (marks unread as read)"
        echo "  delete <id>         Delete a message"
        exit 1
        ;;
esac
