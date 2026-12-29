#!/bin/sh
# Runs at container start, before the cell settles into its long-running
# command. Everything here is idempotent: it runs again on every start.
#
# This exists because the agents read their configuration from the cell's home
# — a directory on the machine, mounted over whatever the image put there, so
# the build cannot write it. The image ships the intent under /opt and this
# applies it at start instead.
set -eu

# --- the user this runs as ----------------------------------------------------
#
# A cell that names a user still starts its command as root: solitary maps that
# user onto the machine's and leaves the process itself root, so that a cell
# which hands out a session has something to hand it out with. Everything below
# writes into the home, which belongs to that user — as root it leaves files the
# user cannot read, and ~/.claude.json is one of them, so Claude Code loses its
# login and its history on every start.
#
# So hand the script to whoever owns the home and let it run again as them.
# setpriv rather than su because the home's owner is identified by uid here and
# the environment, HOME included, is already the right one. In a cell with no
# user of its own the home is root's and this does nothing.
if [ "$(id -u)" = 0 ]; then
	home_uid=$(stat -c %u "$HOME")
	if [ "$home_uid" != 0 ]; then
		exec setpriv --reuid "$home_uid" --regid "$(stat -c %g "$HOME")" \
			--clear-groups "$0" "$@"
	fi
fi

# --- MCP servers -------------------------------------------------------------
#
# Claude Code reads them from ~/.claude.json. Merged rather than written: the
# same file holds the login and the session history, and neither survives being
# overwritten.
claude_config="$HOME/.claude.json"
[ -f "$claude_config" ] || echo '{}' > "$claude_config"

tmp=$(mktemp)
if jq '.mcpServers.context7 = {
	"type": "http",
	"url": "https://mcp.context7.com/mcp"
}' "$claude_config" > "$tmp"; then
	mv "$tmp" "$claude_config"
else
	rm -f "$tmp"
	echo "cell-init: could not add the context7 MCP server for claude" >&2
fi

# --- the global context every agent reads ------------------------------------
#
# Claude Code looks for ~/.claude/CLAUDE.md and Codex for ~/.codex/AGENTS.md;
# both get the same note, out of the image, so a rebuild updates it. opencode
# needs no link of its own: with no ~/.config/opencode/AGENTS.md it reads
# Claude Code's. Only ever over our own symlink — a real file here was written
# by hand inside the cell and wins.
mkdir -p "$HOME/.claude" "$HOME/.codex"

for context in "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md"; do
	if [ ! -e "$context" ] || [ -L "$context" ]; then
		ln -sfn /opt/cell-instructions.md "$context"
	fi
done

# --- the Orca server's lock --------------------------------------------------
#
# orcad keeps a lock in its data root, which is in the home and so outlives the
# container. A new container is a new "machine" to it: it cannot tell whether
# the pid in the lock still runs and refuses to start (`orcad_instance_lock_
# holder_unverifiable`), leaving it to a person to clear. Nothing from an
# earlier container survives into this one, so a lock found here with no orcad
# running is stale; one with an orcad running is left alone.
orca_lock="$HOME/.config/orca/orcad.lock"
# /proc rather than pgrep, which is procps and not something the image installs.
if [ -e "$orca_lock" ]; then
	orcad_running=
	for cmdline in /proc/[0-9]*/cmdline; do
		if tr '\0' ' ' < "$cmdline" 2>/dev/null | grep -aqE '/orcad(-server)?\.js'; then
			orcad_running=1
			break
		fi
	done
	[ -n "$orcad_running" ] || rm -f "$orca_lock"
fi
