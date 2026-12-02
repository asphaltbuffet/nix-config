#!/usr/bin/env bash
# Audits every secrets/**/*.age header against secrets/agenix-rules.nix:
# recipient count, recipient types, no PQ/classic mixing, and (with --pq-only)
# no classical stanzas at all. Reads headers only; never decrypts.
# Limit: mlkem768x25519 stanzas carry no recipient tag, so this cannot tell
# which PQ key a file is encrypted to. A committed age-pq.pub that no longer
# matches its host passes here; `just pq-verify` checks that.
# Run: nix shell "nixpkgs#jq" -c bash scripts/secret-audit.sh [--pq-only]
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
cd "$here/secrets"
pq_only=false
case "${1:-}" in
  "") ;;
  --pq-only) pq_only=true ;;
  *)
    echo "usage: secret-audit.sh [--pq-only]" >&2
    exit 2
    ;;
esac

# file<TAB>expected count<TAB>comma-joined sorted expected types
expected=$(nix-instantiate --eval --strict --json -E '
  builtins.mapAttrs (_: v: v.publicKeys) (import ./agenix-rules.nix)' |
  jq -r 'to_entries[] | [.key, (.value | length),
    (.value | map(if startswith("ssh-ed25519") then "ssh-ed25519"
                  elif startswith("age1pq1") then "mlkem768x25519"
                  elif startswith("age1") then "X25519"
                  else "unknown" end) | unique | join(","))] | @tsv')

known='^(ssh-ed25519|ssh-rsa|X25519|mlkem768x25519|scrypt)$'
fail=0
while IFS=$'\t' read -r file want_n want_types; do
  if [[ ! -f "$file" ]]; then
    echo "FAIL $file: in rules but missing on disk"
    fail=1
    continue
  fi
  # Stanza types from the header only; stop at the MAC line. Unknown types are grease.
  types=$(LC_ALL=C sed -n -e '/^--- /q' -e 's/^-> \([^ ]*\).*/\1/p' "$file" | rg "$known" || true)
  got_n=$(printf '%s' "$types" | rg -c . || true)
  got_n=${got_n:-0}
  got_types=$(printf '%s\n' "$types" | rg . | LC_ALL=C sort -u | paste -sd, - || true)
  [[ "$got_n" == "$want_n" ]] || {
    echo "FAIL $file: $got_n recipients, rules say $want_n"
    fail=1
  }
  [[ "$got_types" == "$want_types" ]] || {
    echo "FAIL $file: types '$got_types', rules say '$want_types'"
    fail=1
  }
  [[ "$got_types" != *,* ]] || {
    echo "FAIL $file: mixed recipient types '$got_types'"
    fail=1
  }
  if $pq_only && [[ "$got_types" != "mlkem768x25519" ]]; then
    echo "FAIL $file: not PQ-only ('$got_types')"
    fail=1
  fi
done <<<"$expected"

# Files on disk the rules don't mention
while read -r f; do
  printf '%s\n' "$expected" | cut -f1 | rg -qxF "$f" || {
    echo "FAIL $f: on disk but not in rules"
    fail=1
  }
done < <(fd -e age . | sed 's|^\./||' | sort)

[[ $fail == 0 ]] && echo "OK: all headers match agenix-rules.nix"
exit $fail
