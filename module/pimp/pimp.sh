#!/system/bin/sh
# NetFusion - PingPimp backend (ported from PingPimp, MIT, (c) 2026 STAN)
# Usage: sh pimp.sh <command> [args]
#   state | preset <id> | tcp <algo|default> | tcp_list
#   toggle <name> <on|off> | dns <host|default> | dns_auto <on|off>
#   dns_net <wifi|mobile> <host|default> | dns_sync
#   fw_apps | fw <isolate|boost> <pkg> <on|off> | fw_verify
#   restore (boot) | reset (uninstall)
# Every value coming from the WebUI is validated here, never trusted.

case "$0" in */*) PimpDir="${0%/*}" ;; *) PimpDir="." ;; esac
Core="${PIMP_CORE:-/data/adb/NetFusion}"
Store="$Core/Pimp.conf"
Bak="$Core/pimp"
Sh="$PimpDir/sh"
Tbl="$PimpDir/presets"
ProcRoot="${PIMP_PROCROOT:-}"
LogPath="$Core/VinNet.log"
W="-w"
BOOSTMARK="0x40000000/0x40000000"
TOGGLES="ipv6 ipv6opt nic irq ksoft wifips conntrack tc netstate saver rps radio"

mkdir -p "$Core" "$Bak" 2> /dev/null

# ---------------------------------------------------------------- helpers
Fail() { printf '%s\n' "$*" >&2; exit 1; }

CGet() { awk -F= -v k="$1" '$1 == k { sub(/^[^=]*=/, ""); print; exit }' "$Store" 2> /dev/null; }
CSet() {
    { awk -F= -v k="$1" '$1 != k' "$Store" 2> /dev/null; printf '%s=%s\n' "$1" "$2"; } > "$Store.tmp" && mv -f "$Store.tmp" "$Store"
}
CDel() {
    [ -f "$Store" ] || return 0
    awk -F= -v k="$1" '$1 != k' "$Store" > "$Store.tmp" 2> /dev/null && mv -f "$Store.tmp" "$Store"
}
CKeys() { awk -F= -v p="$1" 'index($1, p) == 1 { print substr($1, length(p) + 1) }' "$Store" 2> /dev/null; }

Lg() { # level tag message ; level E|I
    local Lvl
    Lvl=$(awk -F'"' '{ for (i = 2; i <= NF; i += 4) if ($i == "LogLevel") { print $(i + 2); exit } }' "$Core/Tweaks.json" 2> /dev/null)
    case "${Lvl:-Error}:$1" in Off:* | Error:I) return 0 ;; esac
    [ -w "$Core" ] || return 0
    printf '[%s] %s %s: %s\n' "$(date '+%F %T')" "$1" "$2" "$3" >> "$LogPath" 2> /dev/null
}

ValidPkg() { case "$1" in '' | *[!A-Za-z0-9._]*) return 1 ;; esac; [ "${#1}" -le 200 ]; }
ValidHost() {
    case "$1" in '' | *[!A-Za-z0-9.-]* | .* | *. | -* | *..*) return 1 ;; esac
    [ "${#1}" -le 253 ]
}
OnOff() { case "$1" in on | ON) echo on ;; off | OFF) echo off ;; *) return 1 ;; esac; }

# Wi-Fi AP / hotspot interfaces must never be touched
AnyAp() { iw dev 2> /dev/null | awk '$1 == "type" && ($2 == "AP" || $2 == "AP_VLAN" || $2 == "P2P-GO") { f = 1 } END { exit !f }'; }

# Rust engine (PingPimp pingtweak) when it runs here, shell script otherwise
Bin="$PimpDir/../bin/pingtweak"
Eng() { # command script args...
    local C="$1" F="$2"; shift 2
    if [ -x "$Bin" ] && "$Bin" selftest > /dev/null 2>&1; then "$Bin" "$C" "$@"; else sh "$Sh/$F.sh" "$@"; fi
}
DefIface() { ip route get 1.1.1.1 2> /dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit }}'; }

# Wi-Fi Low Jitter: reconnect turns power save back on
PsVerify() {
    local I
    [ "$(CGet t.wifips)" = on ] || return 0
    I=$(DefIface)
    case "$I" in wlan*) ;; *) return 0 ;; esac
    iw dev "$I" get power_save 2> /dev/null | grep -q ': on' && Eng wifips wifips off > /dev/null 2>&1
}

# per-SSID DNS: lines "SSID=hostname" in dns_ssid_map.txt (used while Auto DNS is on)
SsidDns() {
    local S
    S=$(cmd wifi status 2> /dev/null | sed -n 's/.*connected to "\(.*\)".*/\1/p' | head -n 1)
    [ -n "$S" ] || return 0
    S="$S" awk '{ sub(/\r$/, ""); i = match($0, /=[^=]*$/) } i && substr($0, 1, i - 1) == ENVIRON["S"] { print substr($0, i + 1); exit }' "$Core/dns_ssid_map.txt" 2> /dev/null
}

