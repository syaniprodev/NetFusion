# NetFusion
VinNet + PingPimp in one KernelSU module with an interactive WebUI.

- Pages: Dashboard, Tweaks (VinNet), Network (PingPimp), Settings, Info
- Network page: presets, TCP algorithm, kernel/radio toggles, Private DNS (also per network), per-app Block and Boost
- Changes survive reboot only when "Persistent Tweaks" is ON in Settings
- Do not run it together with the original VinNet module (same sysctl/qdisc values)
- Uninstalling the module reverts presets, TCP, toggles, DNS and firewall rules
