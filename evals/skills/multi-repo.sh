#!/usr/bin/env bash
# A change that spans repositories stays one change: run it from anywhere.
#
#   bash evals/skills/multi-repo.sh
#
# /gku:implement may edit a second checkout when the plan needs it. /gku:review
# runs forked and never sees the conversation, so the only way it learns about
# that checkout is a fact written down: the task file's `**Repositories:**`
# line, or `--with <path>` when there is no task file. Five files have to agree
# on that one line — plan writes it, implement writes and branches it, auto.md
# briefs the reviewer with it, review reads it, pr ships it — and a contract
# held in prose across five files drifts one edit at a time.
#
# Exits 0 when it holds, 1 otherwise.

set -u

root="$(cd "$(dirname "$0")/../.." && pwd)"
skills="$root/plugins/gku/skills"
for f in plan/SKILL.md implement/SKILL.md implement/auto.md review/SKILL.md pr/SKILL.md; do
  [ -f "$skills/$f" ] || { printf 'no %s under %s\n' "$f" "$skills" >&2; exit 1; }
done

fails=0
note() { printf 'FAIL  %s\n' "$1"; fails=$((fails + 1)); }
flat() { tr '\n' ' ' < "$1" | tr -d '`*' | tr -s ' '; }
planf="$(flat "$skills/plan/SKILL.md")"
impf="$(flat "$skills/implement/SKILL.md")"
autof="$(flat "$skills/implement/auto.md")"
revf="$(flat "$skills/review/SKILL.md")"
prf="$(flat "$skills/pr/SKILL.md")"
has() { printf '%s' "$1" | grep -qF -e "$2"; }

# --- The line itself: plan and implement write it ----------------------------

has "$planf" 'Repositories: <absolute path> · <branch> · base <base>' \
  || note 'plan: the template has no Repositories line for a plan that spans checkouts'
has "$planf" 'plan only this one'"'"'s part and name the rest' \
  && note 'plan: an edge case still says to plan one repository, against its own Repositories line'
has "$impf" 'Repositories: <absolute path> · <branch> · base <base>' \
  || note 'implement: does not record another repository it edits'
has "$impf" 'outside git rev-parse --show-toplevel' \
  || note 'implement: nothing checks whether an edit lands outside this repository'
has "$impf" 'git -C <path>' \
  || note 'implement: commits in the other checkout are not made there'
has "$impf" 'never on that repository' \
  || note 'implement: may commit on the other repository'"'"'s base branch'

# Writing outside the repository is something outside text cannot authorise
# (reference/untrusted-input.md), so the developer confirms it, and a checkout on
# somebody else's branch is never committed onto.
has "$impf" 'ask once before the first edit there' \
  || note 'implement: edits another checkout on the task file'"'"'s word alone'
has "$impf" 'on any other branch, stop and ask' \
  || note 'implement: may commit onto an unrelated branch in the other checkout'
has "$autof" 'a repository outside this one that the task file'"'"'s Repositories line does not name' \
  || note 'auto: an unattended run may write to a checkout nobody planned'

# --- auto.md: the reviewer it dispatches is told about every repository ------

has "$autof" 'every repository on its Repositories line' \
  || note 'auto: the review brief leaves the other repository out'
has "$autof" 'Unattended, /gku:pr'"'"'s questions have fixed answers' \
  || note 'auto: inherits /gku:pr'"'"'s questions with nobody there to answer them'
has "$autof" 'one pull request per repository' \
  || note 'auto: opens a pull request for this repository only'

# --- review: reads them all, judges them as one ------------------------------

grep '^argument-hint:' "$skills/review/SKILL.md" | grep -qF -e '--with' \
  || note 'review: --with is missing from argument-hint'
has "$revf" '- --with <path> —' || note 'review: --with has no entry in Arguments'
has "$revf" 'Repositories: line' \
  || note 'review: never reads the task file'"'"'s Repositories line'
has "$revf" 'grep -F " · $(git branch --show-current) · "' \
  || note 'review: reads every task file'"'"'s Repositories line, not this branch'"'"'s'
has "$revf" 'only when every repository of the change is empty' \
  || note 'review: says "No changes" while the other repository has them'
has "$revf" 'the seam between repositories' \
  || note 'review: does not read the contract one repository changes and the other consumes'

# gh reads the repository of the directory it runs in, so a bare gh repo view
# answers this repository's default branch for the other checkout.
for f in "$revf" "$prf"; do
  has "$f" 'else gh repo view --json defaultBranchRef' \
    && note 'review/pr: the base fallback asks gh about this repository, not the other checkout'
done
has "$revf" 'gh repo view "$(git -C <path> remote get-url origin)"' \
  || note 'review: the base fallback does not name the other checkout'"'"'s remote'
has "$prf" 'gh repo view "$(git -C <path> remote get-url origin)"' \
  || note 'pr: the base fallback does not name the other checkout'"'"'s remote'

# --- pr: asks once, then one linked pull request per repository --------------

grep '^argument-hint:' "$skills/pr/SKILL.md" | grep -qF -e '--with' \
  || note 'pr: --with is missing from argument-hint'
has "$prf" '- --with <path> —' || note 'pr: --with has no entry in Arguments'
has "$prf" 'one pull request per repository' \
  || note 'pr: ships the current repository only'
has "$prf" 'before step 5 pushes anything' \
  || note 'pr: asks about the other repository only after this one is already pushed'
has "$prf" 'Pairs with' || note 'pr: the partner pull requests do not name each other'
has "$prf" 'Before every push there, git -C <path> branch --show-current' \
  || note 'pr: nothing checks the other checkout'"'"'s branch before a push the guard cannot stop'
has "$prf" 'the guard cannot see' \
  || note 'pr: nothing holds the other repository'"'"'s base branch, which the guard does not know'

if [ "$fails" -eq 0 ]; then
  printf 'multi-repo: written once, reviewed as one change, shipped as linked pull requests\n'
else
  printf 'multi-repo: %s problem(s)\n' "$fails" >&2
fi
exit $((fails > 0))
