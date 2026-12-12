# shellcheck shell=bash
# Linux versions of the mullscale commands. Sourced by bin/mullscale.

linux_root() {
  if [ "$(id -u)" = 0 ]; then "$@"
  elif command -v sudo >/dev/null; then sudo "$@"
  elif command -v doas >/dev/null; then doas "$@"
  else die "this needs root: re-run as root"; fi
}

preflight() {
  [ -n "$(mullvad_cli)" ] || die "Mullvad VPN app not found. Install it from https://mullvad.net/download"
  [ -n "$(ts_cli)" ] || die "Tailscale not found. Install it from https://tailscale.com/download/linux"
  linux_root /bin/sh -c 'command -v nft && command -v ip' >/dev/null || die "nft and ip are required. Install nftables and iproute2."
  uses_systemd || command -v rc-service >/dev/null || die "systemd or OpenRC is required."
}

service_active() {
  if uses_systemd; then systemctl is-active --quiet mullscale.service
  else rc-service --quiet mullscale status >/dev/null 2>&1; fi
}

# Only root can read the firewall, and status must not ask for a password.
check_firewall() {
  local as=()
  [ "$(id -u)" = 0 ] || as=(sudo -n)
  if ! "${as[@]}" true 2>/dev/null; then warn "firewall table not checked (needs root: sudo mullscale)"
  elif "${as[@]}" nft list table inet mullscale >/dev/null 2>&1; then ok "firewall table loaded"
  else bad "firewall table missing (run: mullscale fix)"; fi
}

cmd_status() {
  local TS msig ts_ip="" peer peer_name
  TS="$(ts_cli)"
  msig="$(to 5 "$(mullvad_cli)" status 2>/dev/null | head -1)"
  echo "${B}Apps${N}"
  check_mullvad "$msig"
  if to 5 "$TS" status --peers=false >/dev/null 2>&1; then
    ts_ip="$(to 5 "$TS" ip -4 2>/dev/null)"; ok "Tailscale: running (${ts_ip:-?})"
  else bad "Tailscale: not running"; fi

  echo "${B}Services${N}"
  if service_active; then ok "mullscale service active"; else bad "mullscale service not active (run: mullscale install)"; fi
  check_firewall
  if ip rule show pref 5209 2>/dev/null | grep -q .; then ok "routing rule loaded"; else bad "routing rule missing (run: mullscale fix)"; fi

  echo "${B}Live tests${N}"
  read -r peer peer_name <<<"$(to 8 "$TS" status 2>/dev/null | ts_peer_from_status "$ts_ip")"
  if [ -z "$peer" ]; then warn "no online peer to test against"
  else
    if to 8 "$TS" ping -c 1 --timeout 5s "$peer" 2>/dev/null | grep -q '^pong'; then ok "Tailscale transport → $peer_name"
    else bad "Tailscale transport → $peer_name"; fi
    if ping -c 2 -W 2 -q "$peer" 2>/dev/null | grep -qE ' [12] received'; then ok "system traffic → $peer"
    else warn "no ping reply from $peer (its firewall, or ours? try: mullscale fix)"; fi
    if to 5 getent hosts "$peer_name" >/dev/null; then ok "MagicDNS $peer_name"
    else warn "MagicDNS $peer_name does not resolve (it needs systemd-resolved while Mullvad is connected)"; fi
  fi
  check_internet "$msig"
  summary
}

cmd_install() {
  preflight
  echo "${B}Installing mullscale $MULLSCALE_VERSION${N}"
  linux_root /bin/bash "$SRC/libexec/linux-root" install || die "install failed"
  echo; cmd_status
}

cmd_uninstall() { linux_root /bin/bash "$SRC/libexec/linux-root" uninstall; }

cmd_fix() {
  echo "Reloading the Tailscale exception..."
  if uses_systemd; then linux_root systemctl restart mullscale.service
  else linux_root rc-service mullscale restart; fi || die "reload failed (run: mullscale install)"
  cmd_status
}

cmd_logs() {
  uses_systemd || die "OpenRC keeps no log for mullscale; check the system log."
  journalctl -u mullscale.service -n 40 -f
}