# ---------------------------------------------------------------- preset
# "Optimize NetDev" (VinNet tweak) owns these three keys while it is ON
NetDevOwned() {
    [ "$(awk -F'"' '{ for (i = 2; i <= NF; i += 4) if ($i == "Optimize NetDev") { print $(i + 2); exit } }' "$Core/Tweaks.json" 2> /dev/null)" = ON ]
}
IsNetDevKey() { case "$1" in */netdev_max_backlog | */netdev_budget | */netdev_budget_usecs) return 0 ;; esac; return 1; }

PresetApply() {
    local Id="$1" T Key Val Bad=0 N=0 Tab Held=0 Skip=""
    Tab=$(printf '\t')
    NetDevOwned && Skip=1
    case "$Id" in
        default | game | download | streaming | social | outdoor) T="$Id" ;;
        browsing) T=social ;;
        *) Fail "unknown preset" ;;
    esac
    # one-time snapshot of the vendor values, so Default restores them exactly
    if [ ! -s "$Bak/sysctl.bak" ]; then
        while read -r Key Val; do
            [ -z "$Skip" ] || ! IsNetDevKey "$Key" || continue
            Val=$(cat "$ProcRoot$Key" 2> /dev/null) || continue
            case "$Val" in '' | *[!0-9" "$Tab]*) continue ;; esac
            printf '%s %s\n' "$Key" "$Val"
        done < "$Tbl/default.tbl" > "$Bak/sysctl.bak.tmp"
        [ -s "$Bak/sysctl.bak.tmp" ] && mv -f "$Bak/sysctl.bak.tmp" "$Bak/sysctl.bak" || rm -f "$Bak/sysctl.bak.tmp"
    fi
    if [ "$Id" = default ] && [ ! -s "$Bak/sysctl.bak" ]; then
        CSet preset default
        echo "default (no vendor backup yet, nothing changed)"
        return 0
    fi
    local Src="$Tbl/$T.tbl"
    [ "$Id" = default ] && Src="$Bak/sysctl.bak"
    while read -r Key Val; do
        [ -n "$Key" ] || continue
        if [ -n "$Skip" ] && IsNetDevKey "$Key"; then Held=$((Held + 1)); continue; fi
        N=$((N + 1))
        [ -e "$ProcRoot$Key" ] || { Bad=$((Bad + 1)); continue; }
        printf '%s\n' "$Val" > "$ProcRoot$Key" 2> /dev/null || Bad=$((Bad + 1))
    done < "$Src"
    CSet preset "$Id"
    Lg I Preset "$Id | $((N - Bad))/$N applied${Held:+ | $Held left to Optimize NetDev}"
    echo "$Id | $((N - Bad))/$N values applied$([ "$Held" -gt 0 ] && echo " ($Held left to Optimize NetDev)")"
    [ "$Bad" -lt "$N" ]
}

# ---------------------------------------------------------------- TCP
TcpList() { cat "$ProcRoot/proc/sys/net/ipv4/tcp_available_congestion_control" 2> /dev/null; }
TcpCur() { cat "$ProcRoot/proc/sys/net/ipv4/tcp_congestion_control" 2> /dev/null; }
TcpSet() {
    local A="$1" F="$ProcRoot/proc/sys/net/ipv4/tcp_congestion_control" Cur
    Cur=$(TcpCur)
    if [ "$A" = default ]; then
        [ -s "$Bak/tcp.bak" ] || { CDel tcp; echo "no backup, unchanged"; return 0; }
        A=$(cat "$Bak/tcp.bak")
        printf '%s\n' "$A" > "$F" 2> /dev/null || Fail "cannot restore $A"
        CDel tcp
        Lg I TCP "restored $A"
        echo "$A (restored)"
        return 0
    fi
    case " $(TcpList) " in *" $A "*) ;; *) Fail "$A not offered by this kernel" ;; esac
    [ -s "$Bak/tcp.bak" ] || printf '%s\n' "$Cur" > "$Bak/tcp.bak"
    printf '%s\n' "$A" > "$F" 2> /dev/null || Fail "kernel rejected $A"
    CSet tcp "$A"
    Lg I TCP "$A"
    echo "$A"
}

