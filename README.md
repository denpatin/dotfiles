Den's Dotfiles
==============

Single-command, idempotent workstation setup for MacOS, CachyOS and Ubuntu.
`install.sh` detects the profile, CPU and micro-arch level, then brings the machine to a
known state. It **adds and updates, never deletes and never duplicates** -- re-running is
always safe.

## Quick start

From a completely bare system (only `curl` required -- git, shell and everything else get
installed for you):

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/denpatin/dotfiles/HEAD/install.sh)"
```

It installs `git`, clones this repo to `~/dotfiles`, and hands off to the real installer.

If the repo is already cloned:

```sh
~/dotfiles/install.sh
```

Both paths do exactly the same thing and converge on the same state.

Flags:

```
--kind gui|cli|wsl  gui = standalone with desktop apps
                    cli = standalone, no desktop apps, still tunes kernel/drivers/power
                    wsl = no desktop apps, no kernel or hardware tuning
--shell fish|zsh    pick shell non-interactively (default fish)
--yes, -y           accept defaults, no prompts
--upgrade           re-run installers for already-installed non-repo tools
--status            print installed vs missing, then exit
```

`--kind` is the **first question and has no default** -- a wrong silent guess would install
desktop apps on a headless box. It is auto-set to `wsl` under WSL and to `gui` on macOS, and
is required alongside `--yes` on a standalone Linux box.

Order is fixed: distro -> system kind -> shell (installed **and made default first**) ->
package manager -> toolchain -> kernel/tuning -> mise -> symlinks -> tools -> programs.

## Two independent axes

**Distro** (auto-detected) decides how hard things get optimized:

| Distro    | Policy                                                    |
| --------- | --------------------------------------------------------- |
| `macos`   | Homebrew + `mise`; `Brewfile` rules; never touched         |
| `cachyos` | x86-64-v3 repos, native rebuilds, native Ruby              |
| `ubuntu`  | stock kernel and power stack, apt + `mise`, Vivado host    |

**System kind** (first question; WSL is auto-detected) decides GUI and hardware:

| Kind  | Desktop apps | Kernel / drivers / power | `/ram` + RAM-Postgres |
| ----- | ------------ | ------------------------ | --------------------- |
| `gui` | yes          | yes                      | yes (CachyOS)         |
| `cli` | no           | yes                      | yes (CachyOS)         |
| `wsl` | no           | no                       | no                    |

So a headless CachyOS box still gets every CPU optimization, and CachyOS under WSL still gets
v3 repos and native builds -- just no kernel, drivers or power tuning. Ubuntu stays boring
either way so Vivado never breaks; WSL2's kernel belongs to Windows (`wsl --update`), not to
the distro.

## My machines

- **MacBook Pro 16"** (2026): Apple M5 Max, 18 cores (6 S + 12 P), 40-core GPU,
  128GB unified memory, 2TB SSD
- **ThinkPad X1 Carbon Gen 11** (2023): i7-1370P vPro 28W, 14 cores (6 P + 8 E), 20 threads,
  64GB LPDDR5X-7500, 2TB NVMe

## Shells

Chosen once at start, installed and made the login shell before anything else.
`config.fish` is the **source of truth**; `.zshrc` is a strict mirror -- identical aliases
and functions, one for one.

Every command-replacing alias is guarded by an existence check, so a half-installed system
never loses `cat`, `ls`, `find` or `grep`.

| Command | Tool       |
| ------- | ---------- |
| `cat`   | `bat`      |
| `cd`    | `zoxide`   |
| `df`    | `duf`      |
| `du`    | `dust`     |
| `find`  | `fd`       |
| `grep`  | `ugrep -G` |
| `jq`    | `jaq`      |
| `ls`    | `eza`      |
| `node`  | `bun`      |
| `ps`    | `procs`    |
| `top`   | `syswatch` |

`ripgrep` stays separate for ad-hoc search.

## Updating

`upd` is the daily path on every OS. On Linux it prints what changed, from which version to
which, and asks before applying -- the native tools already behave like `brew` when you
don't silence them with `-y`:

- `cachyos` -- `paru -Syu` (repos + AUR in one shot), then `mise outdated` + `mise upgrade`,
  then `uv tool upgrade --all`
- `ubuntu`/`wsl` -- `apt update` + `apt list --upgradable` + `apt upgrade`, then the same
  `mise`/`uv` steps
- `macos` -- unchanged `brew` pipeline

Re-running `install.sh` converges to the same state but is not the update path.

## CPU optimization (CachyOS only)

Micro-arch level is read from the dynamic loader, never hardcoded. The i7-1370P reports
`x86-64-v3` (Raptor Lake fuses off AVX-512, so `v4` cannot appear). If it ever reports less
than `v3`, the installer aborts rather than silently using a slower repo.

**Kernel: `linux-cachyos`**, with `linux-cachyos-lts` as the fallback boot entry. The default
kernel is prebuilt for x86-64-v3 with Clang ThinLTO, AutoFDO, 1000 Hz and full preemption, on
the EEVDF scheduler, and it is what the CachyOS wiki recommends when unsure.
`linux-cachyos-bore-lto` was the earlier choice here: it has the BORE scheduler but no AutoFDO
profile, and no benchmark was found that shows it winning on parallel builds. To compare:
`paru -S linux-cachyos-bore-lto`, then time the same build under both.

Where each tool comes from:

- **x86-64-v3 repos** -- `bat`, `fd`, `ripgrep`, `zoxide`, `yazi`, `zellij`, `just`, `hurl`,
  `xh`, `neovim`, `git-delta`, `dust`, `duf`, `fzf`, `hyperfine`, `jaq`, `jq`, `jless`,
  `jujutsu`, `sccache`, `ccache`, `sd`, `tmux`, `typst`, `uv`, `watchexec`, `broot`, `atac`,
  `ugrep`, `ghostty`, `git`, `cmake`, `mold`, `gcc`, `llvm`, `clang`, `postgresql`. A fresh
  CachyOS install already has these repos enabled; the installer only sets them up on a
  plain Arch system
- **Via `cargo`** -- `eza`, `procs`, `md-tui`, `syswatch`. `mise` takes a prebuilt binary
  through `cargo-binstall` when one exists and compiles (`target-cpu=native` from
  `cargo/config.toml`) only otherwise
- **Natively rebuilt from source** (`paru -G` + tuned makepkg) -- `starship` and `fish`, the
  only hot daily-drivers with no v3 build. Optional menu item.
- **Ruby is compiled from source** (`compile = true` in `mise/cachyos.toml`) with
  `RUBY_CFLAGS=-march=native` on top of Ruby's own `-O3`. The reason is not only the CPU
  flags: the precompiled Ruby 4.1 that `mise` downloads is built without ZJIT, while a local
  build enables both YJIT and ZJIT because `rustc` is present
- **Left generic on purpose** -- `bun` (rebuilding it is a Zig + JavaScriptCore build measured
  in hours, and it is not CPU-bound)
- **Not available on Linux at all** -- `clean`; `fd <regex> -X rm` does the same thing

CachyOS's own `makepkg.conf` already builds every AUR and rebuilt package with
`-march=native -O3`, LTO and `target-cpu=native`. The drop-in
`/etc/makepkg.conf.d/99-native.conf` only adds what is missing: builds happen in `/tmp`
(RAM), through `ccache`, with `GOAMD64=v3`.

The shell does **not** export `CFLAGS`, `CXXFLAGS` or `RUSTFLAGS`. A global `CFLAGS` replaces
the optimization level every project chose for itself, and a `RUSTFLAGS` variable makes cargo
ignore the `rustflags` in `cargo/config.toml` altogether, which silently dropped the `mold`
linker.

Swap is whatever CachyOS ships (zram sized to RAM, zstd, tuned sysctls in
`cachyos-settings`), and so is `ananicy-cpp`, which keeps VSCode responsive while `-j20` runs.

## Power and thermals (CachyOS)

`power-limits` caps package power through the kernel powercap interface
(`/sys/class/powercap/intel-rapl*`), with separate values for AC and battery in
`/etc/power-limits.conf`:

| Source  | PL1 (sustained) | PL2 (burst) | Power profile |
| ------- | --------------- | ----------- | ------------- |
| AC      | 22 W            | 40 W        | performance   |
| Battery | 12 W            | 20 W        | balanced      |

The CPU obeys the lower of the MSR and MMIO limits and ThinkPad firmware rewrites the MMIO one
on resume and on profile changes, so both are written, and the unit re-runs on resume, on
plug/unplug and every 30 seconds. The power profile is switched only at the moment the source
changes, so a profile picked by hand stays.

These watts are **starting points, not measurements**. Lenovo's own firmware settles this
chassis at about 15 W sustained; how much more it can take without reaching the thermal limit
has to be measured on the machine:

```sh
sudo power-limits set 25 40      # try a value
sudo turbostat --quiet --show PkgWatt,PkgTmp -i 5    # watch it during a ten-minute build
power-limits show                # what is in force now
```

`thermald` is disabled because it drives the same RAPL limits and would override these.
`intel-undervolt` is gone: unmaintained since 2023, MSR-only, blocked under Secure Boot, and
voltage offsets are locked on this CPU anyway.

Battery charge thresholds are not set by the installer, since capping the charge trades
runtime per charge for battery lifespan. To cap at 80%:
`echo 80 | sudo tee /sys/class/power_supply/BAT0/charge_control_end_threshold`.

The webcam module is blacklisted and Bluetooth is installed but not started. Brave gets
VA-API video decode through `~/.config/brave-flags.conf`; check `brave://gpu`.

