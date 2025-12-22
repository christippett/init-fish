# init.fish 🐟

Universal Fish Shell Installer - One command to install Fish shell with optional enhancements.

## Quick Start

```bash
source "$(curl -fsSL https://init.fish)"
```

**Or run locally:**

```bash
bash install.sh
```

## What Gets Installed

### Core (Always Installed)
- **Fish Shell** - The friendly interactive shell
- Smart OS and architecture detection
- Automatic package manager selection
- Fish config directory setup

### Optional Extras (Interactive Selection)
After the core installation, you'll be presented with an interactive menu to choose:

- **Fisher** - Plugin manager for Fish (default: selected)
- **Tide** - Beautiful and fast prompt (default: selected)
- **fzf** - Fuzzy finder with Fish integration (default: selected)

You can toggle individual selections, select all, select none, or skip extras entirely.

## Supported Platforms

### macOS
- Requires Homebrew
- Supports Intel and Apple Silicon

### Linux
- **Debian/Ubuntu**: apt
- **Fedora/RHEL/CentOS**: dnf/yum
- **Arch Linux**: pacman
- **Alpine**: apk
- **openSUSE**: zypper

## Manual Installation

If you prefer to review the script first:

```bash
# Download
curl -fsSL https://init.fish > install.sh

# Review
cat install.sh

# Run
bash install.sh
```

## Server Setup

This repository includes a Caddy configuration for hosting the init.fish service.

### File Structure

```
/var/www/init.fish/
├── install.sh       # Core installer script
├── extras.sh        # Extras installer (sourced by install.sh)
└── index.html       # Homepage (served to browsers)
```

### Caddy Configuration

The included `Caddyfile` implements User-Agent detection:

- **curl/wget requests**: Returns raw `install.sh` script
- **Browser requests**: Returns the `index.html` homepage

To deploy:

```bash
# Copy files to web root
sudo mkdir -p /var/www/init.fish
sudo cp install.sh extras.sh index.html /var/www/init.fish/
sudo chmod 644 /var/www/init.fish/*

# Install and configure Caddy
sudo cp Caddyfile /etc/caddy/Caddyfile
sudo systemctl restart caddy
```

### Testing Locally with Caddy

```bash
# Install Caddy (macOS)
brew install caddy

# Install Caddy (Linux - Debian/Ubuntu)
sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list
sudo apt update
sudo apt install caddy

# Run Caddy with local Caddyfile (adjust paths in Caddyfile first)
caddy run --config Caddyfile
```

## Post-Installation

After installation completes:

1. **Start Fish**:
   ```bash
   fish
   ```

2. **Make Fish your default shell** (optional):
   ```bash
   chsh -s $(which fish)
   ```
   Then log out and log back in.

3. **Configure Tide** (if installed):
   ```fish
   tide configure
   ```

## Interactive Extras Menu

During installation, you'll see an interactive menu:

```
  [✓] 1. Fisher Package Manager
      Plugin manager for Fish shell

  [✓] 2. Tide Prompt
      Beautiful, fast, and customizable prompt
      (Requires Fisher)

  [✓] 3. fzf Integration
      Fuzzy finder for commands, history, files
      (Requires Fisher)

Commands:
  1-3: Toggle selection
  a: Select all
  n: Select none
  c: Continue with installation
  q: Quit without installing extras
```

All extras are selected by default. You can customize which ones to install.

## What Does the Script Do?

### Core Installation (install.sh)
1. Detects your operating system and architecture
2. Identifies and uses your native package manager
3. Installs Fish shell (if not already installed)
4. Creates Fish config directory (`~/.config/fish`)
5. Adds Fish to `/etc/shells`
6. Presents the interactive extras menu

### Extras Installation (extras.sh)
1. Shows interactive selection menu
2. Installs Fisher package manager (if selected)
3. Installs Tide prompt theme (if selected and Fisher available)
4. Installs fzf binary and Fish integration (if selected and Fisher available)
5. Shows summary of what was installed

## Safety & Security

- Script requires `sudo` for package installation on Linux
- Uses native package managers (no manual binary downloads)
- Idempotent - safe to run multiple times
- Open source - review the code before running

## Uninstalling

To uninstall Fish and related tools:

```bash
# macOS
brew uninstall fish fzf

# Debian/Ubuntu
sudo apt-get remove fish fzf

# Fedora/RHEL
sudo dnf remove fish fzf

# Arch
sudo pacman -R fish fzf

# Remove config (optional)
rm -rf ~/.config/fish
```

## Troubleshooting

### "Homebrew not found" on macOS
Install Homebrew first: https://brew.sh

### "No supported package manager found" on Linux
Install one of: apt, dnf, yum, pacman, apk, or zypper

### Fisher/Tide installation fails
This can happen if Fish isn't properly in PATH. Try:
```bash
# Restart your terminal
fish
fisher install jorgebucaran/fisher
fisher install IlanCosman/tide
```

You can also run the extras installer manually:
```bash
bash extras.sh
```

### Permission denied errors
Some operations require sudo. Ensure you have admin privileges.

### Extras menu not appearing
The extras installer requires an interactive terminal. If running in a non-interactive context, you can:
```bash
# Skip to Fish installation only
INSTALL_FISH_ONLY=1 bash install.sh

# Or run extras separately later
bash extras.sh
```

## Links

- **Fish Shell**: https://fishshell.com
- **Fisher**: https://github.com/jorgebucaran/fisher
- **Tide**: https://github.com/IlanCosman/tide
- **fzf.fish**: https://github.com/PatrickF1/fzf.fish
- **Caddy**: https://caddyserver.com

## Contributing

Contributions are welcome! Please:

1. Test on your target platform
2. Follow existing code style
3. Update documentation as needed
4. Submit a pull request

## License

MIT License - Feel free to use and modify.

## Acknowledgments

Built on the shoulders of:
- Fish shell team
- Fisher by Jorge Bucaran
- Tide by Ilan Cosman
- fzf.fish by Patrick Fleischmann
- Caddy by Matt Holt and contributors
