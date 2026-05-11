#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"

help() {
    echo "Usage: zte <command>"
    echo ""
    echo "Commands:"
    echo "  reboot                  Reboot the router"
    echo "  status                  Show connection status"
    echo "  clients                 List connected devices"
    echo "  connect [status]        Connect WAN (or show status)"
    echo "  disconnect              Disconnect WAN"
    echo "  reconnect               Disconnect then reconnect WAN"
    echo "  info                    Show device info"
    echo "  sms                     SMS management"
    echo ""
    echo "Environment:"
    echo "  ZTE_IP     Router IP (default: 192.168.0.1)"
    echo "  ZTE_PASS   Admin password (default: admin)"
}

case "$1" in
    reboot)
        shift
        "$SCRIPT_DIR/reboot.sh" "$@"
        ;;
    status)
        shift
        "$SCRIPT_DIR/status.sh" "$@"
        ;;
    clients)
        shift
        "$SCRIPT_DIR/clients.sh" "$@"
        ;;
    connect)
        shift
        "$SCRIPT_DIR/connect.sh" ${1:-connect}
        ;;
    disconnect|reconnect)
        "$SCRIPT_DIR/connect.sh" "$1"
        ;;
    info)
        shift
        "$SCRIPT_DIR/info.sh" "$@"
        ;;
    sms)
        shift
        "$SCRIPT_DIR/sms.sh" "$@"
        ;;
    *)
        help
        ;;
esac