Ubuntu keeps its stock `power-profiles-daemon` and `thermald` untouched.

## RAM workflow (CachyOS)

32GB tmpfs at `/ram`. `TMPDIR=/ram/tmp`, so every compiler temp file, rspec fixture and
node/esbuild scratch already lands in RAM.

Four commands, project-independent, no sudo, run from anywhere inside a project:

```sh
ram        # copy this project into /ram, symlink the original path at it
ramsync    # mirror the RAM copy onto disk now
unram      # sync it back to disk, restore the real directory
rams       # every project in RAM: state, size, time of the last sync
```

All four are thin wrappers around `linux/ramctl`, where a project is always in exactly one
state:

| State    | Meaning                                                                |
| -------- | ---------------------------------------------------------------------- |
| `disk`   | a real directory, nothing in RAM                                       |
| `ram`    | the path is a symlink into `/ram/proj`, `<project>.disk` is the backing |
| `stale`  | the RAM copy is gone (reboot, crash); `<project>.disk` is what is left  |
| `broken` | anything else; never touched automatically                             |

`ram` copies (never moves), so `<project>.disk` stays as backing. The RAM copy is mirrored
onto it:

- every 5 minutes (`ramctl-sync.timer`),
- before every suspend (`ramctl-sleep@.service`),
- at logout and shutdown (`ramctl-guard.service`),
- on demand with `ramsync`.

