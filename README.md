<div align="center">

# 🧪 Linux Sandbox

**From a fresh Linux install to a networking and diagnostics sandbox, with a single command. Debian, Ubuntu, Fedora, Arch, Alpine. VM, container or bare metal.**

![Debian](https://img.shields.io/badge/Debian-12%20%7C%2013-A81D33?logo=debian&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Ubuntu-22.04%20%7C%2024.04%20%7C%2026.04-E95420?logo=ubuntu&logoColor=white)
![Fedora](https://img.shields.io/badge/Fedora-44%20%7C%2045-51A2DA?logo=fedora&logoColor=white)
![Arch Linux](https://img.shields.io/badge/Arch%20Linux-rolling-1793D1?logo=archlinux&logoColor=white)
![Alpine Linux](https://img.shields.io/badge/Alpine-3.24%20%7C%203.25-0D597F?logo=alpinelinux&logoColor=white)
![VM](https://img.shields.io/badge/VM-any%20hypervisor-informational)
![LXC](https://img.shields.io/badge/LXC-Proxmox%20%7C%20LXD%20%7C%20Incus-E57000?logo=linuxcontainers&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-script-4EAA25?logo=gnubash&logoColor=white)
[![Tests](https://github.com/KonjikiNoYami1991/Sandbox/actions/workflows/tests.yml/badge.svg)](https://github.com/KonjikiNoYami1991/Sandbox/actions/workflows/tests.yml)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

🇬🇧 **English** · 🇮🇹 [Italiano](README.it.md)

</div>

---

A bash script that takes a **freshly installed Linux system** (Debian, Ubuntu, Fedora, Arch Linux or Alpine Linux) and turns it into a ready-to-use **sandbox**. Inside you get networking tools, bandwidth tests, system diagnostics and everyday command-line utilities.

It doesn't matter where the system runs: a **virtual machine** (Proxmox VE, VMware, Hyper-V, VirtualBox, KVM/libvirt, any cloud), an **LXC container** (Proxmox VE, LXD, Incus, plain LXC), **WSL**, a **Docker/Podman** container or a **physical machine**. The script detects the distribution and the environment by itself: it uses the right package manager (`apt`, `dnf`, `pacman` or `apk`) with the right package names, and adapts its hints (for example how to add memory or disk space) to where it runs.

You create the machine or container however you like: the script only takes care of what goes inside it.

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
- [Environment notes](#-environment-notes)
- [Troubleshooting](#-troubleshooting)
- [How it is tested](#-how-it-is-tested)
- [License](#-license)

## ✨ Features

- 🚀 **One command and you're done**: download and run it straight from the system's shell.
- 🌍 **Runs anywhere**: VM, LXC container, WSL, Docker or bare metal, on Debian, Ubuntu, Fedora, Arch Linux and Alpine Linux; distribution and environment are detected automatically.
- 🧭 **Guided programs**: `sandbox-menu` and its commands do the common jobs step by step (is the connection healthy? why can't I reach that host? how fast is the NAS?), showing every command they run and explaining the result, in English or Italian. No need to know the tools first.
- 🧩 **Modular**: packages are split into groups; install only the ones you need.
- 🛡️ **Forgiving**: if a package doesn't exist in your distribution or release, it is skipped with a warning and the installation carries on.
- 🔏 **Verified download**: the Ookla archive is installed only if its SHA-256 checksum matches the one in the script.
- 🔁 **Re-runnable**: you can run it again safely, for example to add a group later.
- 🪶 **Lightweight**: no Docker, no network-facing services, installs with `--no-install-recommends`.
- 👀 **Always shows what it's doing**: live progress line with spinner, percentage, elapsed time and the package being processed; `-v` for the full package manager output.
- 🕒 **Timestamped**: every line shows date and time in your real local time zone, detected automatically.
- ⏱️ **Never hangs**: commands that could stall have a time limit, and the script moves on.
- 📝 **Traceable**: every step is logged to `/var/log/setup-sandbox.log`.

## 📋 Requirements

| Requirement | Details |
|-------------|---------|
| System | Debian 12/13 · Ubuntu 22.04/24.04/26.04 LTS · Fedora 44/45 · Arch Linux · Alpine Linux 3.24/3.25. Derivatives (e.g. Linux Mint, Pop!_OS, Raspberry Pi OS, Rocky/AlmaLinux, Manjaro, EndeavourOS) usually work, with a warning |
| Environment | Any: virtual machine (any hypervisor or cloud), LXC/LXD/Incus container (privileged or unprivileged), WSL 2, Docker/Podman container, physical machine |
| User | `root` (or `sudo`) |
| Network | Internet access to download packages |
| Resources | 1 vCPU · RAM: 1 GB minimum, **2 GB recommended** (plus some swap) · disk: 4 GB minimum, **8 GB recommended** |

## ⚡ Quick install

Open a `root` shell on the system and run the command below. How to get the shell depends on where it runs:

| Where | Root shell |
|-------|-----------|
| VM, physical machine, WSL | log in (console or `ssh`), then `sudo -i` (or `su -`) |
| Proxmox VE LXC container | `pct enter <CTID>` from the host, or the Proxmox console |
| LXD / Incus container | `incus exec <name> -- bash` (LXD: `lxc exec <name> -- bash`) |
| Docker / Podman container | `docker exec -it <name> bash` |

Then run the command for your distribution. It makes sure `curl` is there (it may be missing from minimal images), downloads the script and runs it. Before installing anything, the script shows the selected groups and asks for confirmation.

**Debian / Ubuntu**

```bash
apt-get update && apt-get install -y curl && bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh)
```

**Fedora**

```bash
dnf install -y curl && bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh)
```

**Arch Linux** (`curl` is already part of the base system)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh)
```

**Alpine Linux** (the script needs `bash`, which Alpine doesn't ship by default)

```bash
apk add bash curl && bash -c 'bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh)'
```

For a fully unattended installation, append the options at the end:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh) -y --timezone Europe/London
```

> [!TIP]
> Running a script downloaded from the internet requires trust. If you prefer, download it and read it before running it: the section below shows how.

## 📦 Other ways to install

<details>
<summary><b>With the classic pipe (<code>curl | bash</code>)</b></summary>

Options go after `-s --`:

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh | bash -s -- -y
```

</details>

<details>
<summary><b>Download, review, run</b></summary>

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh -o setup-sandbox.sh
```

```bash
less setup-sandbox.sh
```

```bash
chmod +x setup-sandbox.sh && ./setup-sandbox.sh
```

</details>

<details>
<summary><b>As a normal user with <code>sudo</code></b></summary>

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh -o setup-sandbox.sh
```

```bash
sudo bash setup-sandbox.sh
```

</details>

<details>
<summary><b>From the host, without entering the container</b></summary>

Download the script on the host, then copy it into the container and run it.

Proxmox VE (replace `<CTID>` with the container ID):

```bash
pct push <CTID> setup-sandbox.sh /root/setup-sandbox.sh --perms 755
```

```bash
pct exec <CTID> -- /root/setup-sandbox.sh -y
```

LXD / Incus (replace `<name>` with the container name; with LXD use `lxc` instead of `incus`):

```bash
incus file push setup-sandbox.sh <name>/root/setup-sandbox.sh --mode 755
```

```bash
incus exec <name> -- /root/setup-sandbox.sh -y
```

Docker / Podman:

```bash
docker cp setup-sandbox.sh <name>:/root/setup-sandbox.sh
```

```bash
docker exec <name> bash /root/setup-sandbox.sh -y
```

</details>

<details>
<summary><b>On a new VM, with cloud-init</b></summary>

On cloud images (and on Proxmox VE VMs with cloud-init), the script can run at first boot. Add this to the `user-data`:

```yaml
#cloud-config
runcmd:
  - [bash, -c, "curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh | bash -s -- -y"]
```

The output ends up in `/var/log/cloud-init-output.log`, and the full log in `/var/log/setup-sandbox.log`.

</details>

<details>
<summary><b>By cloning the repository</b></summary>

Install `git` first (`apt-get install -y git`, `dnf install -y git`, `pacman -S --needed git` or `apk add git`), then:

```bash
git clone https://github.com/KonjikiNoYami1991/Sandbox.git
```

```bash
cd Sandbox && ./setup-sandbox.sh
```

</details>

## 🔄 Updating

To update everything (script, `speedtest-menu`, city commands, helper commands), run the installation command again. Packages already installed are skipped, so it takes a few seconds:

```bash
bash <(curl -fsSL "https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh?nocache=$(date +%s)") -y --skip-upgrade
```

The `?nocache=...` part avoids getting a copy cached by GitHub for up to 5 minutes after an update. The first line of the output shows the version you are running.

## 🧰 What gets installed

| Group | Purpose | Packages |
|-------|---------|----------|
| `base` | System foundations, **always included** | ca-certificates, gnupg, apt-transport-https, lsb-release, locales, tzdata, sudo, bash-completion, less, man-db, file, bc, whiptail |
| `network` | Network diagnostics and analysis | net-tools, iproute2, iputils-ping, iputils-tracepath, iputils-arping, traceroute, mtr-tiny, bind9-dnsutils, ldnsutils, whois, netcat-openbsd, socat, telnet, ethtool, ipcalc, sipcalc, nmap, tcpdump, tshark, arp-scan, fping, hping3, ngrep, snmp, wireguard-tools |
| `bandwidth` | Speed tests and traffic monitoring | speedtest-cli, iperf3, iperf, nload, iftop, bmon, nethogs, vnstat + Ookla Speedtest CLI |
| `web` | Downloads, HTTP and remote connections | curl, wget, httpie, aria2, openssl, openssh-client, lftp |
| `system` | System monitoring and debugging | htop, btop, atop, sysstat, lsof, strace, psmisc, procps, pciutils, usbutils, iotop, ncdu, tree, dmidecode, lshw, stress-ng |
| `storage` | Network shares, disk speed and disk health | smbclient, cifs-utils, smartmontools, fio, hdparm, nvme-cli, lsscsi, parted, util-linux, rclone |
| `tools` | Editors, terminal and archives | vim, nano, tmux, screen, git, jq, rsync, zip, unzip, p7zip-full, xz-utils, zstd, ripgrep, fzf, mc, pv |
| `dev` | Scripting and compiling | python3, python3-pip, python3-venv, build-essential |

The names above are Debian's and Ubuntu's. On **Fedora**, **Arch Linux** and **Alpine Linux** the script installs the same tools under their own names (e.g. `bind-utils`, `bind` or `bind-tools` for `dig`; `wireshark-cli` instead of `tshark`): run `./setup-sandbox.sh --list` on the system to see them. On **Ubuntu 26.04** `p7zip-full` no longer exists and `7zip` is installed in its place. Every supported release is installed from scratch by the [automatic tests](https://github.com/KonjikiNoYami1991/Sandbox/actions/workflows/tests.yml), which fail if a package is skipped. A few tools don't exist everywhere: `sipcalc` is not in the Arch repositories, `hping3` is not in Alpine's; `ipcalc` and `nmap` cover most of the same needs.

Besides the packages, the script:

- 📶 installs the **official Ookla Speedtest client** as `speedtest-ookla`, in `/usr/local/bin`. The different name avoids a clash with the distribution's `speedtest-cli`, so you get both;
- 🎛️ adds **`speedtest-menu`**, an interactive speed test: choose area, city and server from menus, without typing, like on the website. Each main city also has its own command, e.g. `speedtest-milan`, `speedtest-frankfurt`, `speedtest-new-york`;
- 🔎 adds the **`speedtest-find`** command, which searches Speedtest servers in any city or country, e.g. `speedtest-find Frankfurt`;
- 🧭 adds the **guided programs**: `sandbox-menu` and the commands `sandbox-internet`, `sandbox-host`, `sandbox-dns`, `sandbox-web`, `sandbox-lan`, `sandbox-nas`, `sandbox-disk` and `sandbox-traffic`. They use the installed tools for you, show each command and explain the result (see the [Tools guide](docs/TOOLS.md#-guided-programs));
- 🧾 adds the **`sandbox-info`** command, which summarises the environment (VM, container, WSL or physical machine), OS, resources, IP addresses, gateway and DNS;
- 📊 starts **vnStat**, which begins collecting network traffic statistics (where systemd or OpenRC is running);
- 🏠 makes sure every new shell has the `HOME` variable set (see [Environment notes](#-environment-notes));
- 🌐 generates the `en_US.UTF-8` locale if it is missing, without touching the one already configured (on Fedora through `glibc-langpack-en`; not needed on Alpine, whose musl libc has UTF-8 built in).

> [!NOTE]
> You can see the groups and package names for the distribution you're on at any time with `./setup-sandbox.sh --list`.

## 🔧 Options

| Option | Description |
|--------|-------------|
| `-y`, `--yes` | Do not ask for confirmation |
| `-v`, `--verbose` | Show the full package manager output instead of the progress line |
| `--skip-upgrade` | Skip the full system upgrade. Ignored on Arch Linux, where installing without upgrading (a "partial upgrade") is not supported |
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
- without options, if the system is still on UTC (as fresh templates and cloud images are), the zone is detected from your public IP address through `ipinfo.io`, with `ipapi.co` as fallback, and set on the system;
- with `--keep-timezone` the system zone is kept and no external service is contacted.

> [!NOTE]
> Automatic detection sends a request from the system to `ipinfo.io` (or `ipapi.co`), which see your public IP address. If you'd rather avoid it, use `--timezone` or `--keep-timezone`.

**Without a terminal** (for example with `pct exec`, `docker exec` without `-t`, or cloud-init), the progress line is replaced by a status line every 15 seconds.

## 🏁 First steps in the sandbox

| Command | What it does |
|---------|--------------|
| `sandbox-menu` | **Start here**: menu of the guided programs, which explain what they do |
| `sandbox-internet` | Checks the connection step by step and says where the problem is |
| `sandbox-host <host> [port]` | Explains why a host or a service cannot be reached |
| `sandbox-info` | System overview: environment, OS, resources, network |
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
| `smbclient -L //<nas> -U <user>` | List the shares of a NAS or a Windows PC |
| `fio`, `smartctl -a /dev/sda` | Disk speed and disk health |
| `snmpwalk`, `wg` | SNMP queries and WireGuard tunnels |

📖 For all the tools, with practical commands, speed-test servers, public iperf3 servers and step-by-step troubleshooting recipes, see the **[Tools guide](docs/TOOLS.md)**.

## 🐧 Environment notes

The installation is the same everywhere; what changes is what the tools can see.

**Virtual machines** (Proxmox VE, VMware, Hyper-V, VirtualBox, KVM, cloud)

- The VM has its own kernel, so every tool works fully, `iotop`, `ethtool` and `lspci` included. The hardware they see is the virtual one: `ethtool` shows the speed of the virtual NIC (e.g. `virtio_net`), not of the physical link.
- On Ubuntu the network interface is usually called `ens18`, `enp0s3` or similar, not `eth0`: check with `ip -br a`.
- **Snapshots**: take one before experimenting, from the hypervisor (Proxmox VE: `qm snapshot <VMID> clean`, rollback with `qm rollback <VMID> clean`).

**LXC containers** (Proxmox VE, LXD, Incus)

- **Unprivileged containers**: the networking tools (`ping`, `tcpdump`, `nmap`, `tshark`) work inside the container's network namespace. Tools that read the host's hardware or kernel, such as `iotop`, `lspci` or some `ethtool` options, may show partial data or return errors: this is a container limitation, not a script issue.
- **Snapshots**: Proxmox VE: `pct snapshot <CTID> clean` and `pct rollback <CTID> clean`; Incus: `incus snapshot create <name> clean` and `incus snapshot restore <name> clean`.

**Docker / Podman**

- Images usually run without systemd: vnStat is installed but its service is not started (run `vnstatd -d` by hand if you need it).
- Raw-socket tools (`ping`, `tcpdump`, `nmap -sS`, `arp-scan`) need the right capabilities: start the container with `--cap-add=NET_RAW --cap-add=NET_ADMIN`, or with `--network host` to see the host's network.
- Changes are lost when the container is recreated: commit it to an image (`docker commit`) if you want to keep the sandbox.

**WSL 2**

- WSL runs behind a virtual NAT by default: scans and captures see the WSL network, not your LAN. With [mirrored networking](https://learn.microsoft.com/en-us/windows/wsl/networking#mirrored-mode-networking) (`networkingMode=mirrored` in `.wslconfig`) it shares the Windows interfaces.

**Distribution notes**

| Distribution | Package manager | Good to know |
|--------------|-----------------|--------------|
| Debian, Ubuntu | `apt` | On Ubuntu many tools live in `universe` (see [Troubleshooting](#-troubleshooting)). Packages are installed without "recommends", to keep the system small. |
| Fedora | `dnf` | Installs without weak dependencies. `wget` and `iotop` are provided by `wget2-wget` and `iotop-c`. On Rocky Linux, AlmaLinux and RHEL most tools are in [EPEL](https://docs.fedoraproject.org/en-US/epel/): `dnf install epel-release` first. |
| Arch Linux | `pacman` | The system is always upgraded with the packages (Arch doesn't support partial upgrades). On a fresh container the script initialises the pacman keyring (`pacman-key --init` and `--populate archlinux`) and updates `archlinux-keyring` first. The official Docker image leaves out man pages and locale files. |
| Alpine Linux | `apk` | Needs `bash` to run (`apk add bash`). Most tools are in the `community` repository: the script warns if it's disabled. Services use OpenRC (`rc-update`, `rc-service`); vnStat's service is `vnstatd`. No locales to generate: musl has UTF-8 built in. |

**Everywhere**

- **`HOME` missing**: a shell opened from the host of a container (`pct enter`, `lxc-attach`, some `docker exec` setups) may start without the `HOME` variable. Programs that keep their settings in the home folder then misbehave: Ookla's CLI, for example, crashes with `basic_string::_M_construct null not valid`. The script fixes this permanently: it adds `/etc/profile.d/sandbox-home.sh` for login shells and a marked block at the end of `/etc/bash.bashrc` for interactive shells. Both set `HOME` only when it is missing, from the user database (`/root` for root). The change applies from the next shell you open, and does nothing where `HOME` is already set. To undo it, delete that file and the block between the `sandbox: HOME` markers (`proxmox-lxc-sandbox: HOME` in versions before 1.5.0, replaced automatically when you update).
- **iperf3**: to measure bandwidth you need an iperf3 server at the other end of the link, started with `iperf3 -s`.

## 🩺 Troubleshooting

<details>
<summary><b>You see <code>[WARN] Not available on this release, skipped: ...</code></b></summary>

Some packages don't exist in your distribution or release, or have been renamed. The script skips them and completes the rest of the installation. If you need an equivalent package, add it with `EXTRA_PACKAGES`.

On **Ubuntu**, many of these tools live in the `universe` repository. If a lot of packages are skipped, enable it and run the script again:

```bash
add-apt-repository -y universe
```

On **Alpine**, the same goes for the `community` repository: remove the `#` in front of its line in `/etc/apk/repositories`, then run the script again. On **Rocky Linux, AlmaLinux or RHEL**, enable EPEL: `dnf install -y epel-release`.

</details>

<details>
<summary><b>Out of memory: <code>killed</code>, exit code 137, <code>unexpected end of file or stream</code></b></summary>

Unpacking large packages, like `libwireshark` (over 130 MB), can exhaust the memory of a small VM or container. The kernel then kills the process: the step fails with exit code **137**, and dpkg may report `unexpected end of file or stream`, because the decompressor was killed halfway through. The script recognises this, stops and shows the commands to fix it **for the environment it detected**. Add memory, then run the script again: it completes the interrupted installation by itself.

| Where | How to add memory |
|-------|-------------------|
| Proxmox VE LXC | on the host: `pct set <CTID> --memory 2048 --swap 1024` (no restart needed) |
| Proxmox VE VM | on the host: `qm set <VMID> --memory 2048`, then restart the VM (or add swap inside it) |
| LXD / Incus | on the host: `incus config set <name> limits.memory 2GiB` |
| Other VMs | raise the RAM in the hypervisor settings, or add swap inside the VM (below) |
| Docker / Podman | recreate the container with `--memory 2g --memory-swap 3g` |
| WSL 2 | in `%UserProfile%\.wslconfig`, under `[wsl2]`: `memory=4GB` and `swap=2GB`, then `wsl --shutdown` |

Adding 1 GB of swap inside a VM or a physical machine (on ext4; not in containers):

```bash
fallocate -l 1G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
```

To confirm that it was the out-of-memory killer, look at the kernel log (inside a VM, or on the host for a container):

```bash
journalctl -k --since "1 hour ago" | grep -iE 'oom|killed process'
```

</details>

<details>
<summary><b>Not enough disk space / <code>No space left on device</code></b></summary>

Before installing, the script compares the space the packages need with the free space and stops if it is not enough (on Debian and Ubuntu, where apt reports it in advance; `dnf`, `pacman` and `apk` check it by themselves). If you see `error processing archive ... (--unpack)` or `No space left on device`, the disk is full. Check it with `df -h /`, get more space, then run the script again:

| Where | How to enlarge the disk |
|-------|-------------------------|
| Proxmox VE LXC | on the host: `pct resize <CTID> rootfs +4G` (immediate) |
| Proxmox VE VM | on the host: `qm resize <VMID> scsi0 +4G`, then inside the VM grow partition and filesystem |
| LXD / Incus | on the host: `incus config device override <name> root size=16GiB` |
| Other VMs | enlarge the virtual disk in the hypervisor, then inside the VM grow partition and filesystem |
| Docker / Podman | free space on the host, e.g. `docker system prune` |

Growing partition and filesystem inside a VM (check device names with `lsblk`; `growpart` is in the `cloud-guest-utils` package):

```bash
growpart /dev/sda 1 && resize2fs /dev/sda1
```

With LVM (the default on Ubuntu Server) grow the logical volume and its filesystem in one go instead:

```bash
lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
```

</details>

<details>
<summary><b>The script stops with <code>[FAIL]</code></b></summary>

The script shows the package manager's error lines right below the `[FAIL]` line. If an installation fails, it clears the package cache and retries once, which also fixes damaged downloads; on Debian and Ubuntu it also repairs the package system first (`dpkg --configure -a` and `apt-get -f install`). On Debian and Ubuntu, at start-up it also repairs packages left half-installed, damaged or with missing dependencies by an earlier run, and at the end it checks the package system again: if something is still wrong, it ends with **Sandbox ready, with warnings** instead of **Sandbox ready!** The full details are in the log:

```bash
tail -n 50 /var/log/setup-sandbox.log
```

The most common cause is a network or DNS problem. Check that the package mirror answers, e.g. `ping -c 3 deb.debian.org`, `archive.ubuntu.com`, `mirrors.fedoraproject.org`, `geo.mirror.pkgbuild.com` (Arch) or `dl-cdn.alpinelinux.org`.

On **Arch Linux**, `signature is unknown trust` or `invalid or corrupted package (PGP signature)` mean an outdated keyring: run `pacman -Sy --needed archlinux-keyring`, then the script again.

</details>

<details>
<summary><b>The Ookla Speedtest download fails, or <code>wrong checksum</code></b></summary>

The script tries the newest version first and then the previous one. An archive whose SHA-256 checksum differs from the one written in the script is discarded and never installed: if it happens on every run, the script probably needs an update. The rest of the installation continues anyway, and `speedtest-cli` is still available. You can try again later by re-running the script with `--skip-upgrade --only bandwidth`.

</details>

<details>
<summary><b>It looks stuck</b></summary>

Watch the progress line: if the timer is still counting, the script is working. Some steps, like the system upgrade on a fresh system, can take several minutes. To see exactly what the package manager is doing, run it with `-v`, or follow the log from a second shell:

```bash
tail -f /var/log/setup-sandbox.log
```

</details>

<details>
<summary><b>With <code>curl | bash</code> the script exits without installing anything</b></summary>

Without an attached terminal the script cannot ask for confirmation, so it stops as a precaution. Add `-y`: `curl -fsSL <url> | bash -s -- -y`.

</details>

## ✅ How it is tested

Every change to the repository runs these [automatic tests](https://github.com/KonjikiNoYami1991/Sandbox/actions/workflows/tests.yml) on GitHub:

| Test | What it checks |
|------|----------------|
| ShellCheck | The script and the tests have no syntax errors or common shell mistakes |
| Install on each release | A full installation from scratch in a container of Debian 12/13, Ubuntu 22.04/24.04/26.04, Fedora 44/45, Arch Linux and Alpine 3.24/3.25. It fails if a package is skipped, a step fails or a command shown in the [Tools guide](docs/TOOLS.md) is missing |
| Ookla checksums | The archives on Ookla's site still match the checksums written in the script |
| speedtest-menu | The menu reads results and errors correctly, with a simulated client |
| Guided programs | `sandbox-internet`, `sandbox-host`, `sandbox-dns` and the others give the right verdict in simulated situations: healthy line, broken DNS, line down, packet loss, closed or filtered port |
| Real speed test | One real test through `speedtest-menu`, the guided programs against the real network, plus a check of the guide's reference servers. Informational: it depends on Ookla's servers, so it never blocks a change |

To run them yourself you need `shellcheck`, `jq` and Docker:

```bash
shellcheck setup-sandbox.sh tests/*.sh && tests/speedtest-menu.sh && tests/sandbox-menu.sh
```

```bash
tests/install.sh debian:13
```

What the tests cannot cover: they run in Docker containers, so services (vnStat), real LXC containers, VMs, WSL and the tools that need real hardware are not exercised.

## 📄 License

Released under the [MIT](LICENSE) license: use it, modify it and share it freely.
