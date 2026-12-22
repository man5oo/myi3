1. **Hardware**

| Componente | Specifica |
|---|---|
| CPU | Intel Core i7-5500U, Broadwell, 2c/4t, 2.4–3.0 GHz |
| GPU | Intel HD Graphics 5500 (integrata) |
| RAM | 8 GB LPDDR3 |
| Schermo | 13.3" IPS 2560×1440 |
| Wi-Fi/BT | Intel Dual Band Wireless-AC 7265 (Wi-Fi 5 + Bluetooth 4.0) |
| Audio | Intel Broadwell-U Audio Controller |

2. **Packages**

```
sudo pacman -S --needed - < assets/packages.txt
```

3. **yay + AUR packages**

```
cd /tmp && git clone https://aur.archlinux.org/yay.git
cd yay && makepkg -si
yay -S --needed - < ~/my-i3/assets/packages-aur.txt
```

4. **Dotfiles**

```
cp -a dotfiles/. ~/
mkdir -p ~/Pictures/Wallpapers ~/Pictures/Screenshots
cp Wallpapers/* ~/Pictures/Wallpapers/
xdg-user-dirs-update
```

I file in `dotfiles/` sono già pronti (anche quelli generati): non serve nessuna build.

5. **Others**

```
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon
```

6. **Configuration**

Edit by hand, nothing is generated except the colour files below:

| File | Content |
|---|---|
| `i3/config` | variables at the top: applications, font, outputs, workspaces, startup hardware, colours |
| `i3/i3blocks.conf` | block intervals, signals, formats |
| `myi3/machine.conf` | devices, applications and folders used by scripts and blocks |
| `myi3/palette.conf` | colours |

Some values appear twice because i3 cannot read shell files: outputs, workspaces, terminal
(`i3/config` and `machine.conf`), colours (`i3/config` and `palette.conf`).

After changing `palette.conf` (in `~/.config/myi3/`):

```
~/.config/myi3/gen-config            # rewrites i3/i3-palette, rofi/colors.rasi, alacritty/colors.toml,
                                     # dunst/dunstrc.d/10-colors.conf, gtk-3.0|4.0/colors.css
~/.config/myi3/gen-config --check    # exit 1 if they are out of date
```

It never runs by itself. For i3, copy the lines of `i3/i3-palette` by hand into the
Colours section at the top of `i3/config`, then restart i3 (`$mod+Shift+r`).

Firefox (the `firefox/` folder of the repository, not part of `dotfiles/`): the profile folder is
shown in `about:support` ("Profile Folder"). `user.js` goes in the profile folder, `chrome/`
(`userChrome.css`, `palette.css`) goes inside it. Not in the parent `~/.config/mozilla/firefox/`:
Firefox ignores files outside the active profile. After the first copy, this writes `palette.css`
straight into the profile (then restart Firefox):

```
~/.config/myi3/gen-config --firefox ~/.config/mozilla/firefox/<profile>
```

Scripts: shebang `#!/usr/bin/env bash`, `set -uo pipefail`, `source` of `lib/common.sh`.
Exit codes: 0 ok, 1 error, 2 usage, 3 missing dependency or file.
`DEBUG=1 <script>` writes a trace to `~/.cache/myi3/<script>.debug`.
Signal numbers of the blocks: `i3blocks.conf` and `MYI3_SIGNAL` in `lib/common.sh` must match.
Keybinding list: `i3/scripts/shortcuts` reads the `##` comments above each `bindsym`.
