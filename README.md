# Peter’s dotfiles

zsh configuration and command line tools for macOS and Linux (Arch, Debian/Ubuntu, Fedora; WSL2 works as Ubuntu).

**Warning:** If you want to give these dotfiles a try, you should first fork this repository, review the code, and remove things you don’t want or need.
Don’t blindly use my settings unless you know what that entails. Use at your own risk!

## What you get

* **zsh** with [zinit](https://github.com/zdharma-continuum/zinit) for plugins (Oh My Zsh libraries, autosuggestions, syntax highlighting, completions)
* **[oh-my-posh](https://ohmyposh.dev)** prompt, theme in `.zsh/themes/theme.omp.json`
* **[mise](https://mise.jdx.dev)** for command line tools, installed per user in your home directory:
  age, bat, delta, doggo, duf, dust, fd, fzf, glow, hyperfine, jq, lsd, ripgrep, yazi and zoxide.
  The list lives in `.config/mise/config.toml`.
* git configuration with aliases in `.config/git/config`

## Installation

```sh
git clone <this repository> ~/.dotfiles
cd ~/.dotfiles
./install.sh
```

The installer:

1. Installs the basics with the system package manager: `zsh git curl tar cowsay fortune-mod figlet`
   (pacman, dnf or apt, using `sudo` unless you are root).
   On macOS it installs the Xcode command line tools and Homebrew if needed, then `cowsay fortune figlet`.
2. Symlinks the dotfiles into your home directory. Anything already in the way is moved to `~/.dotfiles-backup/<timestamp>/`.
   If you had a git config with a name and email, those are kept in `~/.config/git/config.local`.
3. Installs mise into `~/.local/bin/mise` and the tools listed above.
4. Downloads all zsh plugins, so your first shell starts fast.
5. Offers to make zsh your default shell.

Afterwards, start a new shell (or run `exec zsh`).

### Machines you don’t manage

On shared or centrally managed machines (Puppet, Ansible, …) use:

```sh
./install.sh --user-only
```

This only touches your home directory: no `sudo`, no package manager, no Homebrew and no `chsh`.
It needs `zsh`, `git`, `curl` and `tar` to be installed already. Without `cowsay` and `fortune` the welcome message is skipped.

## Update

```sh
dotfiles-update
```

Pulls this repository, updates mise and its tools, zinit and its plugins, and on macOS runs `brew upgrade`.
If new files were added to the repository, run `./install.sh` again; it is safe to run as often as you like.

## Machine-specific settings

These files are never part of the repository and are loaded when they exist:

* `~/.zshrc.local`: sourced at the end of `.zshrc`. Use it for things like `DOCKER_HOST` or extra `PATH` entries.
* `~/.config/git/config.local`: included at the end of the git config. Put `user.name`, `user.email` and `includeIf` rules here.

Because the dotfiles are symlinks, tools that append to `~/.zshrc` (installers like Rancher Desktop or nvm) end up changing this repository.
Move such lines to `~/.zshrc.local`, or configure the tool not to edit your shell files.

## Tools

* Add or remove a tool in `.config/mise/config.toml`, then run `mise install`.
* Tools follow `latest`. To pin one, use a version instead, for example `jq = "1.7"`.
* Shell completions and init scripts (fzf, zoxide, …) are generated once and cached in `~/.cache/zsh`.

## Git

The git config keeps history linear: `pull` rebases and `merge` only fast-forwards. Things to know:

* `git push -f` and `git push --force` are turned into `--force-with-lease --force-if-includes` by a `git` function in `.zsh/functions.zsh`,
  so a force push never overwrites remote commits you haven’t fetched. To really force, use `command git push --force`.
* The wrapper only catches `-f` written on its own. A combined flag like `-uf` still does a plain force push.
* `transfer.fsckObjects` checks objects on fetch and push, which can make a clone of a very old repository with slightly malformed objects fail.
  Clone it with `git -c transfer.fsckObjects=false clone …` instead.

## Testing

`test/run.sh` runs the installer in clean Arch, Debian and Fedora containers (requires Docker). On ARM hosts it uses `ogarcia/archlinux:devel` instead of the x86-64-only official Arch image:

```sh
test/run.sh                 # all distributions
test/run.sh fedora:latest   # just one
```

## Other files

* `Brewfile`: applications for my work Mac, installed by hand with `brew bundle`. The installer doesn’t use it.
* `iTerm/` and `WezTerm/`: terminal settings to import manually.
