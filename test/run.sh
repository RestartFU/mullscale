#!/bin/bash
# Unit tests: pure parsing/rendering logic against fixtures. No root, no network.
# With MULLSCALE_TEST_PF=1 (CI, passwordless sudo) it also loads the rendered
# anchor into a real pf and reads it back.
set -u
cd "$(dirname "$0")/.." || exit 1
. lib/common.sh
F=test/fixtures
pass=0; fail=0
eq() {  # name expected actual
  if [ "$2" = "$3" ]; then pass=$((pass + 1)); echo "ok   $1"
  else fail=$((fail + 1)); echo "FAIL $1"; echo "     expected: [$2]"; echo "     actual:   [$3]"; fi
}

eq "ifaces: standalone app, Mullvad + Obscura + OrbStack present" "utun16" "$(tailscale_ifaces_from < $F/ifconfig-mullvad-connected.txt)"
eq "ifaces: none when Tailscale is down" "" "$(tailscale_ifaces_from < $F/ifconfig-no-tailscale.txt)"
eq "ifaces: IPv6-only Tailscale still detected" "utun4" "$(tailscale_ifaces_from < $F/ifconfig-v6-only.txt)"
eq "ifaces: CGNAT edge (100.128.x is NOT Tailscale)" "" "$(printf 'utun9: flags=8051<UP>\n\tinet 100.128.0.1 --> 100.128.0.1 netmask 0xffffffff\n' | tailscale_ifaces_from)"
eq "ifaces: en0 with a 100.64 ISP CGNAT address is ignored" "" "$(printf 'en0: flags=8863<UP>\n\tinet 100.70.1.2 netmask 0xffc00000\n' | tailscale_ifaces_from)"

eq "rules: render" "$(cat $F/rules-utun16.txt)" "$(render_rules utun16)"

eq "mullvad sig: connected" "connected utun17" "$(mullvad_sig_from_json < $F/mullvad-connected.json)"
eq "mullvad sig: disconnected" "disconnected -" "$(mullvad_sig_from_json < $F/mullvad-disconnected.json)"
eq "mullvad sig: garbage" "unknown -" "$(echo 'not json' | mullvad_sig_from_json)"

eq "ts info: online peers, direct first" "Running 100.64.0.20 100.64.0.30" "$(ts_info_from_json < $F/tailscale-status.json)"
eq "ts info: garbage" "unknown" "$(echo 'nope' | ts_info_from_json)"
eq "ts summary" "100.64.0.10 example.ts.net 100.64.0.20 alpha.example.ts.net" "$(ts_summary_from_json < $F/tailscale-status.json)"
eq "BackendState via plutil" "Running" "$(json_get BackendState < $F/tailscale-status.json)"

for d in tail1234.ts.net example.ts.net corp.example.com; do eq "domain ok: $d" 0 "$(valid_domain "$d"; echo $?)"; done
for d in "" "../etc" "a b.ts.net" "x;rm -rf /.ts.net" "-bad.ts.net" "nodot"; do eq "domain rejected: '$d'" 1 "$(valid_domain "$d"; echo $?)"; done

if [ "${MULLSCALE_TEST_PF:-0}" = 1 ]; then
  render_rules utun99 > /tmp/mullscale-test.rules
  sudo /sbin/pfctl -a com.apple/mullscale-test -f /tmp/mullscale-test.rules 2>/dev/null
  eq "pf: anchor loads and reads back" "pass quick on utun99 all no state" "$(sudo /sbin/pfctl -a com.apple/mullscale-test -sr 2>/dev/null)"
  eq "pf: nat exemption loads" "no nat on utun99 all" "$(sudo /sbin/pfctl -a com.apple/mullscale-test -sn 2>/dev/null)"
  sudo /sbin/pfctl -a com.apple/mullscale-test -F all >/dev/null 2>&1
fi

echo; echo "$pass passed, $fail failed"
[ $fail -eq 0 ]
