#!/usr/bin/env zsh
set -e
source "${0:A:h:h}/zshrc"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
HISTFILE="$tmp/history"
printf 'remove\nkeep\n' > "$HISTFILE"
zsh-clean-histfile -f remove > "$tmp/warning-output" 2> "$tmp/warning-error"
[[ $(<"$tmp/warning-error") == *'Close other zsh shells'* && $(<"$tmp/warning-error") == *'stop concurrent writers'* ]] || {
  print -u2 'missing concurrent writer warning'; exit 1
}
printf 'remove\n' > "$tmp/warning-expected"
cmp "$tmp/warning-output" "$tmp/warning-expected" || { print -u2 'warning changed stdout'; exit 1; }
mkdir "$tmp/no-acl-tools"
ln -s "$(command -v perl)" "$tmp/no-acl-tools/perl"
printf 'keep\nremove\n' > "$HISTFILE"
chmod 640 "$HISTFILE"
if ! PATH="$tmp/no-acl-tools" zsh-clean-histfile -f remove > "$tmp/output" 2>/dev/null; then
  print -u2 'cleanup failed without ACL tools'; exit 1
fi
printf 'keep\n' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected"
printf 'keep\nremove\n' > "$tmp/expected"
cmp "$HISTFILE.bak" "$tmp/expected"
[[ $(stat -c %a "$HISTFILE") == 600 && $(stat -c %a "$HISTFILE.bak") == 600 ]] || {
  print -u2 'owner-only permissions'; exit 1
}
chmod 400 "$HISTFILE"
PATH="$tmp/no-acl-tools" zsh-clean-histfile -f absent > /dev/null
[[ $(stat -c %a "$HISTFILE") == 400 && $(stat -c %a "$HISTFILE.bak") == 400 ]] || {
  print -u2 'restrictive owner permissions'; exit 1
}
chmod 600 "$HISTFILE" "$HISTFILE.bak"
if (( $+commands[setfacl] && $+commands[getfacl] )); then
  mkdir "$tmp/acl"
  if setfacl -m 'd:u:12345:r--' "$tmp/acl" 2>/dev/null; then
    HISTFILE="$tmp/acl/history"
    printf 'secret\n' > "$HISTFILE"
    setfacl -b "$HISTFILE"
    chmod 640 "$HISTFILE"
    zsh-clean-histfile -f absent > /dev/null
    [[ $(stat -c %a "$HISTFILE") == 600 && $(stat -c %a "$HISTFILE.bak") == 600 ]] || {
      print -u2 'inherited ACL grants access'; exit 1
    }
  fi
  HISTFILE="$tmp/history"
fi
printf 'keep this\nremove both words\nremove one\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
output=$(zsh-clean-histfile remove both)
[[ "$output" == 'remove both words' ]]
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
printf ': 1:0;remove both words\n' > "$tmp/expected"
cmp "$tmp/output" "$tmp/expected" || { print -u2 'preview selection'; exit 1; }
cmp "$HISTFILE" "$tmp/original"
cmp "$HISTFILE.bak" "$tmp/sentinel"
zsh-clean-histfile -f remove both > "$tmp/output"
cmp "$tmp/output" "$tmp/expected"
cmp "$HISTFILE.bak" "$tmp/original"
printf ': 2:0;remove one\n' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected"

printf 'match.\\\nsecond target\nkeep\\\ncontinued\none\\\\\ntwo\\\\\\\\\nthree\\\\\\\\\\\\\nend\n' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
zsh-clean-histfile -f 'match\.' target > "$tmp/output"
printf 'match.\\\nsecond target\n' > "$tmp/expected"
cmp "$tmp/output" "$tmp/expected" || { print -u2 'multiline selection'; exit 1; }
printf 'keep\\\ncontinued\none\\\\\ntwo\\\\\\\\\nthree\\\\\\\\\\\\\nend\n' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected"
cmp "$HISTFILE.bak" "$tmp/original"

printf '%s\n' 'one\' 'one continuation' 'two\\' 'three\\\' 'three continuation' > "$HISTFILE"
cp "$HISTFILE" "$tmp/original"
zsh-clean-histfile one continuation > "$tmp/output"
printf '%s\n' 'one\' 'one continuation' > "$tmp/expected"
cmp "$tmp/output" "$tmp/expected" || { print -u2 'one-backslash boundary'; exit 1; }
zsh-clean-histfile -f three continuation > "$tmp/output"
printf '%s\n' 'three\\\' 'three continuation' > "$tmp/expected"
cmp "$tmp/output" "$tmp/expected" || { print -u2 'three-backslash boundary'; exit 1; }
printf '%s\n' 'one\' 'one continuation' 'two\\' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected" || { print -u2 'adjacent record boundaries'; exit 1; }
cmp "$HISTFILE.bak" "$tmp/original"

printf 'last line without newline' > "$HISTFILE"
zsh-clean-histfile -f absent > "$tmp/output"
[[ ! -s "$tmp/output" ]]
printf 'last line without newline' > "$tmp/expected"
cmp "$HISTFILE" "$tmp/expected"
cmp "$HISTFILE.bak" "$tmp/expected"
: > "$HISTFILE"
zsh-clean-histfile -f absent > "$tmp/output"
[[ ! -s "$tmp/output" && ! -s "$HISTFILE" && ! -s "$HISTFILE.bak" ]]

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
zsh-clean-histfile -f absent > /dev/null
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
if zsh-clean-histfile -f >/dev/null 2>&1; then exit 1; fi
if zsh-clean-histfile -f '[' >/dev/null 2>&1; then exit 1; fi
cmp "$HISTFILE" "$tmp/expected"