So a clean shutdown loses nothing, and a crash or a battery that dies during suspend loses at
most the last five minutes, never the repo and never `.git`. At the next login `stale`
projects are put back on disk automatically.

**`.ramignore`** in the project root lists paths that stay on disk, one per line. Inside the
RAM copy each becomes a symlink into `<project>.disk`, so data directories cost no memory. For
`voisapp/backend`, 15 of its 16 GB are such data:

```
tmp/storage
tmp/karaoke
tmp/voice_export_2026-11-12
tmp/voice_export_2026-11-12.zip
tmp/voice_export_2026-11-12_with_midi.zip
tmp/voice_export_2026-11-12_rejected
log
```

Because the original path becomes a symlink, everything -- `foreman`, `rspec`, `bun`,
`cargo`, `zig`, VSCode -- keeps using the same path and transparently works in RAM.
**Restart long-running processes after `ram`**: anything started earlier still holds the old
directory's inode.

What to expect: with 64 GB the kernel page cache already keeps a warm source tree in memory,
so the copy in tmpfs mostly helps write-heavy work (bootsnap and asset caches, `tmp/`,
coverage). The large rspec gain comes from the database below.

## PostgreSQL in RAM (CachyOS)

The cluster lives in `/ram/pg/data` on **port 5433**, the same port `voisapp/backend` already
uses in `config/database.yml`.

`fsync=off`, `full_page_writes=off`, `synchronous_commit=off`, `wal_level=minimal`,
`jit=off`, `max_connections=200` (enough for `parallel_rspec -n 12` plus foreman). Most of
the rspec speedup comes from durability being off, not from tmpfs itself. Settings are read
from `/etc/postgresql/pg-ram.conf` through an `include`, so edits apply on restart.

Every clean stop of `postgresql.service` (shutdown, reboot, `systemctl restart`) packs the
cluster into `/var/lib/postgres/ram-snapshot.tar.zst`; the next boot restores it. Only a crash
or power loss falls back to the previous snapshot. To start empty, delete the snapshot. After
a PostgreSQL major upgrade the old snapshot is discarded and the cluster starts empty:

