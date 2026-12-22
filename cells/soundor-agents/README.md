# soundor agents cell

A cell for [soundor](https://github.com/soundor/soundor): tmux, nvim, and
three coding agents — Claude Code, Codex and opencode — behind a Surfshark
tunnel and a firewall that refuses everything not named in `cell.yaml`. It is `web-agents` plus what soundor's JUCE runtime builds a
plugin with — cmake, ninja, Clang and lld, JUCE's Linux libraries and JUCE
itself — what its web runtime builds with — Emscripten and Rust's WebAssembly
target — and [a GPU](#the-gpu) to render with.

It is a copy of `web-agents` rather than a layer on top of it, like `kvm-agents`
is, so a change to one of the three is a change to make in the others too.

> [!IMPORTANT]
> **JUCE is not free software you can do anything with.** It is AGPLv3 or a
> commercial JUCE licence, and building this cell puts it in the image. Never
> publish the image, and never ship a plugin built here without meeting the
> licence you use JUCE under. Read [the licence](#the-licence) before the first
> `up`.

## Start

```bash
solitary secrets soundor-agents   # GH_TOKEN
solitary up soundor-agents
```

The VPN configuration holds a private key, so it is not in this directory. Put
yours at `cells/soundor-agents/vpn.conf` before the first start.

## Signing in

None of the agents ships credentials in the image. They keep them in
`/home/cell`, which is on the machine's disk and outlives the container, so this
is once per cell rather than once per start.

- **Claude Code** — run `claude` and follow the login.
- **Codex** — run `codex` and follow the login.
- **opencode** — run `opencode`, then `/connect`, and pick OpenCode Zen or
  OpenCode Go. It asks for an API key: open opencode.ai/auth on the host, copy
  the key from there and paste it in. It is kept in
  `~/.local/share/opencode/auth.json`.

## What comes from the host

The point of this cell is that it works the way your machine does, so the parts
that make it yours are pinned to the host's versions and copied from the host's
configuration:

| In the cell | Where it comes from |
| --- | --- |
| nvim + plugins, mason tools, treesitter parsers | `dm-balakin/nvim-config`, built at image build |
| orca-ide, latest | not pinned: each rebuild takes the newest release |
| tmux 3.8 | pinned, a release ahead of the host's 3.7c |
| catppuccin v2.3.2 | pinned, a release ahead of the host's v2.3.0 |
| Claude Code statusline and window-mark hooks | `statusline.sh`, `claude-settings.json` |
| Codex's and opencode's window marks | `codex-config.toml`, `opencode/plugins/agent-status.js` |

## Updating

Nothing in the cell updates itself. The container is started over from the image
every time the machine boots, so an update an agent downloads into it is gone by
the next boot — Claude Code's and opencode's auto-updaters are off, and gh's and
npm's version notices with them. Codex can still mention a newer release; the rebuild
is what brings it in. Update by rebuilding instead:

```sh
solitary up --rebuild soundor-agents
```

or `b` in `solitary dashboard`. That builds the `Containerfile` again without a
cache, so Claude Code, Codex, opencode, Orca and gh come in at their latest and everything
pinned stays where it is pinned. The home is kept; every session in the cell
ends.

## Orca

`orca-ide`, Orca's server-only build, is installed at `/opt/orca-server`, so
the agents in this cell can be driven from the Orca desktop app or phone: the
server keeps the projects, worktrees, terminals and agent sessions here, and a
client only shows them. It is the latest release as of the last rebuild. A
client refuses a server whose protocol it does not match and cannot update it,
so if the host cannot connect, update its Orca or rebuild the cell.
Nothing starts it at boot. `orca-server start` runs it in the background on
port 24517, `orca-server stop` and `orca-server restart` do what they say, and
`orca-server status` shows whether it is up and on which port, and
`orca-server pair` prints a pairing URL for another client without restarting
it. `start` is the same as running, in a tmux window of its own:

```sh
orca-ide serve --port 24517 --bind 0.0.0.0 --pairing-address 127.0.0.1
```

and paste the pairing URL `start` prints into *Settings → Remote Orca Servers → Add
server* on the host. Port 24517 is forwarded by `cell.yaml`, so the client dials
`127.0.0.1` on the host. The pairing URL is a credential for this cell; the
pairings live in the home and outlive a rebuild. `orca-server pair` makes another
without restarting the server (`--rotate` replaces an unused one), and `orca-ide pair devices` and `pair revoke`
take one away.

Orca's cloud sign-in (`orca auth login`, for its bots) is not reachable:
`orca.dev` is not in `network.allow`. A server-only install has no browser
panes either.

## Rust

Rust's latest stable is installed with rustup under `/opt/rustup`, with clippy
and rustfmt, and a rebuild brings in a newer one. `network.allow` names
`crates.io` and `rust-lang.org`, so cargo reaches the registry and rustup the
toolchain downloads — including the one a project's `rust-toolchain.toml` asks
for, which wins over stable. `CARGO_HOME` stays in the home (`~/.cargo`), so
the registry cache and anything from `cargo install` outlive a new container,
and `~/.cargo/bin` is on PATH, so what is installed there runs by name.

Rust's `wasm32-unknown-unknown` target is installed with it, since soundor's
web runtime compiles the plugin's Rust library to WebAssembly.

## Emscripten

Emscripten is at `/opt/emsdk`, with `emcc` on PATH, and it builds the
WebAssembly core of soundor's web runtime from the engine's C++. It is pinned
to what soundor pins — `engine/wasm/emscripten.json` in a soundor checkout names
the version and the emsdk commit, and the wasm build refuses any other `emcc` —
so to move it, copy both values into `EMSCRIPTEN_VERSION` and `EMSDK_COMMIT` in
the `Containerfile` and rebuild. emsdk's downloads come from
`storage.googleapis.com` and `github.com`, which `network.allow` already names.

## JUCE

JUCE 8.0.14 — the host's version — is cloned into `/opt/JUCE` at build. That is
one of the well-known paths soundor's JUCE runtime searches on Linux, so
`soundor doctor` finds it with no `jucePath` and no `JUCE_DIR`. soundor never
downloads JUCE itself because its license asks to be accepted; putting it in
this image is that acceptance. To move to another version, change
`JUCE_VERSION` in the `Containerfile` and rebuild.

### The licence

JUCE is **not** free to use however you like. It is dual-licensed:

- **AGPLv3** — anything you distribute that is built with JUCE has to be AGPLv3
  too, with its full source published.
- **JUCE's commercial licence** (Starter, Indie, Pro) — closed source is
  allowed, within the tier's terms; Starter is free up to a revenue limit.

The terms are at <https://juce.com/legal/juce-8-licence>, and they are the
authority, not this summary. Running `solitary up soundor-agents` builds JUCE
into the image, so **you are using JUCE under one of these from the first
build**. What that rules out here:

- **Do not publish the image.** No `podman push`, no saving it out and handing
  it over. It contains JUCE's source, and passing it on is redistributing JUCE.
  The image only ever lives on this cell's machine — keep it that way.
- **Do not ship a plugin built in this cell** — not a VST3, not a Standalone,
  not a test build sent to a friend — unless it meets the licence you chose:
  AGPLv3 source published, or a commercial JUCE licence that covers it. Nothing
  in the cell checks this; it is on you.
- **Sharing this directory is fine.** The `Containerfile` holds a `git clone`
  command, not JUCE. Whoever builds it downloads JUCE from JUCE's own repository
  and accepts the licence for themselves — so point them at this section.

The agents are told the same in `/opt/cell-instructions.md`: they build with
JUCE but do not package, publish or upload what it produces.

cmake defaults to ninja here (`CMAKE_GENERATOR=Ninja`), and to Clang and lld
(`CC=clang`, `CXX=clang++`, `LDFLAGS=-fuse-ld=lld`), since soundor names
neither a generator nor a compiler. `cc` and `c++` point at Clang too, so
`soundor doctor` reports the compiler that is actually used. A build directory
keeps the generator and compiler it was first configured with, so one made
under Makefiles or gcc has to be deleted rather than reused.

The cell is on Ubuntu 24.04 where the other two are on 26.04: soundor supports
noble and its engine is prebuilt on it, so a plugin built here links against
the same system it ships for. The LLVM tools are all version 18, noble's:
`clang`, `lld`, `clangd`, `clang-format` and `clang-tidy`, with cmake 3.28.
gcc stays installed because Clang uses its C++ standard library and glibc
headers, and it is there for anything that asks for `gcc` or `g++` by name.

A plugin builds, but nothing in the cell can play it: there is no audio device
and no display, so a Standalone has nothing to open. Build here; listen on the
host.

The machine is the same 4 CPUs and 6GiB as `web-agents`. A machine's memory is
a file on the host's `/dev/shm`, which holds 7.6GiB, so this cell does not fit
alongside either sibling: bring the other one down first.

## The browser

Playwright and its Chromium are in the image, in `/opt/ms-playwright` rather
than the home, so a fresh cell has a browser without downloading one. There is
no display: it runs headless, and it reaches only what `network.allow` names,
like everything else here.

All three agents are told it is there, along with the JUCE rules and the GPU.
`/opt/cell-instructions.md` is one note about what this cell is, linked in at
start as Claude Code's `~/.claude/CLAUDE.md` and Codex's `~/.codex/AGENTS.md`;
opencode reads Claude Code's, having no `~/.config/opencode/AGENTS.md` of its
own. Replace either with a real file inside the cell and that file wins.

The note is only what this cell adds. How a cell works in general — that the
home is what survives a restart, that a refused name fails to resolve, the
inbox, publishing with `artifact` — comes from solitary itself: `up` installs
its in-cell skills for the three agents `cell.yaml` names under `agents:`.

## The GPU

The machine renders on the host's GPU without taking it from the host.
`gpu: true` gives it a virtual GPU, and the host runs what the cell sends it —
OpenGL through virgl, Vulkan through Venus — on a real card. Which card is the
host's choice, not this cell's: solitary picks the discrete one (here, the RTX
4050), and `gpu:` in `config.yaml` overrides it. `solitary doctor` says which.
The container gets the machine's `/dev/dri/renderD128`, and Mesa's drivers in
the image talk to it. Rendering is all of it: CUDA and NVENC do not cross a
virtual GPU.

To see which device something got:

```sh
eglinfo -B -p surfaceless | grep renderer   # virgl (NVIDIA GeForce RTX 4050 …)
vulkaninfo --summary | grep deviceName      # Virtio-GPU Venus (NVIDIA …) first
```

Venus lists the host's Intel GPU and llvmpipe as well, so a Vulkan app that
picks its own device can end up on either. `llvmpipe` from `eglinfo` means the
drivers or the node are missing and everything is on the CPU.

A host that cannot give a GPU — none, or a qemu without Venus — starts the
cell anyway and says so, and everything renders on llvmpipe. So does a machine
started with `limactl start` directly: the qemu arguments are passed by
solitary at every start rather than kept anywhere. This needs a solitary with
`gpu:` (0.15.0 or later).

## The firewall

The cell only resolves and reaches the names in `cell.yaml`, so an agent's web
fetch of an arbitrary URL fails, and it fails as a DNS error rather than a
timeout. Add the domain to `network.allow` if you want it, remembering that
everything in that list is reachable by every agent here. The list is a machine
setting, so it applies at the next boot rather than at a
rebuild: `solitary down soundor-agents && solitary up soundor-agents`.
