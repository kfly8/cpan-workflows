#!/bin/sh
# Stores a token of PAUSE in the environment "pause" of each repository listed by modules.txt. Usage:
#   sh author/set-token.sh
#
# Asks for the token, without showing it. Create it on https://pause.perl.org/pause/authenquery?ACTION=new_token

set -u
modules=$(dirname "$0")/modules.txt
[ -s "$modules" ] && [ -r "$modules" ] || { echo "Cannot read $modules" >&2; exit 1; }

if [ -t 0 ]; then
    trap 'stty echo' EXIT
    trap 'exit 1' INT TERM
    stty -echo || exit 1
    printf 'Token of PAUSE: '
fi
read -r token
if [ -t 0 ]; then
    stty echo
    echo
fi

# <user>:<id>:<secret>, in full: GitHub would store anything, and the next release would fail
if ! printf '%s\n' "$token" | grep -Eq '^[A-Z][A-Z0-9-]*:[0-9a-f]{32}:[0-9a-f]{64}$'; then
    echo 'This is not a whole token of PAUSE: USER, 32 and 64 hexadecimal digits, separated by colons. Nothing has been changed.' >&2
    exit 1
fi

failed=0
while read -r module || [ -n "$module" ]; do
    # Not as an argument, which other processes could see
    if printf '%s' "$token" | gh secret set PAUSE_TOKEN --env pause --repo "kfly8/$module" > /dev/null; then
        echo "ok      $module"
    else
        echo "FAILED  $module"
        failed=1
    fi
done < "$modules"
[ $failed = 0 ] || echo 'Some repositories still have the previous token: do not revoke it, and run this again.' >&2
exit $failed
