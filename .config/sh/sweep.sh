# sweep — reset the local dev environment to a clean baseline.
#
# Sourced by .zshrc/.bashrc. The function body is a subshell, so pipefail,
# helper functions, and nvm sourcing don't leak into the interactive shell.
#
# Iterates the repos listed by repos() (see repos.sh / ~/.repos.local).
# First checks the C toolchain can build a test program; if it can't (e.g.
# Xcode lagging a macOS upgrade), brew upgrade, AUR upgrades and bundle install
# are skipped.
# For each repo:
#   - git fetch --prune + git worktree prune
#   - remove worktrees without an open PR, and leftover worktree directories
#     (only run sweep when every worktree you're using has an open PR)
#   - switch to the default branch and pull (skipped if the tree is dirty)
#   - delete local branches that aren't the default or checked out in a worktree
#   - bundle install / pnpm install if the repo uses them
#   - git maintenance run
#   - record the node/ruby versions the repo (and its worktrees) pin
# Then:
#   - brew update / upgrade / autoremove / cleanup (macOS)
#   - pacman/paru -Syu, remove orphans, prune package and AUR build caches,
#     flag unmerged .pacnew/.pacsave files (Arch; prompts for sudo)
#   - uninstall nvm node versions and rbenv rubies no repo needs
#   - install missing default gems (~/.rbenv/default-gems) into kept rubies
#   - uninstall superseded gem versions from kept rubies, except any that a
#     Gemfile.lock in the repos, their worktrees or this dotfiles repo pins
#   - pnpm store prune, nvm cache clear
#   - docker system prune (volumes and tagged images untouched)
# Failed or skipped steps are listed in the summary, and sweep exits non-zero.
#
# Usage: sweep [-n|--dry-run]
#   --dry-run: fetch and report, but make no changes.

