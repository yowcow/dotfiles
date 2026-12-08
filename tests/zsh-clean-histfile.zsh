#!/usr/bin/env zsh
set -e
# Load only the function, not the whole personal zshrc and its side effects.
eval "$(awk '/^function zsh-clean-histfile\(\) \{$/ { p = 1 } p { print } p && /^PERL$/ { getline; print; exit }' "${0:A:h:h}/zshrc")"
(( $+functions[zsh-clean-histfile] )) || { print -u2 'function not loaded'; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
HISTFILE="$tmp/history"
printf 'remove\nkeep\n' > "$HISTFILE"
zsh-clean-histfile -f remove > "$tmp/warning-output" 2> "$tmp/warning-error"
[[ $(<"$tmp/warning-error") == *'Close other zsh shells'* && $(<"$tmp/warning-error") == *'stop concurrent writers'* ]] || {
  print -u2 'missing concurrent writer warning'; exit 1
}
[[ $(<"$tmp/warning-error") == *"$HISTFILE.bak"*'replaces it'* && $(<"$tmp/warning-error") == *'start a new shell'* ]] || {
  print -u2 'missing post-removal notes'; exit 1
}
printf 'remove\n' > "$tmp/warning-expected"
cmp "$tmp/warning-output" "$tmp/warning-expected" || { print -u2 'warning changed stdout'; exit 1; }
mkdir "$tmp/perl-only"
ln -s "$(command -v perl)" "$tmp/perl-only/perl"
printf 'keep\nremove\n' > "$HISTFILE"
chmod 640 "$HISTFILE"
if ! PATH="$tmp/perl-only" zsh-clean-histfile -f remove > "$tmp/output" 2>/dev/null; then
  print -u2 'cleanup failed with only perl on PATH'; exit 1
fi
printf 'keep\n' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected"
printf 'keep\nremove\n' > "$tmp/expected"
cmp "$HISTFILE.bak" "$tmp/expected"
[[ $(stat -c %a "$HISTFILE") == 600 && $(stat -c %a "$HISTFILE.bak") == 600 ]] || {
  print -u2 'owner-only permissions'; exit 1
}
printf 'keep\nremove\n' > "$HISTFILE"
chmod 400 "$HISTFILE"
PATH="$tmp/perl-only" zsh-clean-histfile -f remove > /dev/null
[[ $(stat -c %a "$HISTFILE") == 400 && $(stat -c %a "$HISTFILE.bak") == 400 ]] || {
  print -u2 'restrictive owner permissions'; exit 1
}
chmod 600 "$HISTFILE" "$HISTFILE.bak"
if (( $+commands[setfacl] && $+commands[getfacl] )); then
  mkdir "$tmp/acl"
  if setfacl -m 'd:u:12345:r--' "$tmp/acl" 2>/dev/null; then
    HISTFILE="$tmp/acl/history"
    printf 'secret\nkeep\n' > "$HISTFILE"
    setfacl -b "$HISTFILE"
    chmod 640 "$HISTFILE"
    zsh-clean-histfile -f secret > /dev/null
    [[ $(stat -c %a "$HISTFILE") == 600 && $(stat -c %a "$HISTFILE.bak") == 600 ]] || {
      print -u2 'inherited ACL grants access'; exit 1
    }
  fi
  HISTFILE="$tmp/history"
fi
printf 'keep this\nremove both words\nremove one\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
output=$(zsh-clean-histfile remove both)
[[ "$output" == 'remove both words' ]] || { print -u2 'preview output'; exit 1; }
cmp "$HISTFILE" "$tmp/original"
zsh-clean-histfile -f remove both >/dev/null
cmp "$HISTFILE.bak" "$tmp/original"
printf 'keep this\nremove one\n' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected"

# Selection spans complete records, including extended history and continuations.
printf ': 1:0;remove both words\n: 2:0;remove one\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
printf 'sentinel\n' > "$HISTFILE.bak"
cp "$HISTFILE.bak" "$tmp/sentinel"
zsh-clean-histfile remove both > "$tmp/output"
printf 'remove both words\n' > "$tmp/expected"
cmp "$tmp/output" "$tmp/expected" || { print -u2 'preview selection'; exit 1; }
cmp "$HISTFILE" "$tmp/original"
cmp "$HISTFILE.bak" "$tmp/sentinel"
zsh-clean-histfile -f remove both > "$tmp/output"
cmp "$tmp/output" "$tmp/expected"
cmp "$HISTFILE.bak" "$tmp/original"
printf ': 2:0;remove one\n' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected"

# Anchors match the command, not zsh's `: ts:dur;` prefix; kept entries stay byte-identical.
printf ': 1700000000:0;git push origin main\ngit push x\n: 1700000000:0;echo keep\\\ngit push inside\necho keep2\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
zsh-clean-histfile '^: 1700000000' > "$tmp/output"
[[ ! -s "$tmp/output" ]] || { print -u2 'timestamp prefix matched'; exit 1; }
zsh-clean-histfile -f '^git push' > "$tmp/output"
printf 'git push origin main\ngit push x\n' > "$tmp/expected"
cmp "$tmp/output" "$tmp/expected" || { print -u2 'anchored selection'; exit 1; }
printf ': 1700000000:0;echo keep\\\ngit push inside\necho keep2\n' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected" || { print -u2 'anchored removal'; exit 1; }
cmp "$HISTFILE.bak" "$tmp/original"

# Fixtures written and read back by zsh itself, so entry boundaries and metafied bytes follow its format.
function zsh_write_history() {
  rm -f "$1"
  zsh -f -i -c 'HISTFILE=$1 HISTSIZE=100 SAVEHIST=100; shift; for e in "$@"; do print -rs -- "$e"; done; fc -W' _ "$@" < /dev/null
}
function zsh_read_history() {
  zsh -f -i -c 'HISTFILE=$1 HISTSIZE=100; fc -R; fc -ln 1' _ "$1" < /dev/null
}
zsh_write_history "$HISTFILE" 'echo いい' $'echo four\\\\\nfive' 'echo two\' $'match.\\\nsecond target' 'keep'
cp "$HISTFILE" "$tmp/original"
zsh-clean-histfile 'いい' > "$tmp/output"
printf 'echo いい\n' > "$tmp/expected"
cmp "$tmp/output" "$tmp/expected" || { print -u2 'non-ASCII selection'; exit 1; }
[[ $(zsh-clean-histfile five | wc -l) == 2 ]] || { print -u2 'even-backslash continuation'; exit 1; }
zsh-clean-histfile -f 'match\.' target > /dev/null
zsh-clean-histfile -f 'いい' > /dev/null
zsh-clean-histfile -f five > /dev/null
zsh_write_history "$tmp/expected" 'echo two\' 'keep'
[[ "$(zsh_read_history "$HISTFILE")" == "$(zsh_read_history "$tmp/expected")" ]] || {
  print -u2 'zsh-format removal'; exit 1
}

# A run that removes nothing leaves history and backup untouched.
printf 'sentinel\n' > "$HISTFILE.bak"
cp "$HISTFILE.bak" "$tmp/sentinel"
printf 'last line without newline' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
zsh-clean-histfile -f absent > "$tmp/output" 2> "$tmp/error"
[[ ! -s "$tmp/output" ]] || { print -u2 'no-match output not empty'; exit 1; }
[[ $(<"$tmp/error") != *'start a new shell'* ]] || { print -u2 'no-match printed removal notes'; exit 1; }
cmp "$HISTFILE" "$tmp/original" || { print -u2 'no-match changed history'; exit 1; }
cmp "$HISTFILE.bak" "$tmp/sentinel" || { print -u2 'no-match replaced backup'; exit 1; }
: > "$HISTFILE"
zsh-clean-histfile -f absent > "$tmp/output"
[[ ! -s "$tmp/output" && ! -s "$HISTFILE" ]] || { print -u2 'empty history handling'; exit 1; }
cmp "$HISTFILE.bak" "$tmp/sentinel" || { print -u2 'empty history replaced backup'; exit 1; }

# Patterns do not see the newline that ends each entry.
printf 'echo token\necho token-x\n' > "$HISTFILE"
[[ $(zsh-clean-histfile token '[^[:alnum:] ]') == 'echo token-x' ]] || { print -u2 'trailing newline matched'; exit 1; }

# A preview cut short by a closed pipe stays quiet.
for i in {1..20000}; do print "secret $i"; done > "$HISTFILE"
zsh-clean-histfile secret 2> "$tmp/error" | head -1 > /dev/null
[[ ! -s "$tmp/error" ]] || { print -u2 'preview reported a closed pipe'; exit 1; }

function unchanged_failure() {
  local label=$1; shift
  if zsh-clean-histfile -f "$@" > "$tmp/output" 2>/dev/null; then
    print -u2 "unexpected success: $label"; exit 1
  fi
  cmp "$HISTFILE" "$tmp/original" || { print -u2 "history changed: $label"; exit 1; }
  cmp "$HISTFILE.bak" "$tmp/sentinel" || { print -u2 "backup changed: $label"; exit 1; }
}
printf 'ordinary\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
printf 'sentinel\n' > "$HISTFILE.bak"
cp "$HISTFILE.bak" "$tmp/sentinel"
unchanged_failure 'no patterns'
unchanged_failure 'empty pattern' ''
unchanged_failure 'invalid regex' '['
printf 'dangling\\\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
unchanged_failure 'dangling continuation' dangling
printf 'dangling\\' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
unchanged_failure 'unterminated backslash' dangling
printf 'ordinary\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
rm "$HISTFILE.bak"
ln -s "$tmp/sentinel" "$HISTFILE.bak"
unchanged_failure 'backup symlink' ordinary
rm "$HISTFILE.bak"
printf 'ordinary\n' > "$tmp/target"
cp "$tmp/target" "$tmp/original"
HISTFILE="$tmp/linked"
ln -s "$tmp/target" "$HISTFILE"
if zsh-clean-histfile -f ordinary > /dev/null 2>&1; then print -u2 'symlinked history accepted'; exit 1; fi
[[ -L "$HISTFILE" && ! -e "$HISTFILE.bak" ]] || { print -u2 'symlinked history changed'; exit 1; }
cmp "$tmp/target" "$tmp/original"
HISTFILE="$tmp/history"
printf 'ordinary\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
ln "$HISTFILE" "$HISTFILE.bak"
if zsh-clean-histfile -f ordinary > /dev/null 2>&1; then print -u2 'backup hard link accepted'; exit 1; fi
cmp "$HISTFILE" "$tmp/original"
cmp "$HISTFILE.bak" "$tmp/original"
rm "$HISTFILE.bak"
mkdir "$HISTFILE.bak"
if zsh-clean-histfile -f ordinary > /dev/null 2>&1; then print -u2 'backup directory accepted'; exit 1; fi
cmp "$HISTFILE" "$tmp/original"
rmdir "$HISTFILE.bak"
printf 'sentinel\n' > "$HISTFILE.bak"
if [[ -e /dev/full ]]; then
  if zsh-clean-histfile -f ordinary > /dev/full 2>/dev/null; then print -u2 'output failure ignored'; exit 1; fi
  cmp "$HISTFILE" "$tmp/original"
  cmp "$HISTFILE.bak" "$tmp/sentinel"
fi
mv "$HISTFILE" "$tmp/saved"
if zsh-clean-histfile -f ordinary > /dev/null 2>&1; then print -u2 'missing history accepted'; exit 1; fi
cmp "$HISTFILE.bak" "$tmp/sentinel"
mkdir "$HISTFILE"
if zsh-clean-histfile -f ordinary > /dev/null 2>&1; then print -u2 'directory history accepted'; exit 1; fi
cmp "$HISTFILE.bak" "$tmp/sentinel"
rmdir "$HISTFILE"
mv "$tmp/saved" "$HISTFILE"
chmod 640 "$HISTFILE"
print -s -- 'history-memory-sentinel'
fc -ln -10 > "$tmp/memory"
zsh-clean-histfile absent > /dev/null
fc -ln -10 > "$tmp/memory-after"
cmp "$tmp/memory" "$tmp/memory-after" || { print -u2 'preview changed memory'; exit 1; }
zsh-clean-histfile -f ordinary > /dev/null
fc -ln -10 > "$tmp/memory-after"
cmp "$tmp/memory" "$tmp/memory-after" || { print -u2 'apply changed memory'; exit 1; }
[[ $(stat -c %a "$HISTFILE") == 600 ]] || { print -u2 'history not owner-only'; exit 1; }
printf 'secret\n' > "$HISTFILE"
chmod 600 "$HISTFILE"
printf 'old backup\n' > "$HISTFILE.bak"
chmod 666 "$HISTFILE.bak"
zsh-clean-histfile -f secret > "$tmp/output"
[[ $(stat -c %a "$HISTFILE.bak") == 600 ]] || { print -u2 'backup permissions'; exit 1; }
printf 'first\\\nsecond target\nkeep\n' > "$HISTFILE"
zsh-clean-histfile -f first target >/dev/null
printf 'keep\n' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected"
printf 'first\\\nsecond target\nkeep\n' > "$tmp/original"
cmp "$HISTFILE.bak" "$tmp/original"
# A preview cut short by a closed pipe removes nothing and leaves no temporary copies.
for i in {1..20000}; do print "secret $i"; done > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
zsh-clean-histfile -f secret 2>/dev/null | head -1 > /dev/null
cmp "$HISTFILE" "$tmp/original" || { print -u2 'interrupted run changed history'; exit 1; }
[[ -z $(print -l "$tmp"/.zsh-clean-*(N)) ]] || { print -u2 'temporary history left behind'; exit 1; }
printf 'keep\n' > "$HISTFILE"
if zsh-clean-histfile -f >/dev/null 2>&1; then print -u2 'missing pattern accepted'; exit 1; fi
if zsh-clean-histfile -f '[' >/dev/null 2>&1; then print -u2 'invalid regex accepted'; exit 1; fi
cmp "$HISTFILE" "$tmp/expected"
