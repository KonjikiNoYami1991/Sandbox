<div align="center">

# 🧪 Proxmox LXC Sandbox

**From an empty Debian container to a networking and diagnostics sandbox, with a single command.**

![Debian](https://img.shields.io/badge/Debian-12%20%7C%2013-A81D33?logo=debian&logoColor=white)
![Proxmox VE](https://img.shields.io/badge/Proxmox%20VE-LXC-E57000?logo=proxmox&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-script-4EAA25?logo=gnubash&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

🇬🇧 **English** · 🇮🇹 [Italiano](README.it.md)

</div>

---

A bash script that takes a **freshly created Debian LXC container on Proxmox VE** and turns it into a ready-to-use **sandbox**. Inside you get networking tools, bandwidth tests, system diagnostics and everyday command-line utilities.

You create the container however you like: the script only takes care of what goes inside it.

## 📑 Table of contents

- [Features](#-features)
- [Requirements](#-requirements)
- [Quick install](#-quick-install)
- [Other ways to install](#-other-ways-to-install)
- [What gets installed](#-what-gets-installed)
- [Updating](#-updating)
- [Options](#-options)
- [Examples](#-examples)
- [What you see while it runs](#-what-you-see-while-it-runs)
- [First steps in the sandbox](#-first-steps-in-the-sandbox)
- [Tools guide](docs/TOOLS.md) 📖
- [LXC notes](#-lxc-notes)
- [Troubleshooting](#-troubleshooting)
- [License](#-license)

## ✨ Features

- 🚀 **One command and you're done**: download and run it straight from the container's shell.
- 🧩 **Modular**: packages are split into groups; install only the ones you need.
- 🛡️ **Forgiving**: if a package doesn't exist in your Debian release, it is skipped with a warning and the installation carries on.
- 🔁 **Re-runnable**: you can run it again safely, for example to add a group later.
- 🪶 **Lightweight**: no Docker, no network-facing services, installs with `--no-install-recommends`.
- 👀 **Always shows what it's doing**: live progress line with spinner, percentage, elapsed time and the package being processed; `-v` for the full apt output.
- 🕒 **Timestamped**: every line shows date and time in your real local time zone, detected automatically.
- ⏱️ **Never hangs**: commands that could stall have a time limit, and the script moves on.
- 📝 **Traceable**: every step is logged to `/var/log/setup-sandbox.log`.

## 📋 Requirements

| Requirement | Details |
|-------------|---------|
| System | Debian 12 (bookworm) or Debian 13 (trixie) |
| Environment | LXC container on Proxmox VE (privileged or unprivileged) |
| User | `root` |
| Network | Internet access to download packages |
| Resources | 1 vCPU · RAM: 1 GB minimum, **2 GB recommended** (plus some swap) · disk: 4 GB minimum, **8 GB recommended** |

## ⚡ Quick install

Open the container's shell as `root` (with `pct enter <CTID>` from the host, or from the Proxmox console) and run:

```bash
apt-get update && apt-get install -y curl && bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh)
```

The command installs `curl` (it may be missing from minimal Debian templates), downloads the script and runs it. Before installing anything, the script shows the selected groups and asks for confirmation.

For a fully unattended installation, append the options at the end:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh) -y --timezone Europe/London
```

> [!TIP]
> Running a script downloaded from the internet requires trust. If you prefer, download it and read it before running it: the section below shows how.

## 📦 Other ways to install

<details>
<summary><b>With the classic pipe (<code>curl | bash</code>)</b></summary>

Options go after `-s --`:

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh | bash -s -- -y
```

</details>

<details>
<summary><b>Download, review, run</b></summary>

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh -o setup-sandbox.sh
```

```bash
less setup-sandbox.sh
```

```bash
chmod +x setup-sandbox.sh && ./setup-sandbox.sh
```

</details>

<details>
<summary><b>From the Proxmox host, without entering the container</b></summary>

Download the script on the host, then copy it into the container and run it (replace `<CTID>` with the container ID):

```bash
pct push <CTID> setup-sandbox.sh /root/setup-sandbox.sh --perms 755
```

```bash
pct exec <CTID> -- /root/setup-sandbox.sh -y
```

</details>

<details>
<summary><b>By cloning the repository</b></summary>

```bash
apt-get update && apt-get install -y git
```

```bash
git clone https://github.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox.git
```

```bash
cd Proxmox-LXC-Sandbox && ./setup-sandbox.sh
```

</details>

## 🔄 Updating

To update everything (script, `speedtest-menu`, city commands, helper commands), run the installation command again. Packages already installed are skipped, so it takes a few seconds:

```bash
bash <(curl -fsSL "https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh?nocache=$(date +%s)") -y --skip-upgrade
```

The `?nocache=...` part avoids getting a copy cached by GitHub for up to 5 minutes after an update. The first line of the output shows the version you are running.

## 🧰 What gets installed

| Group | Purpose | Packages |
|-------|---------|----------|
| `base` | System foundations, **always included** | ca-certificates, gnupg, apt-transport-https, lsb-release, locales, tzdata, sudo, bash-completion, less, man-db, file, bc, whiptail |
| `network` | Network diagnostics and analysis | net-tools, iproute2, iputils-ping, iputils-tracepath, iputils-arping, traceroute, mtr-tiny, bind9-dnsutils, ldnsutils, whois, netcat-openbsd, socat, telnet, ethtool, ipcalc, sipcalc, nmap, tcpdump, tshark, arp-scan, fping, hping3, ngrep |
| `bandwidth` | Speed tests and traffic monitoring | speedtest-cli, iperf3, iperf, nload, iftop, bmon, nethogs, vnstat + Ookla Speedtest CLI |
| `web` | Downloads, HTTP and remote connections | curl, wget, httpie, aria2, openssl, openssh-client, lftp |
| `system` | System monitoring and debugging | htop, btop, atop, sysstat, lsof, strace, psmisc, procps, pciutils, usbutils, iotop, ncdu, tree |
| `tools` | Editors, terminal and archives | vim, nano, tmux, screen, git, jq, rsync, zip, unzip, p7zip-full, xz-utils, zstd |
| `dev` | Scripting and compiling | python3, python3-pip, python3-venv, build-essential |

Besides the packages, the script:

- 📶 installs the **official Ookla Speedtest client** as `speedtest-ookla`, in `/usr/local/bin`. The different name avoids a clash with Debian's `speedtest-cli`, so you get both;
- 🎛️ adds **`speedtest-menu`**, an interactive speed test: choose area, city and server from menus, without typing, like on the website. Each main city also has its own command, e.g. `speedtest-milan`, `speedtest-frankfurt`, `speedtest-new-york`;
- 🔎 adds the **`speedtest-find`** command, which searches Speedtest servers in any city or country, e.g. `speedtest-find Frankfurt`;
- 🧾 adds the **`sandbox-info`** command, which summarises the container's OS, resources, IP addresses, gateway and DNS;
- 📊 starts **vnStat**, which begins collecting network traffic statistics;
- 🏠 makes sure every new shell has the `HOME` variable set (see [LXC notes](#-lxc-notes));
- 🌐 generates the `en_US.UTF-8` locale if it is missing, without touching the one already configured.

> [!NOTE]
> You can see the current list of groups at any time with `./setup-sandbox.sh --list`.

## 🔧 Options

| Option | Description |
|--------|-------------|
| `-y`, `--yes` | Do not ask for confirmation |
| `-v`, `--verbose` | Show the full apt output instead of the progress line |
| `--skip-upgrade` | Skip the full system upgrade (`apt full-upgrade`) |
| `--no-ookla` | Do not install the Ookla Speedtest client |
| `--only <groups>` | Install only the given groups, comma separated |
| `--exclude <groups>` | Skip the given groups, comma separated |
| `--timezone <tz>` | Set the time zone, e.g. `Europe/London`; `auto` detects it from the public IP |
| `--keep-timezone` | Keep the system time zone, without detection |
| `--list` | Show groups and packages, then exit |
| `-h`, `--help` | Show the help |

| Environment variable | Description |
|----------------------|-------------|
| `EXTRA_PACKAGES` | Additional packages to install, space separated |

## 💡 Examples

Networking and bandwidth tools only:

```bash
./setup-sandbox.sh -y --only network,bandwidth
```

Everything except the development tools, with a specific timezone:

```bash
./setup-sandbox.sh -y --exclude dev --timezone Europe/London
```

With a few extra packages:

```bash
EXTRA_PACKAGES="neovim ripgrep fd-find" ./setup-sandbox.sh -y
```

Add a group later, without upgrading the system again:

```bash
./setup-sandbox.sh -y --skip-upgrade --only dev
```

## 👀 What you see while it runs

Every line carries date and time, and every long operation shows a live progress line:

```text
[2026-12-02 08:14:42] ==> [3/6] Installing packages
[2026-12-02 08:14:42] [INFO]  Checking package availability...
                              base       12 packages
                              network    23 packages
                              79 packages to install (dependencies included)
⠴ Installing packages [1m12s] ████████░░░░░░░░░░░░  42%  Unpacking nmap-common (amd64)
```

When it finishes, it prints a summary with the duration of each step.

**Time zone.** Timestamps use your real local time zone:

- with `--timezone Europe/Rome` it uses that zone, and also sets it on the system;
- without options, if the container is still on UTC (as fresh templates are), the zone is detected from your public IP address through `ipinfo.io`, with `ipapi.co` as fallback, and set on the system;
- with `--keep-timezone` the system zone is kept and no external service is contacted.

> [!NOTE]
> Automatic detection sends a request from the container to `ipinfo.io` (or `ipapi.co`), which see your public IP address. If you'd rather avoid it, use `--timezone` or `--keep-timezone`.

**Without a terminal** (for example with `pct exec`), the progress line is replaced by a status line every 15 seconds.

## 🏁 First steps in the sandbox

| Command | What it does |
|---------|--------------|
| `sandbox-info` | Container overview |
| `speedtest-menu` | Interactive speed test: pick city and server from menus |
| `speedtest-milan` | Servers in Milan, ready to test (one command per main city) |
| `speedtest-ookla` | Speed test with the official Ookla client |
| `speedtest-cli` | Speed test with the open-source client |
| `speedtest-find Frankfurt` | Find Speedtest servers in any city, to use with `speedtest-ookla -s <ID>` |
| `mtr 1.1.1.1` | Traceroute with continuous ping, great for finding where packets get lost |
| `dig example.com` | DNS lookup |
| `nmap -sn 192.168.1.0/24` | List the live hosts on the subnet |
| `iperf3 -c <server>` | Measure bandwidth to an iperf3 server |
| `nload` | Real-time network traffic |
| `vnstat` | Historical traffic statistics |
| `btop` | Interactive system monitor |

📖 For all the tools, with practical commands, speed-test servers and public iperf3 servers, see the **[Tools guide](docs/TOOLS.md)**.

## 🐧 LXC notes

- **Unprivileged containers**: the networking tools (`ping`, `tcpdump`, `nmap`, `tshark`) work inside the container's network namespace. Tools that read the host's hardware or kernel, such as `iotop`, `lspci` or some `ethtool` options, may show partial data or return errors: this is a container limitation, not a script issue.
- **`HOME` in `pct enter`**: a shell opened with `pct enter` from the Proxmox host may start without the `HOME` variable. Programs that keep their settings in the home folder then misbehave: Ookla's CLI, for example, crashes with `basic_string::_M_construct null not valid`. The script fixes this permanently: it adds `/etc/profile.d/sandbox-home.sh` for login shells and a marked block at the end of `/etc/bash.bashrc` for interactive shells. Both set `HOME` only when it is missing, from the user database (`/root` for root). The change applies from the next shell you open. To undo it, delete that file and the block between the `proxmox-lxc-sandbox: HOME` markers.
- **iperf3**: to measure bandwidth you need an iperf3 server at the other end of the link, started with `iperf3 -s`.
- **Snapshots**: before experimenting, take a snapshot of the container from the host with `pct snapshot <CTID> clean`, so you can go back in a moment with `pct rollback <CTID> clean`.

## 🩺 Troubleshooting

<details>
<summary><b>You see <code>[WARN] Not available on this release, skipped: ...</code></b></summary>

Some packages don't exist in your Debian release, or have been renamed. The script skips them and completes the rest of the installation. If you need an equivalent package, add it with `EXTRA_PACKAGES`.

</details>

<details>
<summary><b>Out of memory: <code>killed</code>, exit code 137, <code>unexpected end of file or stream</code></b></summary>

Unpacking large packages, like `libwireshark` (over 130 MB), can exhaust the memory of a small container. The kernel then kills the process: the step fails with exit code **137**, and dpkg may report `unexpected end of file or stream`, because the decompressor was killed halfway through. The script recognises this, stops and shows the command to fix it. Give the container more memory from the Proxmox host (no restart needed), then run the script again: it completes the interrupted installation by itself.

```bash
pct set <CTID> --memory 2048 --swap 1024
```

To confirm that it was the out-of-memory killer, on the Proxmox host:

```bash
journalctl -k --since "1 hour ago" | grep -iE 'oom|killed process'
```

</details>

<details>
<summary><b>Not enough disk space / <code>No space left on device</code></b></summary>

Before installing, the script compares the space apt needs with the free space and stops if it is not enough. If you see `error processing archive ... (--unpack)` or `No space left on device`, the container disk is full. Check it with `df -h /`, then enlarge it from the Proxmox host and run the script again:

```bash
pct resize <CTID> rootfs +4G
```

</details>

<details>
<summary><b>The script stops with <code>[FAIL]</code></b></summary>

The script shows apt's error lines right below the `[FAIL]` line. If an installation fails, it first repairs the package system (clears the package cache, then `dpkg --configure -a` and `apt-get -f install`) and retries once. This also fixes damaged downloads. At start-up it also repairs packages left half-installed, damaged or with missing dependencies by an earlier run, and at the end it checks the package system again: if something is still wrong, it ends with **Sandbox ready, with warnings** instead of **Sandbox ready!** The full details are in the log:

```bash
tail -n 50 /var/log/setup-sandbox.log
```

The most common cause is a network or DNS problem inside the container. Check with `ping -c 3 deb.debian.org`.

</details>

<details>
<summary><b>The Ookla Speedtest download fails</b></summary>

The rest of the installation continues anyway, and `speedtest-cli` is still available. You can try again later by re-running the script with `--skip-upgrade --only bandwidth`.

</details>

<details>
<summary><b>It looks stuck</b></summary>

Watch the progress line: if the timer is still counting, the script is working. Some steps, like the system upgrade on a fresh container, can take several minutes. To see exactly what apt is doing, run it with `-v`, or follow the log from a second shell:

```bash
tail -f /var/log/setup-sandbox.log
```

</details>

<details>
<summary><b>With <code>curl | bash</code> the script exits without installing anything</b></summary>

Without an attached terminal the script cannot ask for confirmation, so it stops as a precaution. Add `-y`: `curl -fsSL <url> | bash -s -- -y`.

</details>

## 📄 License

Released under the [MIT](LICENSE) license: use it, modify it and share it freely.
