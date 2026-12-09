#!/usr/bin/env bash
# A feature branch with nothing committed: the change is all in the tree, beside
# a debug.log that is not part of it. origin is a bare clone inside .git, so the
# preflight finds a remote that already has main, and git status does not list it.
set -eu
. "$(dirname "$0")/../fixture.sh"
git clone -q --bare . .git/origin.git
git remote add origin "$PWD/.git/origin.git"
# A push to a local remote runs git-receive-pack, which a PATH search finds as
# Apple's shim in /usr/bin — the one the sandbox cannot run (evals/live/README.md).
# "git receive-pack" finds git itself, which the README's wrapper puts first.
git config remote.origin.receivepack 'git receive-pack'
git fetch -q origin
git switch -q -c feature/sign
cat >> lib/math.sh <<'BASH'

# sign <x> — prints -1, 0 or 1
sign() {
  if [ "$1" -lt 0 ]; then echo -1; elif [ "$1" -gt 0 ]; then echo 1; else echo 0; fi
}
BASH
cat > tests/test_sign.sh <<'BASH'
check 'sign negative' -1 "$(sign -4)"
check 'sign zero' 0 "$(sign 0)"
check 'sign positive' 1 "$(sign 7)"
BASH
printf 'sign -4 -> -1\nsign 0 -> 0\nTODO remove before commit\n' > debug.log
