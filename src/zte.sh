#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"

help() {
    echo "Usage: zte <command>"
    echo ""
    echo "Commands:"
    echo "  reboot   Reboot the router"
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
    *)
        help
        ;;
esac
