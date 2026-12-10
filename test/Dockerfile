# Throwaway container to test install.sh on a clean Linux distribution.
# Built by test/run.sh, e.g. BASE=debian:stable
ARG BASE=debian:stable
FROM ${BASE}

COPY . /dotfiles
RUN /dotfiles/install.sh

# The shell must start cleanly and find the tools mise installed.
RUN DOTFILES_NO_WELCOME=1 zsh -ic ' \
      for tool in age bat delta doggo duf dust fastfetch fd fzf glow hyperfine jq lsd oh-my-posh rg yazi zoxide; do \
        command -v $tool > /dev/null || { echo "missing: $tool"; exit 1; }; \
      done; \
      echo "all tools found"'

# A login shell, which also reads the distribution's /etc/zprofile, must
# start cleanly as well.
RUN DOTFILES_NO_WELCOME=1 zsh -lic 'command -v bat > /dev/null && echo "login shell ok"'

# The welcome message must render with the linked fastfetch config.
RUN DOTFILES_NO_WELCOME=1 zsh -ic 'fastfetch --pipe'

# Running the installer again must be a no-op.
RUN /dotfiles/install.sh