sweep() (
  set -o pipefail

  DRY_RUN=0
  case "${1:-}" in
    -n|--dry-run) DRY_RUN=1 ;;
    "") ;;
    *) echo "Usage: sweep [-n|--dry-run]" >&2; exit 2 ;;
  esac

  say()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
  note() { printf '    %s\n' "$*"; }
  warn() { printf '    \033[33m%s\033[0m\n' "$*"; }

  # like warn, but also listed in the summary and makes sweep exit non-zero
  FAILURES=()
  fail() { warn "$*"; FAILURES+=("$*"); }

  run() {
    if (( DRY_RUN )); then
      note "[dry-run] $*"
    else
      "$@"
    fi
  }

  contains() {
    local x="$1" i
    shift
    for i in "$@"; do [[ "$i" == "$x" ]] && return 0; done
    return 1
  }

  # --- repo list ---------------------------------------------------------------

  if ! command -v repos >/dev/null; then
    echo "repos() not found — is ~/.config/sh/repos.sh sourced?" >&2
    exit 1
  fi

  repo_list=$(repos) || exit 1
  if [[ -z "$repo_list" ]]; then
    echo "Project list is empty" >&2
    exit 1
  fi
  REPOS=()
  while IFS= read -r line; do REPOS+=("$line"); done <<< "$repo_list"

  NODE_SPECS=()
  RUBY_SPECS=()
  CHECKOUTS=()
  SUMMARY=()

  disk_free_kb() { df -k "$HOME" | awk 'NR==2 {print $4}'; }
  FREE_BEFORE=$(disk_free_kb)

  # --- toolchain -----------------------------------------------------------------

  # Building from source (brew, AUR, native gems) fails when the compiler can't link,
  # e.g. an Xcode older than the macOS SDK. Check up front instead of failing
  # halfway through an upgrade.
  cc_works() {
    local tmp rc
    # on macOS, invoking the /usr/bin/cc shim without developer tools pops an
    # install dialog
    if [[ "$(uname)" == "Darwin" ]]; then
      xcode-select -p >/dev/null 2>&1 || return 1
    fi
    command -v cc >/dev/null || return 1
    tmp=$(mktemp -d) || return 1
    printf 'int main(void) { return 0; }\n' | command cc -x c - -o "$tmp/a.out" >/dev/null 2>&1
    rc=$?
    rm -rf "$tmp"
    return $rc
  }

  say "toolchain"
  if cc_works; then
    TOOLCHAIN_OK=1
    note "cc ok"
  else
    TOOLCHAIN_OK=0
    fail "cc can't build a test program — skipping brew upgrade, AUR upgrades and bundle install"
    if [[ "$(uname)" == "Darwin" ]]; then
      note "developer dir: $(xcode-select -p 2>/dev/null || echo none)"
      note "update Xcode to match macOS, or: sudo xcode-select -s /Library/Developer/CommandLineTools"
    fi
  fi

  # --- homebrew ----------------------------------------------------------------

  if command -v brew >/dev/null; then
    say "homebrew"
    run brew update || fail "brew update failed"
    if (( TOOLCHAIN_OK )); then
      run brew upgrade || fail "brew upgrade failed"
    else
      note "brew upgrade skipped (toolchain)"
    fi
    run brew autoremove || fail "brew autoremove failed"
    run brew cleanup --prune=all || fail "brew cleanup failed"
  fi

  # --- pacman / paru -------------------------------------------------------------

  # Arch doesn't support partial upgrades, so repo packages always upgrade and
  # the toolchain only gates AUR builds. Upgrades stay interactive (no
  # --noconfirm) so paru can show PKGBUILD diffs for review.
  clean_pacman() {
    say "pacman"
    if (( ! DRY_RUN )) && ! sudo -v; then
      fail "sudo unavailable — pacman skipped"
      return 1
    fi

    if (( TOOLCHAIN_OK )) && command -v paru >/dev/null; then
      run paru -Syu || fail "paru -Syu failed"
    else
      (( TOOLCHAIN_OK )) || note "AUR upgrades skipped (toolchain)"
      run sudo pacman -Syu || fail "pacman -Syu failed"
    fi

    # dependencies nothing requires any more (brew autoremove)
    local orphans=() p
    while IFS= read -r p; do orphans+=("$p"); done < <(pacman -Qdtq)
    if (( ${#orphans[@]} )); then
      run sudo pacman -Rns --noconfirm "${orphans[@]}" || fail "orphan removal failed"
      SUMMARY+=("pacman: removed orphans ${orphans[*]}")
    fi

    # keep the two newest versions of installed packages for rollback, none of
    # uninstalled ones
    if command -v paccache >/dev/null; then
      run sudo paccache -rk2 || fail "paccache failed"
      run sudo paccache -ruk0 || fail "paccache failed"
    else
      warn "paccache not found (install pacman-contrib) — package cache left as is"
    fi

    # partial downloads left behind by interrupted syncs
    if [[ ! -e /var/lib/pacman/db.lck ]]; then
      run sudo find /var/cache/pacman/pkg -mindepth 1 -maxdepth 1 -type d -name 'download-*' -exec rm -rf {} +
    fi

    # paru keeps a git clone per AUR package base. Drop clones of packages no
    # longer installed, and build leftovers (sources, built packages) from the
    # rest — the git history stays so paru can still diff PKGBUILDs.
    local clone_dir="${XDG_CACHE_HOME:-$HOME/.cache}/paru/clone" foreign=() d name keep
    if [[ -d "$clone_dir" ]]; then
      while IFS= read -r p; do foreign+=("$p"); done < <(pacman -Qmq)
      while IFS= read -r d; do
        keep=0
        # a split package's clone is named after its base, so check every pkgname
        while IFS= read -r name; do
          contains "$name" "${foreign[@]}" && keep=1
        done < <(basename "$d"; sed -n 's/^[[:space:]]*pkgname = //p' "$d/.SRCINFO" 2>/dev/null)
        if (( keep )); then
          run git -C "$d" clean -ffdxq || fail "paru: git clean failed in $d"
        else
          run rm -rf "$d"
          SUMMARY+=("paru: removed clone $(basename "$d")")
        fi
      done < <(find "$clone_dir" -mindepth 1 -maxdepth 1 -type d)
    fi

    local pacnew
    pacnew=$(find /etc \( -name '*.pacnew' -o -name '*.pacsave' \) 2>/dev/null)
    if [[ -n "$pacnew" ]]; then
      warn "unmerged config files — review with: sudo DIFFPROG='nvim -d' pacdiff"
      while IFS= read -r p; do note "$p"; done <<< "$pacnew"
      SUMMARY+=("pacman: $(wc -l <<< "$pacnew" | tr -d ' ') unmerged .pacnew/.pacsave file(s)")
    fi
  }

  command -v pacman >/dev/null && clean_pacman

  # --- per-repo version pins -----------------------------------------------------

  collect_versions() {
    local dir="$1" f spec
    for f in .nvmrc .node-version; do
      if [[ -f "$dir/$f" ]]; then
        spec="$(tr -d '[:space:]' < "$dir/$f")"
        [[ -n "$spec" ]] && NODE_SPECS+=("$spec")
      fi
    done
    if [[ -f "$dir/.ruby-version" ]]; then
      spec="$(tr -d '[:space:]' < "$dir/.ruby-version")"
      spec="${spec#ruby-}"
      [[ -n "$spec" ]] && RUBY_SPECS+=("$spec")
    fi
  }

  # --- worktrees -------------------------------------------------------------------

  # A worktree is kept only while it has an open pull request. Any other
  # worktree — PR merged or closed, or never opened — is removed, uncommitted
  # changes and all, so only run sweep when every worktree you're using has an
  # open PR. `git worktree lock` one to keep it regardless. Directories left in
  # the worktree roots that git no longer knows as worktrees are removed too.
  #
  # If GitHub can't be asked about every worktree, none are removed. Repos
  # whose origin isn't on GitHub keep their worktrees.

  # owner/name of the repo's GitHub origin; fails if origin isn't on GitHub
  github_slug() {
    local url slug
    url=$(git -C "$1" remote get-url origin 2>/dev/null) || return 1
    slug=$(sed -nE 's#^.*github\.com[:/]([^/]+/[^/]+)$#\1#p' <<< "${url%.git}")
    [[ -n "$slug" ]] && echo "$slug"
  }

  # Prints "open" if the worktree has an open PR, else "none". Looks the PR up
  # by the branch it pushes to (often not its local name), then by its HEAD
  # commit, which also covers detached worktrees. Fails if GitHub can't be asked.
  open_pr() {
    local slug="$1" wt="$2" branch="$3" ref n head
    if [[ -n "$branch" ]]; then
      ref=$(git -C "$wt" config "branch.$branch.merge" 2>/dev/null)
      ref="${ref#refs/heads/}"
      if [[ "$ref" == refs/pull/*/head ]]; then
        # checked out from a fork with gh pr checkout
        n="${ref#refs/pull/}"
        n=$(gh pr view "${n%/head}" -R "$slug" --json state --jq '.state') || return 1
        [[ "$n" == "OPEN" ]] && { echo open; return 0; }
      else
        n=$(gh pr list -R "$slug" --state open --head "${ref:-$branch}" --json number --jq length) || return 1
        (( n > 0 )) && { echo open; return 0; }
      fi
    fi
    # a commit can only be in a PR once it's pushed
    head=$(git -C "$wt" rev-parse HEAD) || return 1
    if [[ -z "$(git -C "$wt" rev-list -n 1 "$head" --not --remotes)" ]]; then
      n=$(gh api "repos/$slug/commits/$head/pulls?per_page=100" --jq '[.[] | select(.state == "open")] | length') || return 1
      (( n > 0 )) && { echo open; return 0; }
    fi
    echo none
  }

  clean_worktrees() {
    local repo="$1" sep=$'\x1f' here records=() registered=() to_remove=() rec
    local wt head branch locked main slug state root d removed=0 leftovers=0 lookup_failed=0

    here=$(pwd -P)
    inside() { [[ "$here" == "$1" || "$here" == "$1"/* ]]; }
    holds_worktree() {
      local p
      for p in "${registered[@]}"; do [[ "$p" == "$1"/* ]] && return 0; done
      return 1
    }

    # one record per worktree: path, HEAD, branch (empty if detached), locked
    while IFS= read -r rec; do records+=("$rec"); done < <(
      git -C "$repo" worktree list --porcelain | awk -v s="$sep" '
        function emit() { if (p != "") print p s h s b s l; p = "" }
        /^worktree / { emit(); p = substr($0, 10); h = ""; b = ""; l = 0 }
        /^HEAD /     { h = $2 }
        /^branch /   { b = substr($0, 8); sub(/^refs\/heads\//, "", b) }
        /^locked/    { l = 1 }
        END          { emit() }'
    )
    (( ${#records[@]} )) || return 0

    for rec in "${records[@]}"; do
      IFS="$sep" read -r wt head branch locked <<< "$rec"
      registered+=("$wt")
    done
    main="${registered[0]:-${registered[1]}}" # bash arrays start at 0, zsh at 1

    # the first record is the main worktree
    if (( ${#records[@]} > 1 )); then
      if ! slug=$(github_slug "$repo"); then
        note "origin isn't on GitHub — worktrees left as they are"
        SUMMARY+=("$repo: worktrees left as they are (not on GitHub)")
      elif ! command -v gh >/dev/null; then
        fail "$repo: gh not found — no worktrees removed"
      else
        for rec in "${records[@]:1}"; do
          IFS="$sep" read -r wt head branch locked <<< "$rec"
          if (( locked )); then
            note "kept $(basename "$wt") (locked)"
          elif inside "$wt"; then
            note "kept $(basename "$wt") (sweep is running inside it)"
          elif ! state=$(open_pr "$slug" "$wt" "$branch"); then
            lookup_failed=1
            break
          elif [[ "$state" == "none" ]]; then
            to_remove+=("$wt")
          fi
        done

        if (( lookup_failed )); then
          fail "$repo: couldn't look up PRs on GitHub — no worktrees removed"
        else
          for wt in "${to_remove[@]}"; do
            if [[ -n "$(git -C "$wt" status --porcelain 2>/dev/null)" ]]; then
              warn "$(basename "$wt") has uncommitted changes — discarding them"
            fi
            note "removing $(basename "$wt") (no open PR)"
            if run git -C "$repo" worktree remove --force "$wt"; then
              removed=$((removed + 1))
            else
              fail "$repo: could not remove worktree $wt"
            fi
          done
        fi
      fi
    fi

    # Leftover directories that aren't worktrees, in the roots Claude Code and
    # wta create them in. Skip any holding a worktree, e.g. wta's ai/ for ai/foo.
    for root in "$main/.claude/worktrees" "$main.worktrees"; do
      [[ -d "$root" ]] || continue
      while IFS= read -r d; do
        contains "$d" "${registered[@]}" && continue
        holds_worktree "$d" && continue
        inside "$d" && continue
        note "removing $(basename "$d") (not a worktree)"
        run rm -rf -- "$d" && leftovers=$((leftovers + 1))
      done < <(find "$root" -mindepth 1 -maxdepth 1 -type d)
    done

    if (( removed || leftovers )); then
      SUMMARY+=("$repo: $removed worktree(s) and $leftovers leftover dir(s) removed")
    fi
  }

  # --- per-repo cleanup ----------------------------------------------------------

  clean_repo() {
    local repo="$1"
    say "$repo"

    if ! git -C "$repo" rev-parse --git-dir >/dev/null 2>&1; then
      warn "not a git repo — skipped"
      SUMMARY+=("$repo: skipped (not a git repo)")
      return 1
    fi

    git -C "$repo" fetch --prune --quiet origin || fail "$repo: fetch failed"
    run git -C "$repo" worktree prune
    clean_worktrees "$repo"

    local default
    default=$(git -C "$repo" symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@')
    if [[ -z "$default" ]]; then
      if git -C "$repo" show-ref --verify --quiet refs/remotes/origin/main; then
        default="main"
      else
        default="master"
      fi
    fi

    # Branches checked out in any worktree (including the main one) are off-limits,
    # and every worktree's version pins count as still needed.
    local wt_branches=() wt_paths=() p b
    while IFS= read -r p; do wt_paths+=("$p"); done \
      < <(git -C "$repo" worktree list --porcelain | sed -n 's/^worktree //p')
    while IFS= read -r b; do wt_branches+=("$b"); done \
      < <(git -C "$repo" worktree list --porcelain | sed -n 's|^branch refs/heads/||p')

    for p in "${wt_paths[@]}"; do
      collect_versions "$p"
      [[ -d "$p" ]] && CHECKOUTS+=("$p")
    done

    if [[ -n "$(git -C "$repo" status --porcelain --untracked-files=no)" ]]; then
      warn "working tree is dirty — left untouched (versions still recorded)"
      SUMMARY+=("$repo: skipped (dirty working tree)")
      return 0
    fi

    if [[ "$(git -C "$repo" branch --show-current)" != "$default" ]]; then
      run git -C "$repo" switch --quiet "$default" || { fail "$repo: could not switch to $default"; return 1; }
    fi
    run git -C "$repo" pull --ff-only --quiet origin "$default" || fail "$repo: pull failed"

    local deleted=0 ahead
    while IFS= read -r b; do
      [[ "$b" == "$default" ]] && continue
      contains "$b" "${wt_branches[@]}" && continue
      ahead=$(git -C "$repo" rev-list --count "origin/$default..$b" 2>/dev/null || echo "?")
      [[ "$ahead" != "0" ]] && warn "$b has $ahead commits not on origin/$default"
      run git -C "$repo" branch -D "$b" && deleted=$((deleted + 1))
    done < <(git -C "$repo" for-each-ref --format='%(refname:short)' refs/heads)

    if [[ -f "$repo/Gemfile.lock" || -f "$repo/Gemfile" ]] && command -v bundle >/dev/null; then
      if (cd "$repo" && bundle check >/dev/null 2>&1); then
        :
      elif (( TOOLCHAIN_OK )); then
        run bash -c "cd '$repo' && bundle install" || fail "$repo: bundle install failed"
      else
        fail "$repo: bundle install skipped (toolchain)"
      fi
    fi
    if [[ -f "$repo/pnpm-lock.yaml" ]] && command -v pnpm >/dev/null; then
      run bash -c "cd '$repo' && pnpm install --frozen-lockfile --prefer-offline" || fail "$repo: pnpm install failed"
    fi

    run git -C "$repo" maintenance run --quiet || fail "$repo: git maintenance failed"

    SUMMARY+=("$repo: on $default, $deleted branch(es) deleted")
  }

  for repo in "${REPOS[@]}"; do
    clean_repo "$repo"
  done

  # --- node versions (nvm) ---------------------------------------------------------

  NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  export NVM_DIR
  if [[ -s "$NVM_DIR/nvm.sh" ]]; then
    say "node versions"
    . "$NVM_DIR/nvm.sh" --no-use

    NODE_KEEP=()
    v=$(nvm version default)
    [[ "$v" != "N/A" ]] && NODE_KEEP+=("$v")
    for spec in "${NODE_SPECS[@]}"; do
      v=$(nvm version "$spec")
      if [[ "$v" == "N/A" ]]; then
        warn "a repo pins node '$spec' but no installed version matches"
      else
        contains "$v" "${NODE_KEEP[@]}" || NODE_KEEP+=("$v")
      fi
    done
    note "keeping: ${NODE_KEEP[*]:-none}"

    if [[ ${#NODE_SPECS[@]} -eq 0 ]]; then
      warn "no repo pins a node version — skipping node uninstalls"
    else
      while IFS= read -r v; do
        contains "$v" "${NODE_KEEP[@]}" && continue
        run nvm uninstall "$v"
        SUMMARY+=("node $v: uninstalled")
      done < <(ls "$NVM_DIR/versions/node" 2>/dev/null)
    fi

    run nvm cache clear
  fi

  # --- superseded gems -------------------------------------------------------------

  # `gem cleanup` keeps only the newest version of each gem, even when a lockfile
  # pins an older one, and has no way to exclude a version. So take its list of
  # what it would remove and leave out what's pinned.

  # name:version of every gem pinned by a Gemfile.lock under the given directories
  pinned_gems() {
    find "$@" \( -name .git -o -name node_modules \) -prune -o -type f -name Gemfile.lock -exec awk '
      bundler { print "bundler:" $1; bundler = 0 }
      /^BUNDLED WITH/ { bundler = 1 }
      /^    [^ ]+ \(/ { version = $2; gsub(/[()]/, "", version); sub(/-.*/, "", version); print $1 ":" version }
    ' {} + | sort -u
  }

  # name:version of every gem `gem cleanup` would remove from a ruby
  superseded_gems() {
    env RBENV_VERSION="$1" rbenv exec ruby -e '
      names = `gem cleanup --dry-run`.scan(/Would uninstall (\S+)/).flatten
      exit 1 unless $?.success?
      puts Gem::Specification.select { |s| names.include?(s.full_name) }.map { |s| "#{s.name}:#{s.version}" }
    ' | sort -u
  }

  # Removing a gem can free the ones it depended on, so repeat until nothing changes.
  clean_gems() {
    local ruby="$1" pinned="$2" superseded unpinned last="" gems g
    while true; do
      superseded=$(superseded_gems "$ruby") || { fail "ruby $ruby: couldn't list superseded gems"; return 1; }
      unpinned=$(comm -23 <(printf '%s\n' "$superseded") <(printf '%s\n' "$pinned"))
      [[ -z "$unpinned" || "$unpinned" == "$last" ]] && return 0
      last="$unpinned"
      gems=()
      while IFS= read -r g; do gems+=("$g"); done <<< "$unpinned"
      run env RBENV_VERSION="$ruby" rbenv exec gem uninstall --no-executables --abort-on-dependent "${gems[@]}" \
        || { fail "ruby $ruby: gem uninstall failed"; return 1; }
    done
  }

  # --- ruby versions (rbenv) ---------------------------------------------------------

  if command -v rbenv >/dev/null; then
    say "ruby versions"

    RUBY_KEEP=("$(rbenv global)")
    for spec in "${RUBY_SPECS[@]}"; do
      contains "$spec" "${RUBY_KEEP[@]}" || RUBY_KEEP+=("$spec")
    done
    note "keeping: ${RUBY_KEEP[*]:-none}"

    keep_ruby() {
      local installed="$1" k
      for k in "${RUBY_KEEP[@]}"; do
        # exact match, or the pin is a prefix like "3.3" matching "3.3.10"
        [[ "$installed" == "$k" || "$installed" == "$k".* ]] && return 0
      done
      return 1
    }

    if [[ ${#RUBY_SPECS[@]} -eq 0 ]]; then
      warn "no repo pins a ruby version — skipping ruby uninstalls"
    else
      while IFS= read -r v; do
        keep_ruby "$v" && continue
        run rbenv uninstall -f "$v"
        SUMMARY+=("ruby $v: uninstalled")
      done < <(rbenv versions --bare)
    fi

    # gems tools expect in every ruby (~/.rbenv/default-gems): backfills any
    # ruby that's missing them, e.g. if a native build failed during install
    if rbenv commands | grep -qx default-gems; then
      if (( TOOLCHAIN_OK )); then
        run rbenv default-gems || fail "ruby: default gems failed to install (rbenv default-gems)"
      else
        fail "ruby: default gems skipped (toolchain)"
      fi
    fi

    # closest thing to a store prune for ruby. The dotfiles repo isn't usually in
    # repos(), but its desktop scripts load their gems from its lockfile.
    if dotfiles=$(git -C "$HOME/.config/sh" rev-parse --show-toplevel) \
      && pinned=$(pinned_gems "$dotfiles" "${CHECKOUTS[@]}"); then
      for v in "${RUBY_KEEP[@]}"; do
        [[ "$v" == "system" ]] && continue
        rbenv versions --bare | grep -qx "$v" || continue
        clean_gems "$v" "$pinned"
      done
    else
      fail "couldn't read which gems are pinned — superseded gems left installed"
    fi
  fi

  # --- caches --------------------------------------------------------------------------

  if command -v pnpm >/dev/null; then
    say "pnpm store"
    run pnpm store prune
  fi

  # stopped containers, dangling images, unused networks, build cache.
  # Volumes and tagged images are deliberately untouched.
  if command -v docker >/dev/null; then
    say "docker"
    if docker info >/dev/null 2>&1; then
      run docker system prune --force
    else
      warn "docker daemon not running — skipped"
    fi
  fi

  # --- summary -------------------------------------------------------------------------

  say "summary"
  (( DRY_RUN )) && note "(dry run — nothing was changed)"
  for line in "${SUMMARY[@]}"; do
    note "$line"
  done
  # whole-volume free space, so anything else writing during the run counts too
  FREED_MB=$(( ($(disk_free_kb) - FREE_BEFORE) / 1024 ))
  if (( FREED_MB >= 0 )); then
    note "disk freed: $FREED_MB MB"
  else
    note "disk freed: none (free space fell $(( -FREED_MB )) MB during the run)"
  fi

  if (( ${#FAILURES[@]} )); then
    say "failures"
    for line in "${FAILURES[@]}"; do
      warn "$line"
    done
    exit 1
  fi
)
