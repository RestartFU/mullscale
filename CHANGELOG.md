# Changelog

## 1.0.0
First public release.
- Firewall guard: pf exception pinned to Tailscale's utun, ordered before Mullvad's kill switch, self-healing every 2 s, 120 s grace through network changes.
- Tailscale watcher: detects the "Running but dead" state after Mullvad connects (boot race) and relaunches Tailscale.
- MagicDNS resolver for the tailnet domain, detected automatically.
- Turns off Mullvad DNS content blockers (they collide with 100.64.0.0/10).
- Wrapper for the `tailscale` CLI that always matches the app.
- `mullscale status` health check with live end-to-end tests; `fix`, `install`, `uninstall`, `logs`.
- No dependencies beyond macOS built-ins.