# ---------------------------------------------------------------- toggles
CtDir="$ProcRoot/proc/sys/net/netfilter"
CtFiles="nf_conntrack_max nf_conntrack_tcp_timeout_established nf_conntrack_tcp_timeout_time_wait nf_conntrack_udp_timeout nf_conntrack_udp_timeout_stream"

T_conntrack() {
    local F V Max
    if [ "$1" = on ]; then
        [ -w "$CtDir/nf_conntrack_max" ] || { echo "conntrack not exposed by this kernel" >&2; return 1; }
        if [ ! -s "$Bak/ct.bak" ]; then
            for F in $CtFiles; do V=$(cat "$CtDir/$F" 2> /dev/null) && printf '%s %s\n' "$F" "$V"; done > "$Bak/ct.bak"
        fi
        Max=$(awk '$1 == "nf_conntrack_max" { print $2 }' "$Bak/ct.bak")
        Max=$(( ${Max:-32768} * 2 ))
        [ "$Max" -lt 65536 ] && Max=65536
        printf '%s\n' "$Max" > "$CtDir/nf_conntrack_max" 2> /dev/null || return 1
        echo "table max $Max"
    else
        [ -s "$Bak/ct.bak" ] || { echo "no backup"; return 0; }
        while read -r F V; do printf '%s\n' "$V" > "$CtDir/$F" 2> /dev/null; done < "$Bak/ct.bak"
        echo "kernel defaults restored"
    fi
}

V6Keys="conf/all/disable_ipv6:0 conf/default/disable_ipv6:0 neigh/default/gc_thresh1:512 neigh/default/gc_thresh2:1024 neigh/default/gc_thresh3:2048 conf/all/router_solicitations:3 conf/default/router_solicitations:3"
T_ipv6opt() {
    local D="$ProcRoot/proc/sys/net/ipv6" P K V Bad=0
    if [ "$1" = on ]; then
        [ -d "$D" ] || { echo "kernel has no IPv6" >&2; return 1; }
        [ "$(CGet t.ipv6)" != on ] || { echo "turn off Disable IPv6 first" >&2; return 1; }
        if [ ! -s "$Bak/v6opt.bak" ]; then
            for P in $V6Keys; do K=${P%:*}; V=$(cat "$D/$K" 2> /dev/null) && printf '%s %s\n' "$K" "$V"; done > "$Bak/v6opt.bak"
        fi
        for P in $V6Keys; do { echo "${P#*:}" > "$D/${P%:*}"; } 2> /dev/null || Bad=$((Bad + 1)); done
        [ "$Bad" -lt 7 ] || { echo "every IPv6 write failed" >&2; return 1; }
        echo "applied, $Bad skipped"
    else
        [ -s "$Bak/v6opt.bak" ] || return 0
        while read -r K V; do { echo "$V" > "$D/$K"; } 2> /dev/null || Bad=1; done < "$Bak/v6opt.bak"
        [ "$Bad" = 1 ] || rm -f "$Bak/v6opt.bak"
        echo restored
    fi
}

# re-shape after a reconnect / network switch
TcVerify() {
    local I
    [ "$(CGet t.tc)" = on ] || return 0
    I=$(ip route get 1.1.1.1 2> /dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit }}')
    [ -n "$I" ] || return 0
    tc qdisc show dev "$I" root 2> /dev/null | grep -qE 'qdisc (cake|prio|fq|fq_codel) 1:' && return 0
    Eng tc tc default 1000 1024 > /dev/null 2>&1
}

