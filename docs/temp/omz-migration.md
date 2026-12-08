# Plan: oh-my-zsh + p10k from packages, drop omz/rbenv submodules

oh-my-zsh and powerlevel10k now come from the AUR (`/usr/share/...`) instead of
`~/.oh-my-zsh` (a submodule) plus a p10k clone. The `.rbenv` submodule is gone
because rbenv comes from pacman.

Done on this machine in commits `bef57bd` and `a932efb`.

## 0. This machine

- [ ] Fix the comment on `.zshrc` line 36: it says "just remind me to update"
      next to `mode disabled`
- [ ] `dotfiles_mgmt push`, since master was 9 commits ahead of origin

## Other computer

Order matters: once `.zshrc` is pulled, new shells load `/usr/share/oh-my-zsh`.

### 1. Install the packages before pulling

```sh
yay -S oh-my-zsh-git zsh-theme-powerlevel10k-git
ls /usr/share/oh-my-zsh/oh-my-zsh.sh
```

### 2. Check rbenv

The pull removes `~/.rbenv/bin` from PATH (`.shell_commons.d/exports`).

```sh
command -v rbenv; ls -A ~/.rbenv
```

- If `rbenv` resolves to `~/.rbenv/bin/rbenv`, or `~/.rbenv/versions` holds
  Rubies you need, first run `sudo pacman -S rbenv ruby-build`.

### 3. Pull

```sh
dotfiles_mgmt pull
```

Git drops the two submodules from the repo but leaves `~/.oh-my-zsh` and
`~/.rbenv` on disk, so they show up as untracked.

### 4. Clean up local leftovers (not synced by git)

See what's there:

```sh
dotfiles_mgmt config --list --local | grep -E 'oh-my-zsh|rbenv|powerlevel'
ls ~/.cfg/modules
```

Remove whichever exist (`--remove-section` only errors if a section is missing):

```sh
dotfiles_mgmt config --remove-section 'submodule..oh-my-zsh'
dotfiles_mgmt config --remove-section 'submodule./home/simone/.oh-my-zsh/custom/themes/powerlevel10k'
dotfiles_mgmt config --remove-section 'submodule./home/simone/.rbenv'
rm -rf ~/.cfg/modules/.oh-my-zsh ~/.cfg/modules/.rbenv ~/.cfg/modules/home
rm -rf ~/.oh-my-zsh
rm -rf ~/.rbenv   # only if step 2 says it holds nothing you need
```

### 5. Verify

- [ ] New terminal: p10k prompt, completion and plugins all work
- [ ] `dotfiles_mgmt submodule status` lists 5 submodules with no error
- [ ] `dotfiles_mgmt status` shows no `.oh-my-zsh` or `.rbenv`

## Follow-up: fresh installs

- [x] `docs/POST-INSTALL.md` "terminals" section: replaced the oh-my-zsh and
      p10k clones with `yay -S oh-my-zsh-git zsh-theme-powerlevel10k-git`;
      added rbenv and ruby-build to "others"
- [ ] Commit it

When everything is done, remove this file with
`dotfiles_mgmt rm docs/temp/omz-migration.md` (it's force-tracked despite the
`temp/` ignore rule).
