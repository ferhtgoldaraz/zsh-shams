# zsh-shams 🎭

[![Zsh Shams](https://github.com/ferhtgoldaraz/zsh-shams/actions/workflows/test.yml/badge.svg)](https://github.com/ferhtgoldaraz/zsh-shams/actions/workflows/test.yml)
[![License: Unlicense](https://img.shields.io/badge/license-Unlicense-blue.svg)](http://unlicense.org/)

Smart, context-aware command substitutes for Zsh. Get the beauty of modern CLI tools without breaking your scripts or your terminal's muscle memory.

## 🛑 The Problem

We all love modern Rust-based CLI tools like `eza` and `bat`. The common practice is to alias standard commands in your `.zshrc`:

```zsh
alias ls="eza --icons"
alias cat="bat"
```

But this is dangerous. The moment you run `ls | grep foo`, use command substitution like `$(ls)`, or run a shell script that relies on standard POSIX output, your aliases inject color codes and formatted text, breaking everything silently.

## 🛡️ The Solution:

`zsh-shams` uses a custom check (`$zsh_eval_context`) to detect *how* a command was invoked in real-time.

* **Human at the prompt:** If you type `ls` directly into your interactive terminal, it gives you the `eza` output.
* **Machine context:** If the command is executed inside a pipe `|`, a subshell `()`, a command substitution `$()`, an `eval`, or a shell script, the Guardian intercepts it and falls back to the native, unformatted GNU/BSD command.

## 📦 Features & Supported Shams

The module only shams a command when it's replacement is found.

| Standard Command | Modern Substitute |
| :--- | :--- |
| `ls` | [`eza`](https://github.com/eza-community/eza) |
| `cat` | [`bat`](https://github.com/sharkdp/bat) |
| `df` | [`duf`](https://github.com/muesli/duf) |
| `find` | [`bfs`](https://github.com/tavianator/bfs) |

*Note: Tools like `dust` or `procs` are deliberately excluded as they do not maintain strict flag compatibility with `du` and `ps`.*

## 🚀 Installation

### Using [Zimfw](https://zimfw.sh/) (Recommended)
Add this line to your `~/.zimrc`:

```zsh
zmodule ferhtgoldaraz/zsh-shams
```

Then run `zimfw install`.

### Using [Zinit](https://github.com/zdharma-continuum/zinit)
Add this to your `.zshrc`:

```zsh
zinit light ferhtgoldaraz/zsh-shams
```

### Using [Oh My Zsh](https://ohmyz.sh/)
Clone the repository into your custom plugins directory:

```bash
git clone https://github.com/ferhtgoldaraz/zsh-shams.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-shams
```

Then add `zsh-shams` to your plugins array in `~/.zshrc`.

## 🧪 Testing

```bash
zsh ./test_shams.zsh
```

## ⚖️ License

This project is dedicated to the public domain under [The Unlicense](LICENSE).