T_netstate() {
    local V
    if [ "$1" = on ]; then
        if [ ! -s "$Bak/netstate.bak" ]; then
            {
                V=$(settings get global wifi_scan_always_enabled); [ "$V" = 0 ] || V=1; echo "scan=$V"
                echo "verbose=$(settings get global wifi_verbose_logging_enabled)"
                echo "netstats=$(settings get global netstats_enabled)"
            } > "$Bak/netstate.bak"
        fi
        cmd wifi set-scan-always-available disabled > /dev/null 2>&1
        cmd wifi set-verbose-logging disabled -l 0 > /dev/null 2>&1
        settings put global netstats_enabled 0
    else
        [ -s "$Bak/netstate.bak" ] || { cmd wifi set-scan-always-available enabled > /dev/null 2>&1; return 0; }
        local S Vb Ns
        S=$(sed -n 's/^scan=//p' "$Bak/netstate.bak")
        Vb=$(sed -n 's/^verbose=//p' "$Bak/netstate.bak")
        Ns=$(sed -n 's/^netstats=//p' "$Bak/netstate.bak")
        [ "$S" = 0 ] && cmd wifi set-scan-always-available disabled > /dev/null 2>&1 || cmd wifi set-scan-always-available enabled > /dev/null 2>&1
        case "$Vb" in 1) cmd wifi set-verbose-logging enabled -l 1 > /dev/null 2>&1 ;; 0) cmd wifi set-verbose-logging disabled -l 0 > /dev/null 2>&1 ;; esac
        case "$Ns" in 0 | 1) settings put global netstats_enabled "$Ns" ;; esac
    fi
}

T_saver() {
    local P Ing SDK
    SDK=$(getprop ro.build.version.sdk)
    if [ "$1" = on ]; then
        if [ ! -s "$Bak/saver.bak" ]; then
            P=$(cmd netpolicy get restrict-background 2> /dev/null | tr 'A-Z' 'a-z')
            case "$P" in *enabled*) P=1 ;; *disabled*) P=0 ;; *) P="" ;; esac
            [ -n "$P" ] || { echo "netpolicy unavailable" >&2; return 1; }
            printf 'policy=%s\ningress=%s\n' "$P" "$(settings get global ingress_rate_limit_bytes_per_second)" > "$Bak/saver.bak"
        fi
        cmd netpolicy set restrict-background true > /dev/null 2>&1 || return 1
        [ "${SDK:-0}" -ge 33 ] && settings put global ingress_rate_limit_bytes_per_second 1048576
    else
        P=$(sed -n 's/^policy=//p' "$Bak/saver.bak" 2> /dev/null)
        Ing=$(sed -n 's/^ingress=//p' "$Bak/saver.bak" 2> /dev/null)
        [ "$P" = 1 ] && cmd netpolicy set restrict-background true > /dev/null 2>&1 || cmd netpolicy set restrict-background false > /dev/null 2>&1
        case "$Ing" in '' | null) settings delete global ingress_rate_limit_bytes_per_second > /dev/null 2>&1 ;; *[!0-9]*) ;; *) settings put global ingress_rate_limit_bytes_per_second "$Ing" ;; esac
    fi
    return 0
}

