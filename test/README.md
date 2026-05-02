# Fish Installer Test Environment

This directory contains a Docker-based test environment for the fish shell installation scripts. It provides an automated way to verify that the installer works correctly in a fresh Debian environment.

## Purpose

The test environment:
- Validates fish shell installation in a clean Debian environment
- Tests both basic fish installation and extras (Fisher, Tide, fzf)
- Provides reproducible testing without requiring manual VM setup
- Helps catch installation issues before they affect users

## Prerequisites

- Docker installed and running on your system
- Internet connection (for downloading packages during test)

## Quick Start

### Run All Tests (Automated)

From the repository root:

```bash
# Build the test image
docker build -t fish-installer-test -f test/Dockerfile .

# Run all tests
docker run --rm fish-installer-test
```

Expected output: All tests should pass with green checkmarks (✓).

### Interactive Testing

To manually test the installation or debug issues:

```bash
# Start an interactive bash session in the container
docker run --rm -it fish-installer-test /bin/bash

# Inside the container, you can:
./install.sh          # Run installer interactively
fish --version        # Check fish version
fish                  # Launch fish shell
exit                  # Exit fish shell
./run-test.sh         # Run automated tests
```

## How the Tests Work

The test script uses the `-y` flag for non-interactive installation:

```bash
bash install.sh -y
```

This flag:
- Automatically selects "Install Fish Shell" (option 1)
- Skips the shell change prompt
- Allows tests to run without user interaction

For extras testing, the script uses interactive input piping since extras remain interactive-only.

## Test Scenarios

### Test 1: Fish Installation Only

To test only the basic fish installation without extras:

```bash
docker run --rm -it fish-installer-test /bin/bash
# Inside container:
bash install.sh -y
fish --version
```

### Test 2: Full Installation (Fish + Extras)

This is what the automated test does:

```bash
docker run --rm fish-installer-test
```

It will:
1. Install fish shell
2. Verify fish installation (binary, config files, /etc/shells)
3. Install extras (Fisher, Tide, fzf)
4. Verify extras installation

### Test 3: Manual Extras Installation

```bash
docker run --rm -it fish-installer-test /bin/bash
# Inside container:
bash install.sh -y  # Install fish first (non-interactive)
printf "2\nc\n" | bash install.sh  # Install extras with defaults
fish -c "fisher list"  # Check installed plugins
```

## What Gets Tested

### Fish Installation Verification
- ✓ Fish binary is installed and executable
- ✓ `fish --version` command works
- ✓ `~/.config/fish/` directory exists
- ✓ `~/.config/fish/config.fish` file exists
- ✓ Fish binary path is added to `/etc/shells`
- ✓ Fish shell launches successfully

### Extras Installation Verification
- ✓ Fisher plugin manager is installed
- ✓ Tide prompt is installed
- ✓ fzf binary is installed
- ✓ fzf fish plugin is installed

## Test Environment Details

### Base Image
- `debian:bookworm-slim` (Debian 12 stable)

### Pre-installed Dependencies
- `curl` and `wget` (download tools)
- `unzip` (required by installer)
- `git` (required by Fisher)
- `sudo` (used by installer)
- `ca-certificates` (for HTTPS)

### Test User
- Non-root user: `testuser`
- Has passwordless sudo access
- Simulates typical developer environment

## Extending the Tests

### Testing Other Distributions

You can create additional Dockerfiles for other distributions:

#### Alpine Linux

```dockerfile
FROM alpine:latest
RUN apk add --no-cache curl wget unzip git sudo bash
RUN adduser -D testuser && echo 'testuser ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers
WORKDIR /home/testuser/init-fish
COPY --chown=testuser:testuser install.sh extras.sh test/run-test.sh ./
RUN chmod +x *.sh
USER testuser
CMD ["./run-test.sh"]
```

Build and run:
```bash
docker build -t fish-installer-test-alpine -f test/Dockerfile.alpine .
docker run --rm fish-installer-test-alpine
```

#### Ubuntu

```dockerfile
FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y curl wget unzip git sudo ca-certificates
RUN useradd -m -s /bin/bash testuser && echo 'testuser ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers
WORKDIR /home/testuser/init-fish
COPY --chown=testuser:testuser install.sh extras.sh test/run-test.sh ./
RUN chmod +x *.sh
USER testuser
CMD ["./run-test.sh"]
```

#### Fedora

```dockerfile
FROM fedora:latest
RUN dnf install -y curl wget unzip git sudo
RUN useradd -m -s /bin/bash testuser && echo 'testuser ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers
WORKDIR /home/testuser/init-fish
COPY --chown=testuser:testuser install.sh extras.sh test/run-test.sh ./
RUN chmod +x *.sh
USER testuser
CMD ["./run-test.sh"]
```

### Adding More Tests

Edit `run-test.sh` to add additional verification steps:

```bash
# Example: Test custom fish configuration
run_test "Custom config can be sourced" "fish -c 'source ~/.config/fish/config.fish'"

# Example: Test specific Fisher plugin
run_test "Specific plugin is available" "fish -c 'type -q some_function'"
```

## Troubleshooting

### Issue: "Cannot connect to the Docker daemon"

**Solution:** Ensure Docker is running:
```bash
docker ps
```

### Issue: "Network timeout during package installation"

**Solution:** Check your internet connection or try again. Package repositories may be temporarily unavailable.

### Issue: "Permission denied" errors

**Solution:** Ensure the test scripts are executable:
```bash
chmod +x test/run-test.sh install.sh extras.sh
```

### Issue: Tests fail with Fisher installation errors

**Possible causes:**
- Network issues preventing GitHub access
- Git not installed in container
- Fish not properly installed before extras

**Debug steps:**
```bash
docker run --rm -it fish-installer-test /bin/bash
fish -c "curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish"
git --version
fish --version
```

### Issue: Container build is slow

**Solution:** Add a `.dockerignore` file to exclude unnecessary files from the build context (see main README for details).

## Understanding Test Output

### Successful Test Run

```
========================================
Phase 1: Installing Fish Shell
========================================

Running installer (option 1: Install Fish Shell)...
✓ PASS: Fish installer completed successfully

========================================
Phase 1: Verifying Fish Installation
========================================

TEST: Fish binary is installed
✓ PASS: Fish binary is installed
...

========================================
Test Summary
========================================

Total Tests: 10
Passed: 10
Failed: 0

========================================
All tests passed! ✓
========================================
```

### Failed Test Run

If tests fail, you'll see:

```
✗ FAIL: Fisher plugin manager is installed
...
Failed: 1

========================================
Some tests failed! ✗
========================================
```

Debug by running the container interactively to investigate the failure.

## CI/CD Integration

### GitHub Actions Example

Create `.github/workflows/test.yml`:

```yaml
name: Test Fish Installer

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Build test image
        run: docker build -t fish-installer-test -f test/Dockerfile .
      
      - name: Run tests
        run: docker run --rm fish-installer-test
```

## Performance Notes

- **Build time:** ~1-2 minutes (first build, cached afterwards)
- **Test execution:** ~2-3 minutes (includes package downloads)
- **Image size:** ~200-300 MB (minimal Debian base)

## Contributing

When modifying the installer scripts, always run the tests to ensure nothing breaks:

```bash
docker build -t fish-installer-test -f test/Dockerfile .
docker run --rm fish-installer-test
```

Consider adding new test cases for new features or installation options.
