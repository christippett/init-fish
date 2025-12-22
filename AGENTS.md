# init-fish Agent Guide

## Project Overview

This repository hosts **init.fish** - a universal Fish shell installer accessible at https://init.fish/install.sh.

**Purpose**: Provide a one-line installation command for Fish shell and related tooling that works across different operating systems and architectures.

**Intended features**:
- Automatic OS and architecture detection
- Prefer native package managers (apt, yum, brew, etc.)
- Install Fish shell
- Install Fisher package manager
- Install Tide prompt
- Setup fzf integration
- Add common completion scripts
- Configure useful functions and aliases

**Target usage**:
```sh
source "$(curl https://init.fish)"
```

## Current State

✅ **MVP Implementation Complete with Modular Architecture**

The repository now contains:
- `install.sh` - Core Fish shell installer (executable)
- `extras.sh` - Interactive extras installer (executable)
- `index.html` - Modern responsive homepage with gradient design
- `Caddyfile` - Production-ready Caddy configuration with User-Agent detection
- `README.md` - Complete documentation and setup instructions
- `AGENTS.md` - This file

**Architecture:**
- **Core installation** (`install.sh`): Installs only Fish shell and sets up config directory
- **Extras installation** (`extras.sh`): Interactive menu for optional components (Fisher, Tide, fzf)
- Separation of concerns keeps the core installer simple and focused

**What's implemented:**
- OS detection (macOS, Linux)
- Package manager support: brew, apt, dnf, yum, pacman, apk, zypper
- Interactive menu for selecting extras (all selected by default)
- Fisher package manager (optional)
- Tide prompt (optional, requires Fisher)
- fzf binary and Fish integration (optional, requires Fisher)
- Idempotent operation (safe to run multiple times)
- Error handling with colored output
- Fish config directory creation
- Adding Fish to /etc/shells
- Instructions for changing default shell

**User Flow:**
1. Run `install.sh` (via curl or locally)
2. Fish shell is installed using native package manager
3. Interactive menu appears with extras options
4. User can toggle selections (1-3), select all (a), none (n), continue (c), or quit (q)
5. Selected extras are installed in dependency order
6. Summary of what was installed is displayed

## Web Server Configuration

**Server**: Caddy will be used to host init.fish

**User-Agent Detection**: The server must detect when the site is being accessed via curl vs a browser:

- **curl/wget/automated tools**: Return the raw install.sh script
- **Browser requests**: Return the init.fish homepage (HTML)

### Caddy Configuration Pattern

The Caddyfile should use the `@curl` matcher to detect command-line tools:

```
init.fish {
    @curl {
        header User-Agent *curl*
        header User-Agent *wget*
        header User-Agent *HTTPie*
    }
    
    handle @curl {
        # Return raw script with text/plain content-type
        root * /path/to/scripts
        rewrite * /install.sh
        header Content-Type "text/plain; charset=utf-8"
        file_server
    }
    
    handle {
        # Return HTML homepage for browsers
        root * /path/to/web
        file_server
    }
}
```

**Key points**:
- Match common CLI tool User-Agents (curl, wget, HTTPie, etc.)
- Serve raw script with `text/plain` content-type for curl
- Serve HTML homepage for browsers
- The script should be at `/install.sh` path specifically, but root domain returns it for curl
- Browsers accessing `https://init.fish` get the homepage
- CLI tools accessing `https://init.fish` get the script

**File structure for web server**:
```
/var/www/init.fish/
├── install.sh      # Core installer
├── extras.sh       # Extras installer (sourced by install.sh)
└── index.html      # Homepage
```

**Note**: The actual Caddyfile in this repo has the full production configuration including logging, security headers, and www redirect. Both `install.sh` and `extras.sh` must be deployed together.

## Implementation Guidance

The following sections document the patterns used in the current implementation.

### Script Architecture

The installer is split into two files:

**`install.sh` (Core)**:
- Main entry point
- OS and package manager detection
- Fish shell installation
- Fish config directory creation
- Adding Fish to /etc/shells
- Sources and calls `extras.sh` for optional components
- Exports `PKG_MANAGER` variable for extras to use