ToggleRun() { # name on|off [boot]
    local N="$1" S="$2" Mode="${3:-live}" Out Rc=0
    case "$N" in
        ipv6opt) T_ipv6opt "$S" || return 1 ;;
        ipv6)
            # Disable IPv6 wins: restore IPv6 Optimize first
            if [ "$S" = on ] && [ "$(CGet t.ipv6opt)" = on ]; then T_ipv6opt off > /dev/null; CDel t.ipv6opt; fi
            Out=$(Eng ipv6 ipv6 "$([ "$S" = on ] && echo off || echo on)" "$Mode" 2>&1)
            case "$Out" in *IPV6ONLY*) echo "refused: carrier data APN is IPv6-only" >&2; return 1 ;; esac
            echo "IPv6 $([ "$S" = on ] && echo disabled || echo enabled)"
            ;;
        nic)
            Out=$(Eng nic nic "$([ "$S" = on ] && echo off || echo on)" 2>&1)
            case "$Out" in *UNSUPPORTED*) echo "ethtool not available on this ROM" >&2; return 1 ;; esac
            set -- $(printf '%s\n' "$Out" | sed -n 's/^RESULT //p')
            [ "${1:-0}" -gt 0 ] || { echo "driver rejected changes" >&2; return 1; }
            echo "GRO/GSO on $1/$2 interfaces"
            ;;
        irq)
            Out=$(Eng irq irq "$([ "$S" = on ] && echo pin || echo restore)" 2>&1)
            case "$Out" in *IRQBALANCE*) echo "vendor irqbalance owns IRQ affinity" >&2; return 1 ;; esac
            set -- $(printf '%s\n' "$Out" | sed -n 's/^RESULT //p')
            [ "${2:-0}" -gt 0 ] || { echo "no network IRQs found" >&2; return 1; }
            [ "${1:-1}" -lt "$2" ] || { echo "every IRQ write failed" >&2; return 1; }
            echo "$(( $2 - $1 ))/$2 IRQs moved"
            ;;
        ksoft)
            Out=$(Eng ksoft ksoft "$([ "$S" = on ] && echo boost || echo restore)" 2>&1)
            [ "$(printf '%s\n' "$Out" | sed -n 's/^RESULT //p')" = 0 ] || { echo "renice failed" >&2; return 1; }
            echo ok
            ;;
        wifips)
            Out=$(Eng wifips wifips "$([ "$S" = on ] && echo off || echo on)" 2>&1)
            case "$Out" in
                UNSUPPORTED*) echo "iw not available" >&2; return 1 ;;
                OK*) echo "power_save $([ "$S" = on ] && echo off || echo restored)" ;;
                SKIP*) echo "no client Wi-Fi interface (hotspot active?)" >&2; return 1 ;;
                *) echo "driver rejected" >&2; return 1 ;;
            esac
            ;;
        conntrack) T_conntrack "$S" || return 1 ;;
        tc)
            if [ "$S" = on ]; then
                Out=$(Eng tc tc default 1000 1024 2>&1)
                case "$Out" in
                    CAKE*) echo "CAKE on ${Out#CAKE }" ;;
                    FQCODEL*) echo "fq_codel on ${Out#FQCODEL }" ;;
                    FQ\ *) echo "fq on ${Out#FQ }" ;;
                    QDISCFAIL*) echo "kernel rejected every qdisc" >&2; return 1 ;;
                    *) echo "no active interface for traffic control" >&2; return 1 ;;
                esac
            else
                Eng tclear tclear > /dev/null 2>&1
                echo cleared
            fi
            ;;
        netstate) T_netstate "$S" || return 1; echo ok ;;
        saver) T_saver "$S" || return 1; echo ok ;;
        rps)
            if [ "$S" = on ]; then Out=$(Eng hwtweak hwtweak 2>&1); else Out=$(Eng hwtweak hwtweak restore 2>&1); fi
            echo "${Out:-ok}" | head -n 1
            ;;
        radio)
            Out=$(Eng rtboost rt_priority "$([ "$S" = on ] && echo boost || echo restore)" 2>&1)
            set -- $(printf '%s\n' "$Out" | sed -n 's/^RESULT //p')
            [ "${1:-1}" = 0 ] || [ "${2:-0}" = 0 ] || { echo "renice failed" >&2; return 1; }
            echo ok
            ;;
        *) Fail "unknown toggle" ;;
    esac
    return $Rc
}

Toggle() {
    local N="$1" S
    S=$(OnOff "$2") || Fail "state must be on/off"
    case " $TOGGLES " in *" $N "*) ;; *) Fail "unknown toggle" ;; esac
    if ToggleRun "$N" "$S" live; then
        CSet "t.$N" "$S"
        Lg I Toggle "$N : $S"
    else
        Lg E ToggleFail "$N : $S"
        exit 1
    fi
}

# ---------------------------------------------------------------- DNS
DnsApply() {
    local H="$1" Mode Spec
    Mode=$(settings get global private_dns_mode)
    Spec=$(settings get global private_dns_specifier)
    if [ "$H" = default ] || [ -z "$H" ]; then
        if [ -s "$Bak/dns.bak" ]; then
            Mode=$(sed -n 's/^mode=//p' "$Bak/dns.bak"); Spec=$(sed -n 's/^spec=//p' "$Bak/dns.bak")
            case "$Mode" in
                hostname) if ValidHost "$Spec"; then settings put global private_dns_specifier "$Spec"; settings put global private_dns_mode hostname; return 0; fi ;;
                off | opportunistic) settings put global private_dns_mode "$Mode"; settings delete global private_dns_specifier > /dev/null 2>&1; return 0 ;;
            esac
        fi
        settings put global private_dns_mode opportunistic
        settings delete global private_dns_specifier > /dev/null 2>&1
        return 0
    fi
    ValidHost "$H" || Fail "invalid host"
    [ -s "$Bak/dns.bak" ] || printf 'mode=%s\nspec=%s\n' "$Mode" "$Spec" > "$Bak/dns.bak"
    [ "$Mode" = hostname ] && [ "$Spec" = "$H" ] && return 0
    settings put global private_dns_specifier "$H" && settings put global private_dns_mode hostname
}

