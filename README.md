# init.fish 🐟

Universal Fish Shell Installer - Install Fish with a single command, with optional
extras including [Fisher](https://github.com/jorgebucaran/fisher), [Tide](https://github.com/IlanCosman/tide) and [fzf](https://github.com/junegunn/fzf).

## Usage

```sh
curl -fsSL init.fish | sh
```


## Features

- **Fish Shell** - Platform-aware installation using native package manager
- **Fisher** - Plugin manager for Fish
- **Tide** - The ultimate Fish prompt
- **fzf** - Fuzzy finder w/ Fish integration


## Supported Platforms / Package Managers

### macOS
- **Homebrew**: brew
- **MacPorts**: port

### Linux

- **Debian/Ubuntu**: apt
- **Fedora/RHEL/CentOS**: dnf/yum
- **Arch Linux**: pacman
- **Alpine**: apk
- **openSUSE**: zypper



## Command-Line Options

### Non-Interactive Mode (`-y`)

Use `-y`/`--yes` for automated installations:

```sh
curl -fsSL init.fish | sh -s -- -y
```


### Help (`--help`)

View all available options:

```sh
curl -fsSL init.fish | sh -s -- --help
```
