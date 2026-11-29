# Sourced by `rbenv install` (ruby-build): once a Ruby builds, install the
# default gems into it. A failed gem must not fail the install itself —
# rbenv-install runs under `set -e` and still has to rehash — so it only warns.
default_gems_after_install() {
  [ "$STATUS" = 0 ] || return 0
  rbenv-default-gems "$VERSION_NAME" ||
    echo "rbenv default-gems: some gems failed to install — retry with: rbenv default-gems $VERSION_NAME" >&2
}

after_install default_gems_after_install
