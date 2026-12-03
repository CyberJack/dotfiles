# Throwaway container to test install.sh on a clean Linux distribution.
# Built by test/run.sh, e.g. BASE=debian:stable
ARG BASE=debian:stable
FROM ${BASE}

# pacman's download sandbox fails under x86-64 emulation (seccomp); only
# relevant for these test containers, not for real machines.
RUN if [ -f /etc/pacman.conf ]; then sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf; fi

COPY . /dotfiles
RUN /dotfiles/install.sh

# The shell must start cleanly and find the tools mise installed.
RUN DOTFILES_NO_WELCOME=1 zsh -ic ' \
      for tool in age bat delta doggo duf dust fd fzf glow hyperfine jq lsd oh-my-posh rg yazi zoxide; do \
        command -v $tool > /dev/null || { echo "missing: $tool"; exit 1; }; \
      done; \
      for f in cowsay fortune figlet; do command -v $f > /dev/null || { echo "missing: $f"; exit 1; }; done; \
      echo "all tools found"'

# Running the installer again must be a no-op.
RUN /dotfiles/install.sh