**`extras.sh` (Optional Components)**:
- Interactive menu system with toggle selections
- Fisher package manager installation
- Tide prompt installation
- fzf binary and plugin installation
- Can be run standalone or sourced by `install.sh`
- Checks for dependencies (e.g., Tide requires Fisher)

### Script Requirements

The `install.sh` implements these requirements:

1. **Entry point**: `install.sh` is the main installation script (executable)
2. **Shell compatibility**: Works in bash and zsh (users won't have Fish yet)
3. **Idempotency**: Safe to run multiple times - checks for existing installations
4. **Non-interactive**: Runs without prompts for automated setup
5. **Error handling**: Uses `set -euo pipefail` and clear error messages with colors

### OS & Architecture Detection Pattern

The script uses this pattern for detection:

```bash
OS=$(uname -s)
ARCH=$(uname -m)

case "$OS" in
  Darwin)
    OS_TYPE="macos"
    # Detect Homebrew
    ;;
  Linux)
    OS_TYPE="linux"
    # Read /etc/os-release for distro
    # Detect package manager
    ;;
  *)
    err "Unsupported operating system: $OS"
    ;;
esac
```

### Package Manager Detection

The script detects and uses native package managers:

**macOS**:
- Homebrew (`brew`) - required, script errors if not found

**Linux** (in detection order):
- Debian/Ubuntu: `apt` or `apt-get`
- RHEL/CentOS/Fedora: `dnf` or `yum`
- Arch: `pacman`
- Alpine: `apk`
- openSUSE: `zypper`

**Implementation**: Uses `command -v` to check for each package manager in order, uses the first one found.

### Extras Installation Flow

After Fish is installed, `extras.sh` presents an interactive menu:

**Menu Options**:
- Fisher Package Manager (default: selected)
- Tide Prompt (default: selected, requires Fisher)
- fzf Integration (default: selected, requires Fisher)

**Menu Commands**:
- `1-3`: Toggle individual selection
- `a`: Select all
- `n`: Select none
- `c`: Continue with installation
- `q`: Quit without installing extras

**Installation Process**:

1. **Fisher** (if selected):
   ```bash
   fish -c "curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher install jorgebucaran/fisher"
   ```

2. **Tide** (if selected and Fisher available):
   ```bash
   fish -c "fisher install IlanCosman/tide"
   ```

3. **fzf** (if selected and Fisher available):
   - First installs fzf binary via package manager
   - Then installs Fish plugin:
   ```bash
   fish -c "fisher install PatrickF1/fzf.fish"
   ```

**Core Setup** (always performed by `install.sh`):
- Creates `~/.config/fish` directory if it doesn't exist
- Creates `config.fish` if it doesn't exist
- Adds Fish to `/etc/shells` (requires sudo on Linux)
- Provides instructions for changing default shell

**Error handling**: 
- Plugin installations use `|| warn` so failures don't abort the script
- Dependency checks prevent installing plugins when Fisher is not available
- If `extras.sh` can't be found, installation continues without extras

### Helper Functions Pattern

The script uses these helper functions:

```bash
err() { echo -e "\033[1;31m[ERROR]\033[0m $1" >&2; exit 1; }
info() { echo -e "\033[1;32m[INFO]\033[0m $1"; }
warn() { echo -e "\033[1;33m[WARN]\033[0m $1"; }
```

**Color codes**:
- Red (31): Errors - exits after displaying
- Green (32): Info messages - normal progress
- Yellow (33): Warnings - continues execution

### Testing Strategy

**Current Status**: Testing strategy brainstorming phase - no implementation yet.

**Goal**: Test shell script logic and execution across different operating systems and architectures:
1. Locally during development
2. Via GitHub Actions on pull requests
3. Via GitHub Actions for production releases

#### Local Development Testing Options

**Docker/Podman Containers** (Recommended for Linux)
- Pros: Fast iteration, minimal overhead, official OS images available
- Cons: Cannot test macOS (Linux-only)
- Use cases: ubuntu, fedora, alpine, archlinux, debian, opensuse
- Pattern: Mount scripts as volumes for live editing
- Example: `docker run -v $(pwd):/scripts ubuntu:22.04 bash /scripts/install.sh`

**Multipass** (Canonical's lightweight VMs)
- Pros: Native on macOS/Linux/Windows, better isolation than containers
- Cons: Slower than Docker, Ubuntu-focused
- Use cases: Ubuntu testing with VM-level isolation
- Good middle ground between containers and full VMs

**Vagrant** (VirtualBox/VMware)
- Pros: Full VM control, can test macOS guests (with licensing)
- Cons: Slow startup, resource-intensive
- Use cases: Most realistic environment testing, macOS guests

**Remote Machines** (Hetzner, DigitalOcean, AWS)
- Pros: Actual bare metal or VMs, most realistic
- Cons: Cost, cleanup overhead
- Use cases: Final validation before release

**Recommendation**: Docker for Linux distros (fast iteration), native macOS for Mac testing.

#### GitHub Actions Testing Options

**Matrix Strategy with Native Runners**
- Available: `ubuntu-latest`, `ubuntu-20.04`, `ubuntu-22.04`, `macos-latest`, `macos-13`, `macos-14`
- `macos-13`: Intel x86_64
- `macos-14`: Apple Silicon ARM64
- Limitation: Only Ubuntu and macOS available directly (no Fedora, Alpine, Arch, etc.)

**Container Jobs** (Recommended for Linux variety)
- Run jobs inside Docker containers on GitHub's Ubuntu runners
- Access to entire Docker Hub: fedora, alpine, archlinux, debian, opensuse, etc.
- Pros: Fast, free (within GitHub's limits), wide OS coverage
- Cons: Cannot test macOS (containers are Linux-only)
- Pattern: Use `container:` key in workflow jobs

**Self-Hosted Runners**
- Pros: Complete control, any OS (BSD, ARM Linux, older distros)
- Cons: Maintenance overhead, infrastructure cost
- Use cases: Testing on exotic platforms not available on GitHub

**Third-Party Actions**
- `nektos/act`: Run GitHub Actions locally
- `cirruslabs/cirrus-ci`: FreeBSD and ARM support
- Use cases: Local CI testing, BSD/ARM coverage

**Recommendation**: Native macOS runners for Mac, container jobs for Linux distro variety.

#### Interactive Testing Challenge

**Problem**: `extras.sh` requires interactive terminal for menu system.

**Solutions**:

**Option 1: Non-Interactive Mode**
- Add `EXTRAS_NONINTERACTIVE=1` environment variable
- When set, skip menu and use default selections (all extras)
- CI sets this variable, users get interactive experience

**Option 2: Pre-Seeded Selections**
- Environment variables: `INSTALL_FISHER=1`, `INSTALL_TIDE=0`, `INSTALL_FZF=1`
- More granular control than Option 1
- Allows CI to test different combinations

**Option 3: Separate Logic Testing**
- Unit test the selection logic separately from UI
- Mock the interactive input/output
- Integration test only verifies non-interactive mode

**Option 4: Expect/Pexpect**
- Automate interactive prompts with expect scripts
- More complex but tests actual interactive flow
- Useful for testing menu rendering and key handling

**Recommendation**: Implement Options 1 + 2 (non-interactive mode with env vars), keep interactive UI for real users.

#### Testing Scope Levels

**1. Smoke Test** (Fast, run on every commit)
- Does install.sh complete without errors?
- Is Fish shell installed?
- Does `fish --version` work?
- Run on: All OS/distros in matrix

**2. Integration Test** (Medium, run on PRs)
- Does Fish + extras work?
- Are Fisher, Tide, fzf installed correctly?
- Can Fisher install additional packages?
- Run on: Selected OSes (Ubuntu latest, macOS latest, Fedora, Alpine)

**3. Full Test Suite** (Slow, run on releases)
- Idempotency: Run twice, verify no errors second time
- Edge cases: Already installed, missing package managers, network failures
- Multiple configurations: All extras, no extras, mixed selections
- Run on: All supported OS/distros

**4. Regression Test** (As needed)
- Test specific bug fixes
- Verify old issues don't resurface
- Run on: OSes where bug was found

#### Network and Dependency Handling

**Package Manager Testing**
- **Real integration**: Actually install Fish via apt/dnf/brew (slow, needs sudo)
- **Mocking**: Stub out package managers with test doubles (fast, no sudo)
- Trade-off: Mocking is faster but doesn't test real package manager behavior

**Network Downloads** (Fisher, Tide, fzf)
- **Live downloads**: Test actual Fisher installation from GitHub (realistic, flaky)
- **Cached/mirrored**: Pre-download and serve from local mirror (fast, reliable)
- **Mocked**: Stub out curl responses (fast, doesn't test network code)
- Trade-off: Live is most realistic but can fail due to network issues

**Recommendation**: 
- Smoke tests: Mock package managers, cache downloads (speed)
- Integration tests: Real package managers, live downloads (realism)
- Full tests: Real everything (confidence)

#### Idempotency Testing

**Critical requirement**: Script must be safe to run multiple times.

**Test pattern**:
1. Run install.sh on clean system
2. Verify Fish installed
3. Run install.sh again
4. Verify exit code 0, no errors in output
5. Verify Fish still works
6. Check stdout for "already installed" messages

**Edge cases to test**:
- Fish installed but Fisher not installed
- Fisher installed but Tide not installed
- All installed, run again (full idempotency)
- Partial installation failure, then re-run

#### Test Organization

**Proposed structure** (not implemented):
```
tests/
├── smoke/           # Fast, essential checks
│   ├── test-ubuntu.sh
│   ├── test-macos.sh
│   └── test-fedora.sh
├── integration/     # Medium depth
│   ├── test-extras.sh
│   └── test-fisher.sh
├── e2e/            # Full end-to-end
│   ├── test-idempotency.sh
│   └── test-edge-cases.sh
└── helpers/        # Shared utilities
    ├── assert.sh
    └── setup.sh
```

**CI Workflow structure** (not implemented):
```
.github/workflows/
├── test-pr.yml         # Smoke + Integration tests
├── test-release.yml    # Full test suite
└── test-manual.yml     # On-demand testing
```

#### Hybrid Testing Approach (Recommended)

**Local Development**:
- Docker containers for Linux distros (ubuntu, fedora, alpine, arch)
- Native macOS for Mac-specific testing
- Quick iteration with mounted volumes

**CI - Pull Requests**:
- Matrix: ubuntu-latest, macos-latest
- Container jobs: fedora:latest, alpine:latest
- Scope: Smoke + Integration tests
- Non-interactive mode enabled

**CI - Production Releases**:
- Full matrix: Ubuntu 20.04/22.04, macOS 13/14, Fedora, Alpine, Arch
- Scope: Full test suite with idempotency
- Integration with actual package managers and downloads
- Non-interactive mode with various configurations

**Manual Testing** (always needed):
- Interactive menu UX verification
- Visual verification of colored output
- Edge cases discovered in production
- New distros/versions not in CI matrix

#### Next Steps (Not Implemented)

When ready to implement testing:

1. **Add non-interactive mode to extras.sh**
   - Check for `EXTRAS_NONINTERACTIVE` or `INSTALL_*` env vars
   - Skip menu, use env vars or defaults
   - Document in README

2. **Create test helper scripts**
   - Assert functions (assert_installed, assert_version, etc.)
   - Setup/cleanup functions
   - OS detection helpers

3. **Write smoke tests**
   - One script per OS category (debian-based, fedora-based, arch-based, alpine, macos)
   - Verify Fish installs and runs
   - Check exit codes

4. **Create GitHub Actions workflows**
   - Start with simple matrix (ubuntu, macos)
   - Add container jobs for Linux variety
   - Set up non-interactive env vars

5. **Add integration tests**
   - Test extras installation
   - Verify Fisher, Tide, fzf work
   - Test idempotency

6. **Expand to full suite**
   - Edge cases, error handling
   - Network failure simulation
   - Partial installation scenarios

#### Testing Checklist (Current Status)

- ✅ Bash syntax validation passed (`bash -n install.sh extras.sh`)
- ✅ Testing strategy documented
- ⏳ Non-interactive mode not yet implemented
- ⏳ Test scripts not yet written
- ⏳ GitHub Actions workflows not yet created
- ⏳ Manual testing on different platforms pending
- ⏳ Idempotency testing pending
- ⏳ Edge case testing pending

## Code Style

The implementation follows these conventions:

- Use bash shebang: `#!/bin/bash`
- Enable strict mode: `set -euo pipefail`
- Use functions for logical sections (e.g., `detect_os`, `install_fish`, `install_fisher`)
- UPPER_CASE for constants/globals (e.g., `OS`, `ARCH`, `PKG_MANAGER`)
- lowercase_with_underscores for functions
- Clear section comments: `# --- Section Name ---`
- Use `[[` for conditionals (bash-style)
- Quote all variables: `"$VAR"`
- Check commands exist with `command -v cmd >/dev/null 2>&1`

## Gotchas

1. **No Fish commands in installer**: The installer runs in bash/zsh, so all Fish-specific commands must be:
   - Deferred until Fish is installed
   - Run by invoking Fish explicitly: `fish -c "command"`

2. **Config location**: Fish config is typically at `~/.config/fish/config.fish`

3. **PATH updates**: May need to add Fish to PATH on some systems

4. **Permission requirements**: Some package managers need `sudo`, handle gracefully

5. **Network dependencies**: Script requires internet access for downloads

6. **Script sourcing**: `extras.sh` must be in the same directory as `install.sh` or accessible via URL for the extras installer to work

7. **Interactive terminal**: The extras menu requires an interactive terminal (won't work in fully automated/non-interactive contexts)

8. **Fisher dependency**: Tide and fzf plugins require Fisher to be installed first - the extras installer handles this dependency check

## File Organization

Current structure:
```
/
├── AGENTS.md           # This file - agent guide
├── install.sh          # Core installer script (executable)
├── extras.sh           # Extras installer script (executable, sourced by install.sh)
├── index.html          # Homepage (responsive, gradient design)
├── Caddyfile           # Production Caddy configuration
└── README.md           # User documentation and setup guide
```

All files are ready for deployment.

## Testing Commands

The script has been syntax-validated with `bash -n install.sh`.

To test the installation:

```bash
# Run locally
bash install.sh

# Test from GitHub (once pushed)
bash <(curl -fsSL https://raw.githubusercontent.com/USER/REPO/main/install.sh)

# Verify Fish installed
fish --version

# Verify Fisher installed
fish -c "type -q fisher"

# Verify Tide installed
fish -c "type -q tide"

# Verify fzf integration
fish -c "type -q fzf"
```

**Testing checklist**:
- ✅ Bash syntax validation passed
- ⏳ Manual testing on different platforms (Ubuntu, Fedora, macOS) - pending
- ⏳ Test idempotency (run twice, verify no errors)
- ⏳ Test on system where Fish already exists

## Development Workflow

This is a simple script-only project:
- No build step required
- No test framework (manual testing on target platforms)
- No CI/CD configuration yet
- No package.json, Makefile, or similar

**To modify the installer**:
1. Edit `install.sh`
2. Validate syntax: `bash -n install.sh`
3. Test locally: `bash install.sh`
4. Test on target platforms (VMs, containers, etc.)

**To modify the homepage**:
1. Edit `index.html` (CSS is inline, JavaScript for copy-to-clipboard)
2. Test in browser: `open index.html`
3. Test responsive design at different screen sizes

**To modify Caddy config**:
1. Edit `Caddyfile`
2. Validate: `caddy validate --config Caddyfile`
3. Test locally: `caddy run --config Caddyfile`

## Deployment

See README.md for full deployment instructions. Quick summary:

```bash
# Copy files to server
sudo mkdir -p /var/www/init.fish
sudo cp install.sh index.html /var/www/init.fish/
sudo chmod 644 /var/www/init.fish/*

# Deploy Caddyfile
sudo cp Caddyfile /etc/caddy/Caddyfile
sudo systemctl restart caddy
```
