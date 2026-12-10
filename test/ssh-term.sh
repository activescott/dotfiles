#!/bin/sh
# Checks the ssh function in .shrc: TERM=xterm-ghostty is sent as xterm-256color,
# other TERM values pass through, arguments arrive intact, and the caller's TERM is kept.

repo=$(cd "$(dirname "$0")/.." && pwd)
shrc="$repo/.shrc"
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT INT TERM

mkdir "$tmp/bin" "$tmp/home"
cat > "$tmp/bin/ssh" <<'EOF'
#!/bin/sh
echo "TERM=$TERM"
for arg in "$@"; do echo "$arg"; done
EOF
chmod +x "$tmp/bin/ssh"

fails=0

# run_shell SHELL TERM: source .shrc, set TERM after sourcing so the
# terminfo fallback at the top of .shrc does not affect the result, then
# call ssh with one argument containing a space and print the caller's TERM.
run_shell() {
	PATH="$tmp/bin:$PATH" HOME="$tmp/home" "$1" -c '. "$1" >/dev/null; export TERM=$2; ssh host "a b"; echo "SHELL_TERM=$TERM"' sh "$shrc" "$2"
}

check() {
	# $1 label, $2 shell, $3 caller TERM, $4 TERM expected at ssh
	got=$(run_shell "$2" "$3" 2>&1)
	want=$(printf 'TERM=%s\nhost\na b\nSHELL_TERM=%s' "$4" "$3")
	if [ "$got" = "$want" ]; then
		echo "ok   $2: $1"
	else
		echo "FAIL $2: $1"
		printf '%s\n' "$got" | sed 's/^/     /'
		fails=$((fails + 1))
	fi
}

for shell_name in bash zsh; do
	if ! command -v "$shell_name" >/dev/null 2>&1; then
		echo "skip $shell_name: not installed"
		continue
	fi
	check "ghostty becomes xterm-256color" "$shell_name" xterm-ghostty xterm-256color
	check "xterm-256color passes through" "$shell_name" xterm-256color xterm-256color
	check "tmux-256color passes through" "$shell_name" tmux-256color tmux-256color
done

if [ "$fails" -ne 0 ]; then
	echo "$fails check(s) failed"
	exit 1
fi
echo "all checks passed"
