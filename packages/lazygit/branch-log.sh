#!/bin/sh
# lazygit branchLogCmd: selected branch log (--all graph); commits from
# other branches not merged into the selected branch are dimmed.
branch=${1:-HEAD}
other=$(git rev-list --abbrev-commit --all --not "$branch" 2>/dev/null | tr '\n' ' ')

git log --graph --color=always --abbrev-commit --decorate --date=relative \
  --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(auto)%d%C(reset)' \
  --all "$branch" -- |
awk -v list="$other" '
  BEGIN { n = split(list, a, " "); for (i = 1; i <= n; i++) other_commits[a[i]] = 1 }
  {
    clean = $0
    gsub(/\033\[[0-9;]*m/, "", clean)
    if (match(clean, /[0-9a-f]{7,}/)) {
      h = substr(clean, RSTART, RLENGTH)
      if (h in other_commits) {
        gsub(/\033\[1;34m/, "\033[2;34m")
        gsub(/\033\[1;32m/, "\033[2;32m")
        gsub(/\033\[37m/, "\033[2;37m")
      }
    }
    print
  }'
