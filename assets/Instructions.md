# myi3: installation and configuration

i3 setup for an Arch Linux laptop (HP Spectre x360 13): i3 + i3blocks, rofi menus, dunst,
picom, Alacritty, GTK 3/4, Firefox, fastfetch and pacseek, all sharing one colour palette.

## 1. Hardware

| Component | Spec |
|---|---|
| CPU | Intel Core i7-5500U, Broadwell, 2c/4t, 2.4-3.0 GHz |
| GPU | Intel HD Graphics 5500 (integrated) |
| RAM | 8 GB LPDDR3 |
| Display | 13.3" IPS, 2560x1440 panel, used at 1920x1080 (`INT_MODE` in `machine.conf`) |
| Wi-Fi/BT | Intel Dual Band Wireless-AC 7265 (Wi-Fi 5 + Bluetooth 4.0) |
| Audio | Intel Broadwell-U Audio Controller |

On other hardware only `myi3/machine.conf` and the top of `i3/config` need to change (step 6).

## 2. Installation

Start from a working Arch Linux install with a normal user (sudo), network access and `git`.
Run everything as that user, not as root. The commands assume the repository was cloned to
`~/myi3`.

**1. Clone the repository**

```
git clone https://github.com/man5oo/myi3 ~/myi3
cd ~/myi3
```

**2. Official packages**

```
sudo pacman -S --needed - < assets/packages.txt
```

**3. yay and AUR packages**

`packages-aur.txt` holds `apple_cursor`, `pacseek`, `rofi-greenclip` and `i3lock-color`.

```
cd /tmp && git clone https://aur.archlinux.org/yay.git
cd yay && makepkg -si
cd ~/myi3
yay -S --needed - < assets/packages-aur.txt
```

**4. Back up and copy the dotfiles**

```
mkdir -p ~/backup-config && cp -a ~/.config ~/.bashrc ~/.bash_profile ~/.xinitrc ~/backup-config/
cp -a dotfiles/. ~/
```

**5. Folders and wallpapers**

```
xdg-user-dirs-update
mkdir -p ~/Pictures/Wallpapers ~/Pictures/Screenshots
cp Wallpapers/* ~/Pictures/Wallpapers/
```

**5b. Keyboard and touchpad (X server)**

`System/` has two X server snippets: Italian keyboard layout (`00-keyboard.conf`) and touchpad with natural
scrolling and tap to click (`30-touchpad.conf`). These are my personal preferences, skip this step if you already have your configurations.

```
sudo mkdir -p /etc/X11/xorg.conf.d
sudo cp System/*.conf /etc/X11/xorg.conf.d/
```

**6. Hardware and preferences**

Edit `~/.config/myi3/machine.conf` (output names, devices, applications, folders).
Use `xrandr --query` for the outputs and `xinput list` for the
touchscreen. Then check the variables at the top of `~/.config/i3/config` (outputs,
workspaces, terminal, browser, startup `xrandr` and `xinput` lines).

**7. Services**

```
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon
```

**8. Log in**

Log in on tty1: `~/.bash_profile` runs `startx`, and `~/.xinitrc` loads the colours with
`xrdb` and starts i3.

## 3. Configuration

| File | Content |
|---|---|
| `i3/config` | variables at the top: applications, font, outputs, workspaces, startup hardware, colour fallbacks |
| `i3/i3blocks.conf` | block intervals, signals, formats |
| `myi3/machine.conf` | devices, applications and folders used by scripts and blocks |
| `myi3/palette.conf` | one line, `PALETTE="name"`: the active palette |
| `myi3/palettes/*.conf` | the palettes (default, nord, gruvbox, catppuccin, tokyonight, dracula) |

### Changing the palette

`Mod+i`, then "Theme", then click a palette. Or edit `PALETTE=`
in `myi3/palette.conf` and run:

```
~/.config/myi3/gen-config            # write the colour files
~/.config/myi3/gen-config --list     # available palettes
~/.config/myi3/gen-config --check    # exit 1: generated files out of date; exit 5: i3/config and machine.conf disagree
xrdb -merge ~/.config/i3/i3-palette && i3-msg reload     # i3 colours (the theme menu does this)
```

`gen-config` writes `i3/i3-palette` (X resources), `rofi/colors.rasi`, `alacritty/colors.toml`,
`dunst/dunstrc.d/10-colors.conf`, `gtk-3.0/colors.css`, `gtk-4.0/colors.css`,
`pacseek/colors.json`, `conky/colors.lua` and, when a Firefox profile is set, `chrome/palette.css`.

If one file cannot be written, the others are still generated. At the end it prints a recap:
`+` written, `=` unchanged, `!` not generated (with the reason). The exit code is 0 when
everything was generated, 4 when some files were not, 3 when the palette itself is invalid
(nothing is written). `gen-config` never runs by itself: only when you run it or pick a theme.

The theme menu updates i3 (windows and bar), Alacritty, dunst, rofi, the Conky notes (at their next
redraw, within 5 seconds), pacseek (next start) and Firefox (with `FIREFOX_PROFILE` set). fastfetch uses the terminal blue, so it follows too.
Bar blocks take the new colours at their next refresh; the `color=` of the separators in
`i3/i3blocks.conf` is written by hand. Restart Firefox and GTK apps to see the change there.

### Notes

Desktop notes: one `.txt` file per note in `~/Notes/` (`NOTES_DIR` in `machine.conf`). The first
line is the title. Hidden notes live in `~/Notes/archive/`.