Dns() {
    local H="$1"
    [ "$H" = default ] || ValidHost "$H" || Fail "invalid host"
    CSet dns "$H"
    if [ "$(CGet dns_auto)" = on ]; then DnsSync force; return; fi
    DnsApply "$H" || Fail "settings put failed"
    Lg I DNS "$H"
    echo "$H"
}

DnsKind() {
    local If
    If=$(ip route get 1.1.1.1 2> /dev/null | awk '{ for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit } }')
    case "$If" in
        wlan*) echo wifi ;;
        rmnet* | ccmni* | v4-rmnet* | v6-rmnet* | pdp* | clat*) echo mobile ;;
        *) echo unknown ;;
    esac
}

DnsSync() {
    local Want K Last
    if [ "$(CGet dns_auto)" = on ]; then
        K=$(DnsKind)
        case "$K" in
            wifi)
                Want=$(SsidDns)
                [ "$Want" = default ] || ValidHost "$Want" || Want=$(CGet dns_wifi)
                ;;
            mobile) Want=$(CGet dns_mobile) ;;
            *) return 0 ;;
        esac
    else
        Want=$(CGet dns)
    fi
    [ -n "$Want" ] || Want=default
    # hotspot clients resolve through the phone: DoT breaks that path on several ROMs
    if AnyAp && [ "$Want" != default ]; then Want=default; fi
    Last=$(cat "$Core/.dns_last" 2> /dev/null)
    [ "$1" = force ] || [ "$Last" != "$Want" ] || return 0
    DnsApply "$Want" || return 1
    printf '%s\n' "$Want" > "$Core/.dns_last"
    Lg I DNS "$Want ($K)"
    echo "$Want"
}

DnsAuto() {
    local S
    S=$(OnOff "$1") || Fail "state must be on/off"
    CSet dns_auto "$S"
    if [ "$S" = on ]; then : > "$Core/.dns_auto"; else rm -f "$Core/.dns_auto"; fi
    DnsSync force
}

DnsNet() {
    case "$1" in wifi | mobile) ;; *) Fail "network must be wifi or mobile" ;; esac
    [ "$2" = default ] || ValidHost "$2" || Fail "invalid host"
    CSet "dns_$1" "$2"
    [ "$(CGet dns_auto)" = on ] && DnsSync force
    echo "$2"
}

# ---------------------------------------------------------------- per-app rules
Uids() { # package -> every uid (all users incl. clone/work profiles)
    local P="$1" Base Users U
    Base=$(pm list packages -U "$P" 2> /dev/null | awk -v p="package:$P" '$1 == p { sub(/^uid:/, "", $2); sub(/,.*/, "", $2); print $2; exit }')
    case "$Base" in '' | *[!0-9]*) return 1 ;; esac
    [ "$Base" -ge 100000 ] && { echo "$Base"; return 0; }
    Users=$(pm list users 2> /dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p')
    [ -n "$Users" ] || Users=0
    for U in $Users; do echo $((U * 100000 + Base)); done
}

HasDscp() {
    local R="OUTPUT -m owner --uid-owner 99999 -j DSCP --set-dscp 46"
    if iptables $W -t mangle -A $R 2> /dev/null; then iptables $W -t mangle -D $R 2> /dev/null; return 0; fi
    return 1
}

IsoRule() { echo "-m owner --uid-owner $1 -j REJECT"; }

