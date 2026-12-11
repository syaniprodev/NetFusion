# $1 = activity (game|...), $2 = fq_codel limit, $3 = fq_codel flows
# Shapes the interface carrying the default route. Field 5 of "ip route get"
# is NOT the interface (it is the gateway/table/src), so parse the token
# after "dev" instead. A live SoftAP is never shaped: DHCP and association
# traffic of tethered clients must not pass through a shaper.
#
# txqueuelen is deliberately NOT written here anymore: adapt() owns it. The
# old 500/1000 here fought the 2000/3000 there and re-inflated the queue on
# every tick - bufferbloat by tug of war.
IFACE=$(ip route get 1.1.1.1 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit }}')
ap_iface() {
    T=$(iw dev "$1" info 2>/dev/null | awk '$1 == "type" { print $2; exit }')
    case "$T" in AP|AP_VLAN|P2P-GO) return 0 ;; *) return 1 ;; esac
}
if [ -z "$IFACE" ] || ap_iface "$IFACE"; then
    echo "NOIFACE"
else
    ACT="$1"
    if [ "$ACT" = "game" ]; then
        # Stay near stock fq_codel: the old target 1ms interval 10ms limit 64
        # dropped perfectly good packets on Wi-Fi/cellular and read as lag
        # spikes on every burst.
        LIMIT=256; FLOWS=512; INTERVAL=50ms; TARGET=5ms
    else
        LIMIT="$2"; FLOWS="$3"; INTERVAL=100ms; TARGET=5ms
    fi
    filters() {
        for P in ip ipv6; do tc filter add dev $IFACE parent 1: protocol $P prio 1 handle 0x40000000/0x40000000 fw flowid 1:1 2>/dev/null; done
        tc filter add dev $IFACE parent 1: protocol ip prio 2 u32 match ip tos 0xb8 0xfc flowid 1:1 2>/dev/null
    }
    root() { tc qdisc replace dev $IFACE root handle 1: "$@" 2>/dev/null; }
    FQC="fq_codel quantum 1514 flows $FLOWS noecn"
    tc qdisc del dev $IFACE root 2>/dev/null
    # chain: cake -> fq_codel -> fq -> prio+fq_codel
    if root cake diffserv4 nat || root cake nat || root cake; then
        filters; echo "CAKE $IFACE"
    elif root $FQC limit $LIMIT interval $INTERVAL target $TARGET; then
        filters; echo "FQCODEL $IFACE"
    elif root fq limit $LIMIT; then
        echo "FQ $IFACE"
    elif root prio bands 3 priomap 1 2 2 2 1 2 0 0 1 1 1 1 1 1 1 1; then
        if tc qdisc add dev $IFACE parent 1:1 handle 10: $FQC limit $LIMIT interval $INTERVAL target $TARGET 2>/dev/null; then
            tc qdisc add dev $IFACE parent 1:2 handle 20: $FQC limit $LIMIT interval 100ms target 5ms 2>/dev/null
            tc qdisc add dev $IFACE parent 1:3 handle 30: $FQC limit $((LIMIT * 4)) interval 100ms target 10ms 2>/dev/null
            filters
            tc filter add dev $IFACE parent 1: protocol ip prio 3 u32 match ip protocol 6 0xff match u8 0x10 0xff at 33 flowid 1:1 2>/dev/null
            echo "FQCODEL $IFACE"
        else
            tc qdisc del dev $IFACE root 2>/dev/null
            echo "QDISCFAIL $IFACE"
        fi
    else
        echo "QDISCFAIL $IFACE"
    fi
fi