| Keys | Action |
|---|---|
| `Mod+n` (or `Mod+i`, "Notes") | menu: new note, quick note, pick a note to edit, hide or delete it, hidden notes |
| `Mod+Shift+n` | quick note: type one line in rofi, press Enter |

A long note opens in `EDITOR` (`machine.conf`). Set `EDITOR_IN_TERMINAL=true` if it is a terminal
editor such as nvim or nano. Notes created and never written to are removed after a day.
The script is `i3/scripts/notes`.

The notes are shown on the desktop by Conky (package `conky`, started by `i3/config`): one card per
note, newest first, in the top left corner, below all windows and on every workspace. Hidden notes
and empty notes are not shown.

### Weather

A weather card on the desktop (top right), drawn by a second Conky (`conky/weather.conf`, started by
`i3/config`): current temperature, conditions, feels like, today's maximum and minimum, wind,
humidity, chance of rain and the next four days. It is semi-transparent (needs picom), sits below
all windows and shows on every workspace. Data: [Open-Meteo](https://open-meteo.com).

- `myi3/machine.conf`: `WEATHER_CITY` (`"Lyon"`, `"Paris, France"`; empty = the place is found from your IP
  address and checked again every 6 hours, which with a VPN is the VPN exit) and `WEATHER_UNITS`
  (`metric` = °C and km/h, `imperial` = °F and mph). The city is looked up once and remembered.
  A change is applied within 5 minutes, or at once with `~/.config/i3/scripts/weather -f`.
- `i3/scripts/weather`: downloads the data into `~/.cache/myi3/weather.txt`. Conky runs it every 5 minutes;
  it downloads only when the data is older than 30 minutes (`REFRESH_MIN`). Without network the last data
  stays and the card says "old data" after 2 hours. Needs `curl` and `jq`.

### Windows

`Alt+Tab` opens a strip of window icons (rofi window mode, theme `rofi/window-switcher-menu.rasi`).
`i3/scripts/window-switcher` counts the windows and sets the strip width, because rofi cannot size
itself to its content; if you change the icon size in the theme, change `SLOT` in the script.
Keep `spacing: 0px` in the theme's `listview`: with any spacing the last icons do not fit and the strip
looks too wide.

A window without an icon leaves an empty slot. rofi looks the icon up by the lowercased window class, so a
class that Papirus names with capitals is not found.

`Mod+o` opens the overview (`i3/scripts/overview`): all windows of all workspaces in a two-column
grid, ordered by workspace (scratchpad windows last), the current window selected. Type to filter,
Enter goes to the window (a hidden scratchpad window is shown). Urgent windows are red.

What each cell shows is set in the CONFIG block at the top of the script: `CELL` has one template
per line, with `{placeholders}`:

| Placeholder | Value |
|---|---|
| `{ws}` `{class}` `{instance}` `{title}` `{output}` | workspace, program, instance, window title, monitor |
| `{type}` `{size}` `{layout}` `{marks}` | window type, width x height, layout of the parent container, i3 marks |
| `{urgent}` `{sticky}` `{scratch}` `{float}` `{fullscreen}` `{focused}` | the matching `GLYPH_*` when true, nothing otherwise |

The default is workspace and program, then monitor and the urgent, sticky and scratchpad glyphs,
then the title.

## 4. Troubleshooting

| Problem | What to check |
|---|---|
| i3 colours stay default | `~/.xinitrc` must run `xrdb -merge ~/.config/i3/i3-palette` before `exec i3` (`xorg-xrdb` installed); then `i3-msg reload` |
| Theme menu says "Theme not applied" | run `~/.config/myi3/gen-config` in a terminal to see the error |
| Firefox does not follow the theme | `user.js` and `chrome/` must be inside the active profile (`about:support`) |
| Wrong or missing hardware (battery, network, touchscreen) | the matching line in `myi3/machine.conf` |
| Battery shows no remaining time or power | the kernel gives no `current_now`/`power_now` for some batteries: the time is then estimated from the charge history (shown like a normal reading, after about 2 minutes on battery or charger). The history is a small file in `$XDG_RUNTIME_DIR` and restarts after a suspend or a status change |
| Volumes block stays dim with a USB disk or phone connected | disk: `ls /dev/disk/by-id/usb-*`; phone: unlocked, "File transfer" chosen, `libmtp` installed, and `grep -l ID_MTP_DEVICE /run/udev/data/*` lists a file |
| Phone does not mount from the menu | `gvfs-mtp` installed; check what `gio mount -l` prints with the phone connected |
| Weather card says "No weather data yet" | run `~/.config/i3/scripts/weather -f` in a terminal; the log is `~/.cache/myi3/weather.log`. Needs network, `curl` and `jq` |
| Weather shows the wrong city | set `WEATHER_CITY` in `machine.conf` (with a VPN the detected place is the VPN exit) |
| Weather icons show as boxes | `fc-list` must list "JetBrainsMono Nerd Font" (package `ttf-jetbrains-mono-nerd`); the name is `icon_font` in `conky/weather.lua` |
| A window has no icon in Alt+Tab (empty slot) | `ls /usr/share/icons/Papirus/64x64/apps/ \| grep -i <class>`: if the file has capitals, link it as a lowercase name under `~/.icons/hicolor/scalable/apps/` |
| rofi theme errors | run `gen-config`: `rofi/colors.rasi` must exist |
| Bar block not updating after a key press | signal number in `i3blocks.conf` vs `MYI3_SIGNAL` in `lib/common.sh` |
