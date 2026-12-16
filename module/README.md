# NetFusion
VinNet + PingPimp in one KernelSU module with an interactive WebUI.

- WebUI in the Akasha Terminal / Living Flow style: Home, Tweaks, Network (+ App Rules), Settings, Info (bell icon)
- Tweaks page: network preset and TCP (confirm bar), VinNet tweaks, PingPimp kernel/radio toggles with capability checks
- Network page: live connection info, Private DNS (also per network), per-app Block and Boost
- Changes survive reboot only when "Persistent Tweaks" is ON in Settings
- Removed from VinNet: QDISC (replaced by Traffic Control) and TCP Slow Start (covered by Network Preset)
- While "Optimize NetDev" is on, presets skip the 3 netdev values it owns
- Do not run it together with the original VinNet module (same sysctl/qdisc values)
- Uninstalling the module reverts presets, TCP, toggles, DNS and firewall rules