IsoAdd() {
    local U="$1" R
    R=$(IsoRule "$U")
    iptables $W -C OUTPUT $R 2> /dev/null || iptables $W -I OUTPUT $R 2> /dev/null
    ip6tables $W -C OUTPUT $R 2> /dev/null || ip6tables $W -I OUTPUT $R 2> /dev/null
    iptables $W -C OUTPUT $R 2> /dev/null
}
IsoDel() {
    local U="$1" R
    R=$(IsoRule "$U")
    while iptables $W -D OUTPUT $R 2> /dev/null; do :; done
    while ip6tables $W -D OUTPUT $R 2> /dev/null; do :; done
}
BoostAction() { if HasDscp; then echo "-j DSCP --set-dscp 46"; else echo "-j MARK --set-mark $BOOSTMARK"; fi; }
BoostAdd() {
    local U="$1" A="$2" R
    R="-m owner --uid-owner $U $A"
    iptables $W -t mangle -C OUTPUT $R 2> /dev/null || iptables $W -t mangle -I OUTPUT $R 2> /dev/null
    ip6tables $W -t mangle -C OUTPUT $R 2> /dev/null || ip6tables $W -t mangle -I OUTPUT $R 2> /dev/null
    iptables $W -t mangle -C OUTPUT $R 2> /dev/null
}
BoostDel() {
    local U="$1" A R
    for A in "-j DSCP --set-dscp 46" "-j MARK --set-mark $BOOSTMARK"; do
        R="-m owner --uid-owner $U $A"
        while iptables $W -t mangle -D OUTPUT $R 2> /dev/null; do :; done
        while ip6tables $W -t mangle -D OUTPUT $R 2> /dev/null; do :; done
    done
}

FwApps() { pm list packages -3 -U 2> /dev/null | sed -n 's/^package:\([A-Za-z0-9._]*\) uid:\([0-9]*\).*/\1 \2/p' | sort; }

Fw() { # isolate|boost pkg on|off
    local Kind="$1" P="$2" S U UL Ok=0 Tot=0 A
    S=$(OnOff "$3") || Fail "state must be on/off"
    ValidPkg "$P" || Fail "invalid package name"
    case "$Kind" in isolate | boost) ;; *) Fail "unknown rule" ;; esac
    command -v iptables > /dev/null 2>&1 || Fail "iptables not available"
    UL=$(Uids "$P") || Fail "package not installed"
    if [ "$S" = on ]; then
        [ "$Kind" = boost ] && A=$(BoostAction)
        for U in $UL; do
            Tot=$((Tot + 1))
            if [ "$Kind" = isolate ]; then IsoAdd "$U" && Ok=$((Ok + 1)); else BoostAdd "$U" "$A" && Ok=$((Ok + 1)); fi
        done
        [ "$Ok" -gt 0 ] || Fail "rule rejected by iptables"
        CSet "$([ "$Kind" = isolate ] && echo iso || echo boost).$P" 1
    else
        for U in $UL; do
            if [ "$Kind" = isolate ]; then IsoDel "$U"; else BoostDel "$U"; fi
        done
        CDel "$([ "$Kind" = isolate ] && echo iso || echo boost).$P"
    fi
    FwFlag
    Lg I Firewall "$Kind $P : $S"
    echo "$Kind $P $S"
}

FwFlag() {
    if [ -n "$(CKeys iso.)$(CKeys boost.)" ]; then : > "$Core/.fw_active"; else rm -f "$Core/.fw_active"; fi
}

FwReinstall() { # re-add every saved rule (boot / netd flush)
    local P U A="" Fixed=0
    for P in $(CKeys iso.); do
        for U in $(Uids "$P"); do
            iptables $W -C OUTPUT $(IsoRule "$U") 2> /dev/null && ip6tables $W -C OUTPUT $(IsoRule "$U") 2> /dev/null && continue
            IsoAdd "$U" && Fixed=$((Fixed + 1))
        done
    done
    for P in $(CKeys boost.); do
        [ -n "$A" ] || A=$(BoostAction)
        for U in $(Uids "$P"); do
            iptables $W -t mangle -C OUTPUT -m owner --uid-owner "$U" $A 2> /dev/null && continue
            BoostAdd "$U" "$A" && Fixed=$((Fixed + 1))
        done
    done
    [ "$Fixed" -eq 0 ] || Lg I Firewall "re-installed $Fixed rule(s)"
}

