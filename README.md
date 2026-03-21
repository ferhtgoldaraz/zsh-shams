# zsh-shims

[![Zsh Shim Tests](https://github.com/ferhtgoldaraz/zsh-shims/actions/workflows/test.yml/badge.svg)](https://github.com/ferhtgoldaraz/zsh-shims/actions/workflows/test.yml)
[![License: Unlicense](https://img.shields.io/badge/license-Unlicense-blue.svg)](http://unlicense.org/)

Smart, context-aware command substitutes for Zsh. Get the beauty of modern CLI tools without breaking your scripts or your terminal's muscle memory.

The module is intentionally opinionated: if a shim is enabled for a command, it wants to own that command name in interactive use. The configuration knobs exist to opt out per command, not to make every alias automatically portable to every backend.

## 🛑 The Problem

We all love modern Rust-based CLI tools like `eza` and `bat`. The common practice is to alias standard commands in your `.zshrc`:

```zsh
alias ls="eza --icons"
alias cat="bat"
```

But this is dangerous. The moment you run `ls | grep foo`, use command substitution like `$(ls)`, or run a shell script that relies on standard POSIX output, your aliases inject color codes and formatted text, breaking everything silently.

## 🛡️ The Solution:

`zsh-shims` uses a custom check (`$zsh_eval_context`) to detect *how* a command was invoked in real-time.

* **Human at the prompt:** If you type `ls` directly into your interactive terminal, it gives you the `eza` output.
* **Machine context:** If the command is executed inside a pipe `|`, a subshell `()`, a command substitution `$()`, an `eval`, or a shell script, the Guardian intercepts it and falls back to the native, unformatted GNU/BSD command.

## 📦 Features & Supported Shams

The module only shams a command when its replacement is found.

| Standard Command | Modern Substitute |
| :--- | :--- |
| `ls` | [`eza`](https://github.com/eza-community/eza) |
| `cat` | [`bat`](https://github.com/sharkdp/bat) |
| `df` | [`duf`](https://github.com/muesli/duf) |
| `find` | [`bfs`](https://github.com/tavianator/bfs) |

Shims are installed only when all of these are true:

- the shell is interactive
- the backend command exists
- the command is not listed in `ZSH_SHIMS_DISABLE`
- if the command is listed in `ZSH_SHIMS_PRESERVE_ALIASES`, there is no existing alias to preserve

When a shim installs, the module removes an existing same-name alias so zsh can reach the function. This is intentional: if `ls` stays an alias, a same-name `ls` function is not a reliable override.

If a backend is missing, or the shell is non-interactive, or the command is disabled, the original command resolution is left alone.

## Configuration

`zsh-shims` supports two configuration styles:

- `zstyle`, which is the more idiomatic option for zsh modules
- environment variables, which are convenient for one-off shells, CI, and simple configs

Both sources are combined. If a command appears in either source, it is treated as configured.

The preferred names are:

- `zstyle ':zsh-shims' ...`
- `ZSH_SHIMS_DISABLE`
- `ZSH_SHIMS_PRESERVE_ALIASES`

Configuration is read when the module is sourced. If you change `zstyle` values or environment variables later, reload the module to apply the new behavior.

The supported command names for configuration are currently `ls`, `cat`, `df`, and `find`.

### Disable specific shims

Use `disable` to prevent a shim from being installed at all.

With `zstyle`:

```zsh
zstyle ':zsh-shims' disable ls find
```

With environment variables:

```zsh
export ZSH_SHIMS_DISABLE="ls find"
```

### Preserve existing aliases for specific commands

Use `preserve-aliases` when you want to keep your own alias for a specific command but still allow other shims to install.

If the command is listed here and an alias already exists, the shim is not installed for that command. If no alias exists, the shim still installs normally.

With `zstyle`:

```zsh
zstyle ':zsh-shims' preserve-aliases ls
```

With environment variables:

```zsh
export ZSH_SHIMS_PRESERVE_ALIASES="ls"
```

### Why not reuse alias arguments automatically?

Blindly translating alias text into backend defaults is not reliable. Aliases can contain:

- flags that are not actually compatible
- shell syntax such as pipes or functions
- semantics that are already the backend default
- behavior that only makes sense for the original command

If compatibility mappings are ever added, they should be curated command by command rather than inferred from arbitrary alias text.

*Note: Tools like `dust` or `procs` are deliberately excluded as they do not maintain strict flag compatibility with `du` and `ps`.*

## 🚀 Installation

### Using [Zimfw](https://zimfw.sh/) (Recommended)
Add this line to your `~/.zimrc`:

```zsh
zmodule ferhtgoldaraz/zsh-shims
```

Then run `zimfw install`.

### Using [Zinit](https://github.com/zdharma-continuum/zinit)
Add this to your `.zshrc`:

```zsh
zinit light ferhtgoldaraz/zsh-shims
```

### Using [Oh My Zsh](https://ohmyz.sh/)
Clone the repository into your custom plugins directory:

```bash
git clone https://github.com/ferhtgoldaraz/zsh-shims.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-shims
```

Then add `zsh-shims` to your plugins array in `~/.zshrc`.

## 🧪 Testing

```bash
zsh ./test_shims.zsh
```

The test suite verifies both sides of the contract:

- shims are installed only in interactive shells when their backends exist
- missing backends leave the original command resolution alone
- disabled shims leave existing aliases and command resolution alone
- preserve-aliases leaves existing aliases intact without disabling other shims
- both `zstyle` and environment variable configuration paths are covered for all supported shims
- interactive prompt calls use the enhanced tool
- scripts, pipes, redirections, `eval`, `source`, and nested functions fall back to the original command

The test script is location-independent within the repository and keeps its scratch files under a repo-local `.test-work/` directory.

Non-interactive guard proofs also run in fresh `zsh -dfc` child shells so alias, function, and option state from the harness process does not leak into the cases under test.

Interactive proof cases use the `script` command to run a real pseudo-terminal session.

If you want skipped cases to fail the run, set `ZSH_SHIMS_FAIL_ON_SKIP=1`.

CI runs in phases within the same workflow job:

- fallback mode without backend fixtures
- enabled-shim mode with backend fixtures that verify actual dispatch to `eza`, `bat`, `duf`, and `bfs`

That sequential flow makes it possible to verify both behaviors on the same runner state:

- no shim installed when the backend is absent
- shim installed when the backend is available
- alias/config behavior under both conditions

## ⚖️ License

This project is dedicated to the public domain under [The Unlicense](LICENSE).