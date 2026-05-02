FROM debian:bookworm-slim

# Prevent interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Install dependencies required by install.sh and extras.sh
RUN apt-get update && apt-get install -y \
    curl \
    wget \
    unzip \
    git \
    sudo \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Create a test user with sudo privileges (no password required)
RUN useradd -m -s /bin/bash testuser && \
    echo 'testuser ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers

# Create working directory
WORKDIR /home/testuser/init-fish

# Copy installation scripts (will be done at build time)
COPY --chown=testuser:testuser install.sh .
COPY --chown=testuser:testuser extras.sh .
COPY --chown=testuser:testuser test/run-test.sh .

# Make scripts executable
RUN chmod +x install.sh extras.sh run-test.sh

# Switch to test user
USER testuser

# Default command runs the test script
CMD ["./run-test.sh"]