# ---------------------------------------------------------------- state / restore / reset
State() {
    local T
    printf 'preset=%s\n' "$(CGet preset)"
    printf 'tcp=%s\n' "$(CGet tcp)"
    printf 'tcp_cur=%s\n' "$(TcpCur)"
    printf 'tcp_list=%s\n' "$(TcpList)"
    printf 'dns=%s\n' "$(CGet dns)"
    printf 'dns_auto=%s\n' "$(CGet dns_auto)"
    printf 'dns_wifi=%s\n' "$(CGet dns_wifi)"
    printf 'dns_mobile=%s\n' "$(CGet dns_mobile)"
    printf 'dns_live=%s\n' "$(settings get global private_dns_specifier)"
    for T in $TOGGLES; do printf 't.%s=%s\n' "$T" "$(CGet "t.$T")"; done
    printf 'iso=%s\n' "$(CKeys iso. | tr '\n' ' ')"
    printf 'boost=%s\n' "$(CKeys boost. | tr '\n' ' ')"
    printf 'tools=%s\n' "$(for T in iw ethtool tc iptables ip; do command -v "$T" > /dev/null 2>&1 && printf '%s ' "$T"; done)"
}

Restore() {
    local N I V T
    # wait (max ~40s) for netd and an interface, like PingPimp's settle step
    for I in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
        V=$(Eng settle settle 2> /dev/null)
        case "$V" in *netd=running*iface=1*) break ;; esac
        sleep 2
    done
    V=$(CGet preset)
    [ -n "$V" ] && [ "$V" != default ] && PresetApply "$V" > /dev/null 2>&1
    V=$(CGet tcp)
    [ -n "$V" ] && TcpSet "$V" > /dev/null 2>&1
    for T in $TOGGLES; do
        [ "$(CGet "t.$T")" = on ] || continue
        if ToggleRun "$T" on boot > /dev/null 2>&1; then Lg I Restore "$T : on"; else Lg E RestoreFail "$T : on"; fi
    done
    if [ "$(CGet dns_auto)" = on ]; then : > "$Core/.dns_auto"; else rm -f "$Core/.dns_auto"; fi
    DnsSync force > /dev/null 2>&1
    FwReinstall
    FwFlag
    Lg I Restore "NetFusion boot restore finished"
}

# Persistent Tweaks OFF: kernel state is gone after reboot, so forget the intent too
BootClear() {
    local K
    for K in preset tcp; do CDel "$K"; done
    for K in $TOGGLES; do CDel "t.$K"; done
    for K in $(CKeys iso.); do CDel "iso.$K"; done
    for K in $(CKeys boost.); do CDel "boost.$K"; done
    rm -f "$Core/.fw_active" "$Core/.dns_last"
    [ "$(CGet dns_auto)" = on ] || rm -f "$Core/.dns_auto"
}

Reset() {
    local T P U
    for T in $TOGGLES; do
        [ "$(CGet "t.$T")" = on ] && ToggleRun "$T" off boot > /dev/null 2>&1
    done
    [ -s "$Bak/sysctl.bak" ] && PresetApply default > /dev/null 2>&1
    [ -s "$Bak/tcp.bak" ] && TcpSet default > /dev/null 2>&1
    for P in $(CKeys iso.); do for U in $(Uids "$P"); do IsoDel "$U"; done; done
    for P in $(CKeys boost.); do for U in $(Uids "$P"); do BoostDel "$U"; done; done
    DnsApply default > /dev/null 2>&1
    rm -rf "$Bak"; rm -f "$Store" "$Core/.dns_auto" "$Core/.dns_last" "$Core/.fw_active"
}

case "${1:-}" in
    state) State ;;
    tc_verify) TcVerify; PsVerify ;;
    preset) PresetApply "${2:-}" ;;
    tcp_list) TcpList ;;
    tcp) [ -n "${2:-}" ] || Fail "algo required"; TcpSet "$2" ;;
    toggle) Toggle "${2:-}" "${3:-}" ;;
    dns) Dns "${2:-}" ;;
    dns_auto) DnsAuto "${2:-}" ;;
    dns_net) DnsNet "${2:-}" "${3:-}" ;;
    dns_sync) DnsSync ;;
    fw_apps) FwApps ;;
    fw) Fw "${2:-}" "${3:-}" "${4:-}" ;;
    fw_verify) FwReinstall ;;
    restore) Restore ;;
    boot_clear) BootClear ;;
    reset) Reset ;;
    *) Fail "usage: pimp.sh state|preset|tcp|toggle|dns|dns_auto|dns_net|dns_sync|fw_apps|fw|fw_verify|restore|reset" ;;
esac
