#!/usr/bin/env bash
# /gku:pr commits what belongs to the change, and resolves what is off instead
# of stopping: run it from anywhere.
#
#   bash evals/skills/pr-commits.sh
#
# Invoking /gku:pr is the request to ship the change, so work left in the tree
# is committed first — but only the work that belongs. A leftover, a generated
# file or a secret is never swept in: each is named with a way to resolve it,
# and the developer picks. The early stop on an empty committed diff is what hid
# all of this: a branch whose work was all in the worktree never reached the
# step that looks at the tree.
#
# Exits 0 when it holds, 1 otherwise.

set -u

root="$(cd "$(dirname "$0")/../.." && pwd)"
skill="$root/plugins/gku/skills/pr/SKILL.md"
[ -f "$skill" ] || { printf 'no %s\n' "$skill" >&2; exit 1; }

fails=0
note() { printf 'FAIL  %s\n' "$1"; fails=$((fails + 1)); }
# Prose wraps at the file's width and dresses phrases in backticks and bold.
flat() { tr '\n' ' ' < "$1" | tr -d '`*' | tr -s ' '; }
prf="$(flat "$skill")"
has() { printf '%s' "$1" | grep -qF -e "$2"; }

# --- Step 1: an empty committed diff is not a reason to stop -----------------

has "$prf" 'an empty committed diff with work in the tree is not a stop' \
  || note 'preflight: stops on an empty committed diff before step 5 sees the tree'
has "$prf" 'Empty diff against the base — nothing to propose' \
  && note 'preflight: the old unconditional "Empty diff" stop is back'
has "$prf" 'git switch -c' \
  || note 'preflight: on the base branch it stops instead of offering a branch'

# --- Step 5: sort, commit what belongs, resolve what does not ----------------

has "$prf" 'commits what belongs without asking' \
  || note 'step 5: does not commit the work that belongs to the change'
has "$prf" 'does not fit' \
  || note 'step 5: nothing sorts the tree before committing it'
has "$prf" 'staged by name' \
  || note 'step 5: nothing rules out git add -A, which sweeps in what the sort left out'
has "$prf" 'A secret is never committed' \
  || note 'step 5: a secret could be committed on a yes'
has "$prf" 'git stash push -u --' \
  || note 'step 5: the stash it offers cannot take an untracked file, which most leftovers are'
has "$prf" 'Mode: manual branch gets one confirmation' \
  || note 'step 5: a hand-built branch is committed without asking'
has "$prf" 'git pull --no-rebase' \
  || note 'step 5: a remote ahead of the branch stops with no way forward'

# --dry-run promises nothing changes; the offers this skill now makes (a branch,
# a commit, a pull) must be described under it, never run.
has "$prf" 'switch nothing, commit nothing, pull nothing' \
  || note 'dry-run: an offer of git switch -c or a commit can still run under --dry-run'

# --- The old rule is gone everywhere it was stated ---------------------------

has "$prf" 'Never commit on the developer' \
  && note 'rules: "never commit on the developer'"'"'s behalf" still contradicts step 5'
grep '^description:' "$skill" | grep -qF 'never commits on your behalf' \
  && note 'description: still promises it never commits'

if [ "$fails" -eq 0 ]; then
  printf 'pr-commits: commits what belongs, resolves what does not, never a secret\n'
else
  printf 'pr-commits: %s problem(s)\n' "$fails" >&2
fi
exit $((fails > 0))
