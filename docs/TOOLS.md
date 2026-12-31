<div align="center">

# 🧰 Tools guide

**Practical commands for every tool installed by Linux Sandbox.**

🇬🇧 **English** · 🇮🇹 [Italiano](TOOLS.it.md) · ⬅️ [Back to README](../README.md)

</div>

---

> [!IMPORTANT]
> Scan, sniff and stress-test **only networks and hosts you own or are allowed to test**. Tools like `nmap`, `hping3` and `tcpdump` are legitimate diagnostic tools, but using them against third parties may be illegal.

The examples use `eth0`, the usual interface name in LXC and Docker containers. In a VM or on a physical machine it is often called `ens18`, `enp0s3` or similar: find yours with `ip -br a`. Replace `eth0`, `192.168.1.0/24` and the other example values with your own.

## 📑 Contents

- [Guided programs](#-guided-programs)
- [Speed tests](#-speed-tests)
  - [Interactive speed test](#interactive-speed-test-speedtest-menu)
  - [Ookla Speedtest CLI](#ookla-speedtest-cli-speedtest-ookla)
  - [speedtest-cli](#speedtest-cli)
  - [Finding servers anywhere](#finding-servers-anywhere-speedtest-find)
  - [Reference servers](#reference-servers)
  - [iperf3](#iperf3)
- [Interfaces, addresses and routes](#-interfaces-addresses-and-routes)
- [Connectivity and path](#-connectivity-and-path)
- [DNS and domains](#-dns-and-domains)
- [Network discovery](#-network-discovery)
- [Packet capture](#-packet-capture)
- [Ports, sockets and raw connections](#-ports-sockets-and-raw-connections)
- [Traffic monitoring](#-traffic-monitoring)
- [HTTP, TLS and downloads](#-http-tls-and-downloads)
- [SNMP and WireGuard](#️-snmp-and-wireguard)
- [Disks, shares and storage](#-disks-shares-and-storage)
- [System monitoring and debugging](#-system-monitoring-and-debugging)
- [Terminal and file utilities](#-terminal-and-file-utilities)
- [Troubleshooting recipes](#-troubleshooting-recipes)
- [Sources](#-sources)

---

## 🧭 Guided programs

You don't have to know the commands. These programs do the most common jobs for you, step by step. Each one:

- says in plain words what it is about to check and why;
- shows the **exact command** it runs, so you learn it and can repeat it by hand;
- explains what the result means, with a verdict: `[ OK ]`, `[ !! ]` (attention) or `[FAIL]`;
- ends with a summary and the list of the commands it used.

They are ordinary commands: type the name from any folder.

```bash
sandbox-menu
```

| Command | The question it answers | What it checks |
|---------|-------------------------|----------------|
| `sandbox-menu` | Where do I start? | Menu with all the programs below, plus the speed test and the system overview |
| `sandbox-internet` | Is the connection healthy? Where is the problem? | Default route, gateway, internet by address, DNS, a website; optionally the quality of the whole path |
| `sandbox-host 192.168.1.10 443` | Why can't I reach this host or service? | Name, route, ping, ARP on the local network, the port (open, refused or filtered), the path |
| `sandbox-dns example.com` | Do names work, and how fast? | Your DNS compared with three public ones: answers and response times |
| `sandbox-web https://example.com` | Does a website answer? | Time of each phase of the request, HTTP status, certificate and days until it expires |
| `sandbox-lan` | Which devices are on my network? | Scan of your own network: address, MAC and maker of each device |
| `sandbox-nas 192.168.1.20` | Is the NAS reachable, and how fast is it? | Ping, file services (SMB, NFS, SSH), list of the shares, network speed with iperf3, speed of a mounted share |
| `sandbox-disk` | What disks are there, are they healthy, how fast are they? | Disks and partitions, free space, SMART health, read and write speed of a folder |
| `sandbox-traffic` | Who is using the network? | Traffic over time (vnStat), then live by connection or by program |

Without arguments they ask for what they need (which host, which folder), suggesting a default. Options, to put before the arguments:

| Option | What it does |
|--------|--------------|
| `-n`, `--dry-run` | Shows and explains the commands **without running them**: good for learning, or to see what a program would do |
| `-y`, `--yes` | Does not ask before the longer or heavier steps, and uses the defaults: handy in scripts |
| `--lang it` / `--lang en` | Language of the explanations. The default is the system's language; the menu has an entry to switch, and remembers it |
| `-h`, `--help` | Short help |

An example, with the explanations in Italian and nothing executed:

```bash
sandbox-host --lang it --dry-run 192.168.1.10 443
```

> [!NOTE]
> The programs only read and measure: they change nothing on the system or on the network. Two write a temporary file, which they delete at the end: `sandbox-disk` and `sandbox-nas`, when you ask them to measure the speed of a folder (256 MB). `sandbox-lan` scans the network you are connected to: use it only on networks that are yours or that you are allowed to test.

Re-running the setup script updates the programs.

---

## 📶 Speed tests

### Interactive speed test: `speedtest-menu`

The easiest way to run a speed test, like on the website, **without typing commands**: everything is chosen from menus, with the arrow keys and Enter.

```bash
speedtest-menu
```

| Menu entry | What it does |
|------------|--------------|
| Quick test | Test against the best server, chosen automatically by Ookla |
| Nearby servers | List of the servers closest to you, pick one |
| Italy / Europe / Americas / Asia, Oceania, Africa | Choose a city, then one of its servers |
| Search a city or provider | For places not in the lists (the only entry where you type) |
| Results history | Your last 30 results: date, server, download, upload, ping |
| Which server should I choose? | Short guide, see [How to choose](#reference-servers) |

How it works:

1. Choose an area, then a city: the menu downloads the list of servers **active right now** in that city, from the same public search used by speedtest.net, so it never goes out of date.
2. Choose a server: the test starts and shows the server in use and one live line for each phase (ping, download, upload) with the current value and the percentage.
3. At the end you get a summary box (download, upload, ping, packet loss), and the result is saved to the history. Press Enter to go back to the menu and test another server.

The first time, the menu asks you to accept Ookla's license and privacy policy (Yes/No). The history is kept in `~/.local/share/speedtest-menu/history.csv`, which you can open in a spreadsheet.

**One command per city.** To skip the first menus, every city in the lists also has its own command, which opens its servers directly:

| Area | Commands |
|------|----------|
| 🇮🇹 Italy | `speedtest-milan` · `speedtest-rome` · `speedtest-turin` · `speedtest-bologna` · `speedtest-florence` · `speedtest-naples` · `speedtest-venice` · `speedtest-genoa` · `speedtest-padua` · `speedtest-verona` · `speedtest-bari` · `speedtest-palermo` · `speedtest-catania` · `speedtest-cagliari` |
| 🇪🇺 Europe | `speedtest-frankfurt` · `speedtest-munich` · `speedtest-berlin` · `speedtest-amsterdam` · `speedtest-paris` · `speedtest-london` · `speedtest-madrid` · `speedtest-barcelona` · `speedtest-zurich` · `speedtest-vienna` · `speedtest-brussels` · `speedtest-warsaw` · `speedtest-prague` · `speedtest-stockholm` · `speedtest-lisbon` |
| 🌎 Americas | `speedtest-new-york` · `speedtest-los-angeles` · `speedtest-chicago` · `speedtest-miami` · `speedtest-toronto` · `speedtest-sao-paulo` · `speedtest-mexico-city` |
| 🌏 Asia, Oceania, Africa | `speedtest-tokyo` · `speedtest-singapore` · `speedtest-hong-kong` · `speedtest-mumbai` · `speedtest-dubai` · `speedtest-sydney` · `speedtest-johannesburg` |

> [!TIP]
> **Which one to choose?** Start with your own city, or the nearest one: test first your provider's server, then another provider's. Then try a big European hub (`speedtest-milan`, `speedtest-frankfurt`, `speedtest-amsterdam`) to see international performance. Distant cities (`speedtest-new-york`, `speedtest-tokyo`) show long-distance routes: lower speeds and higher latency are normal there.

Re-running the setup script updates `speedtest-menu` and regenerates the city commands.

### Ookla Speedtest CLI (`speedtest-ookla`)

The official client from Ookla, the company behind speedtest.net. The script installs it as `speedtest-ookla`, so it does not clash with the distribution's `speedtest-cli`.

**First run.** Ookla asks you to accept its license and privacy terms. Accept them once by passing both flags. The acceptance is then remembered for that user, so later runs don't ask again:

```bash
speedtest-ookla --accept-license --accept-gdpr
```

| Command | What it does |
|---------|--------------|
| `speedtest-ookla` | Test against the server Ookla picks automatically, usually the closest one |
| `speedtest-ookla -L` | List the nearby servers with their IDs |
| `speedtest-ookla -s 7839` | Test against a specific server ID |
| `speedtest-ookla -o speedtest.example.net` | Test against a server by host name |
| `speedtest-ookla --selection-details` | Show how the server was chosen (latency of each candidate) |
| `speedtest-ookla -I eth0` | Use a specific network interface |
| `speedtest-ookla -i 192.168.1.50` | Use a specific source IP address |
| `speedtest-ookla -u Mbps` | Fixed output unit (`bps`, `kbps`, `Mbps`, `Gbps`, `B/s`, `kB/s`, `MB/s`, `GB/s`) |
| `speedtest-ookla -a` | Automatic unit, decimal bits (Mbps, Gbps...); `-A` for bytes, `-b` and `-B` for binary prefixes |
| `speedtest-ookla -P 0` | Number of decimals, from 0 to 8 (default 2) |
| `speedtest-ookla -p no` | No progress bar, cleaner output for logs |
| `speedtest-ookla -f json-pretty` | JSON output, readable |
| `speedtest-ookla -f csv --output-header` | CSV output with header, handy for spreadsheets |

> [!NOTE]
> Ookla's CLI keeps its settings in `~/.config/ookla` and crashes with `basic_string::_M_construct null not valid` when the `HOME` variable is not set, which can happen in a shell opened from the host of a container (`pct enter`, `lxc-attach`). The `speedtest-ookla` command installed by the script sets `HOME` automatically. With an older installation, run it as `HOME=/root speedtest-ookla`, or re-run the setup script.

Other formats for `-f`: `human-readable` (default), `csv`, `tsv`, `json`, `jsonl`, `json-pretty`.

Useful one-liners:

```bash
# Download, upload and latency only, in Mbps
speedtest-ookla -f json | jq '{down_mbps: (.download.bandwidth*8/1e6), up_mbps: (.upload.bandwidth*8/1e6), ping_ms: .ping.latency}'
```

```bash
# Append a CSV line to a file, e.g. from cron
speedtest-ookla -f csv >> ~/speedtest-history.csv
```

```bash
# Run the same test against three servers, one after another
for id in 7839 4302 27363; do speedtest-ookla -s "$id" -p no; done
```

> [!TIP]
> The result link printed at the end (`Result URL`) opens the test on speedtest.net and can be shared.

### speedtest-cli

The open-source Python client, from the distribution repositories. It is also available as `speedtest`, so on this sandbox `speedtest` is the Python client and `speedtest-ookla` is the official one.

| Command | What it does |
|---------|--------------|
| `speedtest-cli` | Test against the best server |
| `speedtest-cli --simple` | Only ping, download and upload |
| `speedtest-cli --list` | The servers nearest to you (about 100), sorted by distance, with IDs |
| `speedtest-cli --list \| grep -i vodafone` | Filter the nearby servers by provider or city |
| `speedtest-cli --server 7839` | Test against a specific server ID |
| `speedtest-cli --no-upload` | Download only |
| `speedtest-cli --bytes` | Results in bytes instead of bits |
| `speedtest-cli --secure` | Use HTTPS to talk to the servers |
| `speedtest-cli --share` | Generate a shareable result image |
| `speedtest-cli --json` | JSON output |

> [!NOTE]
> Server IDs are the same for both clients: an ID found with one works with the other. On fast connections, from several hundred Mbps upwards, the Python client may underestimate the speed. For gigabit lines, trust `speedtest-ookla`.

### Finding servers anywhere: `speedtest-find`

`speedtest-ookla -L` and `speedtest-cli --list` only show the servers **near you**. To find servers in another city or country, use `speedtest-find`, a small command added by the script. It uses the same public server search as the speedtest.net website:

| Command | What it does |
|---------|--------------|
| `speedtest-find Frankfurt` | Servers in Frankfurt, with ID, provider and host |
| `speedtest-find -n 50 Tokyo` | Up to 50 results (default 20, max 100) |
| `speedtest-find Vodafone` | Search by provider name |
| `speedtest-find --json London` | Raw JSON answer, for scripts |

```text
ID      PROVIDER                       LOCATION                 COUNTRY            HOST
10010   fdcservers.net                 Frankfurt                Germany            ...
```

Then test against the server you want with `speedtest-ookla -s <ID>`.

> [!TIP]
> Search by **city name in English** (Munich, Rome, Vienna) or by provider. Country names are not always matched.

### Reference servers

Server IDs change over time: servers are added, moved and retired. Always check them before relying on them:

```bash
speedtest-ookla -L
```

```bash
speedtest-find Milan
```

**Italy (examples).** The IDs below come from tests published by users on the Italian forum FibraClick, not from an official Ookla list. Some may not be reachable from every network. The ones marked ✓ were found in Ookla's public server search for their city on 28 December 2026; servers that were no longer there have been removed.

| City | Provider | ID |
|------|----------|----|
| Milan | TIM ✓ | `3667` |
| Milan | Fastweb ✓ | `7839` |
| Milan | Vodafone ✓ | `4302` |
| Milan | Wind Tre ✓ | `27363` |
| Milan | Iliad ✓ | `65035` |
| Rome | Vodafone ✓ | `11842` |
| Rome | Iliad ✓ | `65036` |

**Main countries (examples).** Collected from community lists, forum posts and provider pages: some are a few years old. The ones marked ✓ were found in Ookla's public server search on 28 December 2026, and those no longer listed have been removed (Vivo could not be checked, because São Paulo has more servers than one search returns). Check them with `speedtest-find <city>` before relying on them.

| Country | City | Provider | ID |
|---------|------|----------|----|
| 🇩🇪 Germany | Frankfurt | fdcservers.net ✓ | `10010` |
| 🇳🇱 Netherlands | Amsterdam | fdcservers.net ✓ | `9913` |
| 🇫🇷 France | Paris | fdcservers.net ✓ | `6027` |
| 🇬🇧 United Kingdom | London | Coreix ✓ | `8066` |
| 🇬🇧 United Kingdom | London | Structured Communications ✓ | `11445` |
| 🇨🇦 Canada | Toronto | Nexicom ✓ | `826` |
| 🇧🇷 Brazil | São Paulo | Claro ✓ | `18103` |
| 🇧🇷 Brazil | São Paulo | Vivo | `6696` |
| 🇧🇷 Brazil | São Paulo | ASAP Global Telecom ✓ | `7690` |
| 🇯🇵 Japan | Tokyo | IPA CyberLab 400G ✓ | `48463` |
| 🇸🇬 Singapore | Singapore | Singtel ✓ | `13623` |
| 🇸🇬 Singapore | Singapore | ViewQwest ✓ | `2054` |
| 🇮🇳 India | Mumbai | Airtel ✓ | `19081` |
| 🇦🇺 Australia | Sydney | Optus ✓ | `1267` |

For any other country or city, `speedtest-find` gives you the current list.

**How to choose:**

- **Your own provider's server** tells you whether you are getting the speed you pay for, and it is what the provider's support will ask you to use.
- **Another provider's server** shows how well your provider is interconnected with the rest of the internet. That is closer to real-world use.
- **A server abroad**, like Frankfurt, a major European exchange point, shows international performance.
- Run **at least three tests**, at different times of day, and compare.

### iperf3

Measures the raw throughput between two machines that you control, for example between two VMs or containers, between the sandbox and your NAS, or between two sites over a VPN. Unlike a speed test, it measures **your** network, not the internet.

On the receiving machine:

```bash
iperf3 -s
```

On the sandbox:

| Command | What it does |
|---------|--------------|
| `iperf3 -c 192.168.1.10` | 10-second TCP test, sandbox → server |
| `iperf3 -c 192.168.1.10 -R` | Reverse direction, server → sandbox |
| `iperf3 -c 192.168.1.10 --bidir` | Both directions at the same time |
| `iperf3 -c 192.168.1.10 -P 4` | 4 parallel streams, useful to saturate fast links |
| `iperf3 -c 192.168.1.10 -t 30` | 30-second test |
| `iperf3 -c 192.168.1.10 -u -b 500M` | UDP at 500 Mbit/s, reports jitter and packet loss |
| `iperf3 -c 192.168.1.10 -J` | JSON output |
| `iperf3 -c 192.168.1.10 -p 5202` | Different port (default `5201`) |

**Public iperf3 servers.** There are also public iperf3 servers on the internet. They are often busy, since many accept one test at a time, and their addresses change. Community-maintained lists:

- [iperf3serverlist.net](https://iperf3serverlist.net/), the most complete
- [R0GGER/public-iperf3-servers](https://github.com/R0GGER/public-iperf3-servers) on GitHub
- [iperf.fr - public servers](https://iperf.fr/iperf-servers.php)

Two examples, to be checked on those lists before use:

```bash
# HostKey, Milan (Italy), port 5201
iperf3 -c spd-itsrv.hostkey.com -p 5201
```

```bash
# Scaleway, Paris (France), ports 5200-5209
iperf3 -c ping.online.net -p 5201
```

If you see `the server is busy running a test`, wait a moment or try another port or server.

---

## 🔌 Interfaces, addresses and routes

| Command | What it does |
|---------|--------------|
| `ip -br a` | All interfaces and their addresses, one line each |
| `ip -br link` | Interface state (UP/DOWN) and MAC address |
| `ip r` | Routing table |
| `ip route get 1.1.1.1` | Which interface and gateway are used to reach an address |
| `ip -6 r` | IPv6 routing table |
| `ip neigh` | ARP/neighbour table |
| `ip -s link show eth0` | Interface counters: bytes, packets, errors, drops |
| `ifconfig` / `route -n` / `arp -n` / `netstat -rn` | Classic `net-tools` equivalents |
| `ethtool eth0` | Link speed and duplex (often limited inside a container; in a VM it shows the virtual NIC) |
| `ipcalc 192.168.1.0/24` | Network, broadcast and host range of a subnet |
| `sipcalc 192.168.1.0/24` | Same, with more detail; also supports IPv6 |
| `curl -s ifconfig.me` | Your public IPv4 address |
| `curl -s -6 ifconfig.me` | Your public IPv6 address, if any |

---

## 🧭 Connectivity and path

| Command | What it does |
|---------|--------------|
| `ping -c 4 1.1.1.1` | 4 ICMP echo requests |
| `ping -c 100 -i 0.2 1.1.1.1` | 100 pings every 0.2 s, quick packet loss check |
| `ping -M do -s 1472 1.1.1.1` | MTU test: 1472 + 28 header bytes = 1500 bytes, no fragmentation |
| `fping -a -g 192.168.1.0/24 2>/dev/null` | Which hosts on the subnet answer the ping |
| `fping -c 10 1.1.1.1 8.8.8.8 9.9.9.9` | Compare several targets in parallel |
| `mtr 1.1.1.1` | Live traceroute with loss and latency for every hop (`q` to quit) |
| `mtr -rwzc 100 1.1.1.1` | 100-cycle report with AS numbers, good for sharing with support |
| `traceroute 1.1.1.1` | Classic traceroute (UDP) |
| `traceroute -T -p 443 example.com` | TCP traceroute on port 443, passes most firewalls |
| `tracepath 1.1.1.1` | Traceroute that also discovers the path MTU |
| `arping -c 3 192.168.1.1` | Layer 2 ping: checks a host on the local network even if it blocks ICMP |
| `hping3 -S -p 443 -c 3 example.com` | Sends TCP SYN packets to port 443, a "TCP ping" |

> [!TIP]
> In `mtr`, loss that appears on an intermediate hop but **not** on the following ones is usually just a router de-prioritising ICMP, not real loss. Only loss that continues to the final hop matters.

---

## 🌐 DNS and domains

| Command | What it does |
|---------|--------------|
| `dig example.com` | A record, full output |
| `dig +short example.com` | Address only |
| `dig AAAA example.com` | IPv6 address |
| `dig MX example.com +short` | Mail servers |
| `dig TXT example.com +short` | TXT records (SPF, verifications...) |
| `dig @1.1.1.1 example.com` | Query a specific DNS server |
| `dig +trace example.com` | Follow resolution from the root servers |
| `dig -x 8.8.8.8 +short` | Reverse lookup (PTR) |
| `nslookup example.com` | Classic lookup |
| `drill -D example.com` | DNSSEC-aware lookup (ldnsutils) |
| `whois example.com` | Domain registration data |
| `whois 8.8.8.8` | Owner of an IP address / network |
| `cat /etc/resolv.conf` | DNS servers the system is using (with systemd-resolved, e.g. on Ubuntu, it shows `127.0.0.53`: use `resolvectl dns`) |

Compare the response time of several resolvers:

```bash
for s in 1.1.1.1 8.8.8.8 9.9.9.9; do echo -n "$s: "; dig @"$s" example.com | awk '/Query time/ {print $4 " ms"}'; done
```

---

## 🔭 Network discovery

| Command | What it does |
|---------|--------------|
| `arp-scan -l` | All devices on the local network, with MAC address and vendor |
| `arp-scan -I eth0 192.168.1.0/24` | Same, on a given interface and subnet |
| `nmap -sn 192.168.1.0/24` | Host discovery only, no port scan |
| `nmap 192.168.1.10` | The 1000 most common TCP ports |
| `nmap -p- 192.168.1.10` | All 65535 TCP ports |
| `nmap -sV 192.168.1.10` | Detect the services and versions running on open ports |
| `nmap -O 192.168.1.10` | Try to guess the operating system |
| `nmap -sU --top-ports 50 192.168.1.10` | The 50 most common UDP ports (slow) |
| `nmap -p 22,80,443 192.168.1.0/24 --open` | Hosts on the subnet with those ports open |
| `nmap --script ssl-enum-ciphers -p 443 example.com` | TLS versions and ciphers offered by a server |

---

## 🎣 Packet capture

| Command | What it does |
|---------|--------------|
| `tcpdump -i eth0 -n` | All traffic, without resolving names |
| `tcpdump -i eth0 -n host 192.168.1.10` | Traffic to or from a host |
| `tcpdump -i eth0 -n port 53` | DNS traffic only |
| `tcpdump -i eth0 -n icmp` | Pings and ICMP errors only |
| `tcpdump -i eth0 -n 'tcp[tcpflags] & (tcp-syn\|tcp-ack) == tcp-syn'` | New TCP connections only (SYN without ACK) |
| `tcpdump -i eth0 -w capture.pcap` | Save to a file, to open later in Wireshark |
| `tcpdump -r capture.pcap -n` | Read a saved capture |
| `tshark -i eth0` | Wireshark in the terminal |
| `tshark -i eth0 -Y dns -T fields -e dns.qry.name` | Domain names being resolved, live |
| `tshark -r capture.pcap -q -z conv,ip` | Conversation statistics from a capture |
| `ngrep -d eth0 -q 'GET\|POST' port 80` | Search for text inside unencrypted packets |

> [!TIP]
> To analyse a capture with the graphical Wireshark on your PC, save it with `-w capture.pcap` and copy it out with `scp`, or from the host of a container: `pct pull <CTID> /root/capture.pcap capture.pcap` (Proxmox VE), `incus file pull <name>/root/capture.pcap .` (Incus), `docker cp <name>:/root/capture.pcap .` (Docker).

---

## 🔗 Ports, sockets and raw connections

| Command | What it does |
|---------|--------------|
| `ss -tulpn` | Listening TCP/UDP ports and the processes behind them |
| `ss -tn state established` | Active TCP connections |
| `netstat -tulpn` | Classic `net-tools` equivalent |
| `lsof -i :443` | Which process is using port 443 |
| `nc -zv 192.168.1.10 22` | Is TCP port 22 open? |
| `nc -zv 192.168.1.10 20-25` | Check a port range |
| `nc -l -p 9000` | Listen on port 9000 (to test reachability from another host) |
| `nc 192.168.1.10 9000` | Connect to it and type to send text |
| `socat - TCP:example.com:80` | Raw TCP connection, like nc |
| `socat TCP-LISTEN:8080,fork TCP:192.168.1.10:80` | Simple port forwarder |
| `telnet example.com 25` | Talk to a text protocol by hand (SMTP, HTTP...) |
| `ssh user@192.168.1.10` | SSH session |

---

## 📈 Traffic monitoring

| Command | What it does |
|---------|--------------|
| `nload eth0` | Live in/out bandwidth graph |
| `iftop -i eth0 -n` | Bandwidth per connection, live |
| `iftop -i eth0 -n -P` | Same, showing ports |
| `nethogs eth0` | Bandwidth per process |
| `bmon` | Overview of all interfaces with graphs |
| `vnstat` | Traffic totals collected in the background |
| `vnstat -h` / `-d` / `-m` | Per hour / day / month |
| `vnstat -l -i eth0` | Live mode with a final summary |

> [!NOTE]
> `vnstat` needs a few minutes after installation before it shows any data.

---

## 🌍 HTTP, TLS and downloads

| Command | What it does |
|---------|--------------|
| `curl -I https://example.com` | Response headers only |
| `curl -sSL -o file.iso https://example.com/file.iso` | Download following redirects |
| `curl -v https://example.com -o /dev/null` | Full connection detail (DNS, TLS, headers) |
| `curl -s -o /dev/null -w "dns %{time_namelookup}s · connect %{time_connect}s · tls %{time_appconnect}s · first byte %{time_starttransfer}s · total %{time_total}s\n" https://example.com` | Timing of each phase of a request |
| `curl -o /dev/null https://proof.ovh.net/files/1Gb.dat` | Download a large test file to measure throughput |
| `http GET https://httpbin.org/get` | Readable HTTP request (httpie) |
| `http POST https://httpbin.org/post name=test` | JSON POST (httpie) |
| `wget -c https://example.com/file.iso` | Download, resuming if interrupted |
| `aria2c -x 8 https://example.com/file.iso` | Download with 8 parallel connections |
| `openssl s_client -connect example.com:443 -servername example.com </dev/null` | TLS handshake and certificate chain |
| `echo \| openssl s_client -connect example.com:443 -servername example.com 2>/dev/null \| openssl x509 -noout -dates -subject -issuer` | Certificate expiry dates, subject and issuer |
| `lftp ftp://user@ftp.example.com` | FTP/SFTP client |

---

## 🛰️ SNMP and WireGuard

**SNMP** reads counters and status from switches, routers, access points, NAS units and UPSes that have it enabled.

| Command | What it does |
|---------|--------------|
| `snmpwalk -v2c -c public 192.168.1.1 1.3.6.1.2.1.1` | System description, name, location and uptime of a device |
| `snmpget -v2c -c public 192.168.1.1 1.3.6.1.2.1.1.3.0` | Uptime only |
| `snmpwalk -v2c -c public 192.168.1.1 1.3.6.1.2.1.2.2.1.2` | Names of the network interfaces |
| `snmpwalk -v2c -c public 192.168.1.1 1.3.6.1.2.1.31.1.1.1.6` | Bytes received on each interface (64-bit counters) |
| `snmpwalk -v3 -l authPriv -u user -a SHA -A <auth-pass> -x AES -X <priv-pass> 192.168.1.1 1.3.6.1.2.1.1` | The same with SNMPv3, authenticated and encrypted |

> [!NOTE]
> The examples use numeric OIDs because they work everywhere: on Debian and Ubuntu the files that translate names like `sysUpTime` (the MIBs) are not installed by default. `public` is the usual default community, change it to yours. SNMP v1 and v2c send the community in clear text: prefer v3 where the device supports it.

**WireGuard** tools, to create keys and bring a VPN tunnel up or down.

| Command | What it does |
|---------|--------------|
| `wg genkey \| tee private.key \| wg pubkey > public.key` | Create a key pair |
| `wg show` | Active tunnels, peers, last handshake and traffic |
| `wg-quick up wg0` | Bring up the tunnel described in `/etc/wireguard/wg0.conf` |
| `wg-quick down wg0` | Bring it down |

> [!NOTE]
> WireGuard lives in the kernel. A VM or a physical machine has everything it needs. A container uses the host's kernel: the module must be loaded on the host, and the container needs the right to create network interfaces (in Docker `--cap-add=NET_ADMIN`).

---

## 💾 Disks, shares and storage

**Network shares (SMB/CIFS)**, such as those of a NAS or a Windows PC.

| Command | What it does |
|---------|--------------|
| `smbclient -L //192.168.1.20 -U user` | List the shares of a server |
| `smbclient -L //192.168.1.20 -N` | Same, without a password (guest access) |
| `smbclient //192.168.1.20/share -U user` | Open a share with an FTP-like prompt (`ls`, `get`, `put`, `exit`) |
| `smbclient //192.168.1.20/share -U user -c 'ls'` | Run one command and exit, handy in scripts |
| `mount -t cifs //192.168.1.20/share /mnt -o username=user,vers=3.1.1` | Mount a share as a folder (VM, physical machine or privileged container) |
| `rclone config` | Guided setup of a remote: SMB, SFTP, WebDAV, S3 and many cloud services |
| `rclone lsd remote:` | Folders of a configured remote |
| `rclone copy -P folder remote:backup` | Copy a folder to the remote, with progress |
| `rclone sync -P --dry-run folder remote:backup` | Show what a sync would change, without doing it |

> [!NOTE]
> The NFS client is not installed, because on Debian and Ubuntu it brings in `rpcbind`, a service that listens on the network. If you need it, add it yourself: `EXTRA_PACKAGES="nfs-common" ./setup-sandbox.sh -y --skip-upgrade` (`nfs-utils` on Fedora, Arch and Alpine).

**Speed of a disk or a share.**

| Command | What it does |
|---------|--------------|
| `fio --name=write --filename=/mnt/fio.test --size=1G --bs=1M --rw=write --direct=1 --end_fsync=1` | Sequential write of 1 GB |
| `fio --name=read --filename=/mnt/fio.test --size=1G --bs=1M --rw=read --direct=1` | Sequential read of the same file |
| `fio --name=random --filename=/mnt/fio.test --size=1G --bs=4k --rw=randrw --direct=1 --numjobs=4 --group_reporting --runtime=30 --time_based` | Random 4k reads and writes for 30 seconds, 4 jobs |
| `pv big-file.iso > /mnt/big-file.iso` | Copy a file showing speed, progress and time left |
| `hdparm -Tt /dev/sda` | Quick read test of a disk and of the cache |

Delete the test file when you are done: `rm /mnt/fio.test`.

**Disks and their health.**

| Command | What it does |
|---------|--------------|
| `lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT` | Disks, partitions and where they are mounted |
| `lsscsi` | SCSI, SATA and USB disks, with model |
| `parted -l` | Partition tables of all disks |
| `smartctl --scan` | Disks that support SMART |
| `smartctl -H /dev/sda` | Health verdict of a disk |
| `smartctl -a /dev/sda` | All SMART data: hours, temperature, reallocated sectors, errors |
| `smartctl -t short /dev/sda` | Start a short self-test (read the result later with `-a`) |
| `nvme list` | NVMe drives |
| `nvme smart-log /dev/nvme0` | Wear, temperature and errors of an NVMe drive |

> [!NOTE]
> `smartctl`, `hdparm`, `nvme` and `lsscsi` talk to real hardware. On a physical machine they see everything. In a VM they see the virtual disks, which have no SMART data unless a disk is passed through. In a container they usually see nothing: run them on the host.

---

## 💻 System monitoring and debugging

| Command | What it does |
|---------|--------------|
| `htop` | Interactive process viewer (F6 to sort, F9 to kill) |
| `btop` | Modern monitor: CPU, memory, disks, network |
| `atop` | Detailed monitor, also records history |
| `free -h` | Memory usage |
| `df -h` | Disk usage |
| `ncdu /` | Interactive explorer of what takes up space |
| `uptime` | Uptime and load average |
| `mpstat 1` | CPU usage every second (sysstat) |
| `iostat -xz 1` | Disk I/O every second (sysstat) |
| `pidstat 1` | Usage per process every second (sysstat) |
| `ps auxf` | Process tree |
| `pstree -p` | Process tree, compact (psmisc) |
| `lsof -p <PID>` | Files and sockets opened by a process |
| `strace -p <PID>` | System calls made by a running process |
| `strace -f -e trace=network curl -s example.com` | Network-related system calls of a command |
| `journalctl -f` | System log, live |
| `journalctl -u vnstat` | Log of a specific service |
| `dmidecode -t system` | Maker, model and serial number of the machine (`-t memory` for the RAM modules) |
| `lshw -short` | Summary of the hardware: CPU, memory, disks, network cards |
| `stress-ng --cpu 4 --timeout 30s --metrics-brief` | Load 4 CPU cores for 30 seconds, to test cooling, limits or monitoring |
| `stress-ng --vm 1 --vm-bytes 512M --timeout 30s` | Fill and use 512 MB of memory for 30 seconds |
| `sandbox-info` | Overview of this system (environment, OS, resources, network) |

---

## 🧷 Terminal and file utilities

| Command | What it does |
|---------|--------------|
| `tmux` | Terminal sessions that survive disconnection: `Ctrl+b d` to detach, `tmux a` to reattach |
| `screen -S test` / `screen -r test` | Same idea, with screen |
| `tree -L 2` | Directory tree, 2 levels deep |
| `jq . file.json` | Format and colour JSON |
| `curl -s https://ipinfo.io \| jq -r .city` | Extract a field from a JSON response |
| `rsync -avh --progress src/ dest/` | Copy or synchronise folders |
| `tar -caf archive.tar.zst folder/` | Zstandard-compressed archive |
| `7z x archive.7z` | Extract a 7-Zip archive |
| `git clone <url>` | Clone a repository |
| `python3 -m venv .venv && . .venv/bin/activate` | Isolated Python environment |
| `python3 -m http.server 8000` | Instant web server for the current folder |
| `bc -l` | Calculator, e.g. `echo "940/8" \| bc -l` |
| `rg -n "error" /var/log` | Search text in files, recursively and fast (ripgrep) |
| `rg -i timeout -g '*.conf' /etc` | Same, case-insensitive and only in `.conf` files |
| `rg --files \| fzf` | Pick a file from a list by typing a few letters of its name |
| `mc` | Midnight Commander: two-panel file manager, also browses archives and SFTP |

---

## 🧪 Troubleshooting recipes

The [guided programs](#-guided-programs) do most of this for you (`sandbox-internet`, `sandbox-dns`, `sandbox-host`, `sandbox-nas`). Here are the same paths by hand, for the most common questions. Each step narrows the problem down: stop at the first one that fails.

### "The internet feels slow"

```bash
# 1. Where am I, and through which gateway and DNS do I go out?
sandbox-info
```

```bash
# 2. Is the local network healthy? Loss or high times here point to Wi-Fi, cable or switch
ping -c 20 "$(ip route show default | awk '{print $3; exit}')"
```

```bash
# 3. Is the path to the internet healthy? Look for loss that continues to the last hop
mtr -rwzc 50 1.1.1.1
```

```bash
# 4. How fast is the line right now? Test your provider's server, then another one
speedtest-menu
```

If step 4 is slow but steps 2 and 3 are clean, the limit is the line or the provider. If step 2 already shows loss, fix the local network first.

### "A website does not open: is it DNS?"

```bash
# 1. Does the name resolve with the system's DNS?
dig +short example.com
```

```bash
# 2. And with a public resolver? If only this one works, the problem is your DNS
dig +short @1.1.1.1 example.com
```

```bash
# 3. Does the server answer? Shows where the time goes: DNS, connection, TLS, first byte
curl -s -o /dev/null -w "dns %{time_namelookup}s · connect %{time_connect}s · tls %{time_appconnect}s · first byte %{time_starttransfer}s\n" https://example.com
```

### "I cannot reach a host or a service"

```bash
# 1. Is the host alive? arping also works when it blocks ping (local network only)
ping -c 3 192.168.1.10; arping -c 3 192.168.1.10
```

```bash
# 2. Is the port open? "refused" = host up, service down; "timed out" = firewall or wrong route
nc -zv -w 3 192.168.1.10 443
```

```bash
# 3. Where do the packets stop? TCP traceroute on the same port
traceroute -T -p 443 192.168.1.10
```

```bash
# 4. Do my packets leave, and does anything come back?
tcpdump -i eth0 -n host 192.168.1.10 and port 443
```

### "Copying to the NAS is slow"

```bash
# 1. Raw network speed between the two machines (start "iperf3 -s" on the other side)
iperf3 -c 192.168.1.20 -P 4
```

```bash
# 2. Speed of the share itself, once it is mounted on /mnt
fio --name=write --filename=/mnt/fio.test --size=1G --bs=1M --rw=write --direct=1 --end_fsync=1
```

```bash
# 3. Is the link negotiated at the expected speed? (VM or physical machine)
ethtool eth0 | grep -E 'Speed|Duplex'
```

If iperf3 is fast and fio is slow, the network is fine and the limit is the disks or the sharing protocol. If iperf3 is slow too, look at cables, switch ports and link speed.

### "Who is using all the bandwidth?"

```bash
# By connection, then by process, then over time
iftop -i eth0 -n -P
nethogs eth0
vnstat -h
```

### "Large packets get lost" (MTU)

```bash
# 1472 + 28 bytes of headers = 1500. If this fails and 1400 works, the path has a smaller MTU
ping -c 3 -M do -s 1472 1.1.1.1
ping -c 3 -M do -s 1400 1.1.1.1
```

```bash
# Finds the MTU of the whole path
tracepath 1.1.1.1
```

Typical with VPNs and PPPoE lines (MTU 1492).

---

## 📚 Sources

- Ookla Speedtest CLI options, from the community documentation: [mesampr's gist](https://gist.github.com/mesampr/a3c86d1aa1e912628d32b6ea7ff9404e), [The Wiert Corner](https://wiert.me/2023/10/11/ookla-speedtest-cli-for-windows-has-some-undocumented-arguments-to-accept-license-and-gdpr)
- speedtest-cli manual: [Arch Linux man page](https://man.archlinux.org/man/speedtest-cli.1.en.html)
- Italian Speedtest server IDs, from user tests published on FibraClick: [Iliad servers](https://forum.fibra.click/d/55556-nuovi-server-iliad-ookla-speedtest/8), [Wind Tre Milan](https://forum.fibra.click/d/34963-latenze-da-palermo-iliad-e-windtre-a-confronto), [Wind Tre Rome / Netprotect Frankfurt](https://forum.fibra.click/d/35337-ont-zte-25gbit-speedtest-anomali-upload/147), [Vodafone Milan](https://forum.fibra.click/d/35337-ont-zte-25gbit-speedtest-anomali-upload?page=18), [CWNET Milan](https://forum.fibra.click/d/40454/28), other user tests: [1](https://forum.fibra.click/d/24368-ftto-effetto-pratico-della-bmg?page=4), [2](https://forum.fibra.click/d/18083-packet-loss-su-speedtest), [3](https://forum.fibra.click/d/24500-ftth-unidata-e-sfp-per-fritzbox-5530?page=12), [4](https://forum.fibra.click/d/16031-fibra-aruba/229)
- Speedtest server IDs for other countries: [CrownCloud wiki](https://wiki.crowncloud.net/?Slow_speed_result_with_SpeedTest_test=), [stas-sl's gist](https://gist.github.com/stas-sl/eecfbf3ba2497d1171dcb28cc0fb73ee), [ofou's gist](https://gist.github.com/ofou/654efe67e173a6bff5c64ba26c09d058), [itsChris's gist](https://gist.github.com/itsChris/6f7a5d59b408f0cb774bf2570137a0ef), [HardwareZone forum (Singapore)](https://forums.hardwarezone.com.sg/threads/tools-for-troubleshooting-the-network-performance.6641164/page-4), [EDIS Global (Tokyo)](https://www.edisglobal.com/vps-hosting/japan-tokyo), [Firewalla (Mumbai)](https://help.firewalla.com/hc/en-us/articles/360056875493-Speed-Tests-and-Speed-Optimization-with-Firewalla), [Speedtest servers list (Sydney, Toronto)](https://gist.github.com/stacksize/0d618c04d7744e6bb20691cc116755a5), [FibraClick (Netprotect)](https://forum.fibra.click/d/16357-attivo-su-spadhausen-ftth-of?page=7)
- Server search API used by `speedtest-find`: [Shapes0/speedsearch](https://github.com/Shapes0/speedsearch); nearest-100 limit of the server list: [Sparanoid's server list](https://sparanoid.com/lab/speedtest-list)
- Server lookup websites: [Speedtest Tracker explorer](https://explorer.speedtest-tracker.dev/), [linuxspeedtest.com](https://linuxspeedtest.com/servers/)
- Public iperf3 servers: [iperf3serverlist.net](https://iperf3serverlist.net/), [R0GGER/public-iperf3-servers](https://github.com/R0GGER/public-iperf3-servers), [iperf.fr](https://iperf.fr/iperf-servers.php), [HostKey documentation](https://hostkey.com/documentation/technical/exist_server_using/speedtest/)