```sh
just slup     # staging dump -> drecreate + drestore into localhost:5433
just ssp      # parallel test DBs + full suite
```

Superusers `postgres` and the login user, trust auth on localhost -- so `psql -U postgres -h
localhost -p 5433` and DataGrip both connect with no password.

## Disk layout for the dual boot (2 TB NVMe)

| Partition | Size    | Filesystem        | Mounted at                          |
| --------- | ------- | ----------------- | ----------------------------------- |
| ESP       | 8 GiB   | FAT32             | `/boot` in CachyOS, `/boot/efi` in Ubuntu |
| Ubuntu    | 300 GiB | ext4              | `/`                                 |
| Swap      | 64 GiB  | swap              | only for hibernation; zram does the daily work |
| CachyOS   | the rest | btrfs            | installer's own subvolumes          |

Install Ubuntu first, then CachyOS into the free space, reusing the ESP **without formatting
it**, so that Limine ends up first in the boot order. If Ubuntu is missing from the Limine
menu, F12 at power-on always reaches it. CachyOS snapshots cover `/`, not `/home`, and are not
a backup.

## Vivado (Ubuntu)

Ubuntu exists on this machine for Vivado and the Nexys A7-100T. Vivado 2026.2 lists Ubuntu
26.04 as supported, and the free Basic tier covers the Artix-7 XC7A100T (a node-locked
licence file, renewed yearly). The installer option "Vivado prerequisites" adds
`openFPGALoader`, X libraries and the `dialout` group; the rest needs an AMD account:

```sh
./FPGAs_AdaptiveSoCs_Unified_*_Lin64.bin          # web installer; select Vivado, Artix-7 only
sudo <install>/2026.2/Vivado/scripts/installLibs.sh
cd <install>/2026.2/Vivado/data/xicom/cable_drivers/lin64/install_script/install_drivers
sudo ./install_drivers                            # then replug the board
```

Budget 80-100 GB of disk. Board files for the Nexys A7-100T come from Vivado's own board
store (part `xc7a100tcsg324-1`). Source `settings64.sh` from bash, not fish. Synthesis and
implementation use at most 8 threads (`general.maxThreads`); the other cores only help with
parallel runs (`launch_runs -jobs N`).

## Languages

All managed by `mise`, identical on every machine:

- Bun, Node (LTS)
- Crystal, Go, Ruby, Rust, Zig (+ `zls`)
- Python via `uv`
- C/C++ via system `clang`/`gcc` (+ `mold` linker, `ccache`)

Gems: `foreman`, `rubocop`, `solargraph`.

## Tools by domain

- Search / nav -- `ripgrep`, `ugrep`, `fd`, `fzf`, `zoxide`, `broot`, `yazi`
- Inspect / diff -- `bat`, `eza`, `git-delta`, `jless`, `jaq`, `yq`, `qsv`, `choose`, `grex`
- Build / run -- `just`, `watchexec`, `hyperfine`, `sccache`, `ccache`, `mold`, `cmake`, `mise`
- System -- `dust`, `duf`, `procs`, `bandwhich`, `syswatch`, `czkawka`
- VCS / multiplex -- `git`, `jujutsu`, `zellij`, `tmux`
- API -- `xh`, `hurl`, `atac`, `ngrok`
- Python -- `uv`, `ty`, `jupyterlab`
- Ruby -- `rubyfmt`, `rbspy`, `foreman`
- Typesetting -- `typst`, TeX Live
- Metrics -- `scc`, `tokei`

## Repo structure

- `install.sh` -- cross-OS installer (bootstrap + 4 profiles)
- `Brewfile` -- MacOS formulae, casks, VSCode extensions
- `config.fish` -- fish config (source of truth)
- `.zshrc` / `.zshenv` -- zsh config (strict mirror of fish)
- `mise/config.toml` -- runtimes + CLI shared by all OSes
- `mise/linux.toml` -- extra CLI for Ubuntu/WSL
- `mise/cachyos.toml` -- CachyOS overlay: disables mise tools covered by v3 repos,
  compiles Ruby natively
- `cargo/config.toml` -- `target-cpu=native` + `mold` linker
- `linux/` -- makepkg drop-in, `/ram` tmpfs, `ramctl` and its units, RAM-Postgres units,
  `power-limits`, TrackPoint and webcam rules, Brave flags
- `nvim/`, `ghostty/`, `zellij/`, `starship.toml`, `vscode/`, `ssh/`, `.gitconfig`
