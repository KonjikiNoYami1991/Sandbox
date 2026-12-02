# proxmox-lxc-sandbox

Script bash che trasforma un container **LXC Debian appena creato su Proxmox VE** in una **sandbox** pronta all'uso, con strumenti di rete, diagnostica, test di banda e utility da riga di comando.

Il container lo crei tu; lo script si occupa solo di quello che c'è dentro.

- ✅ Debian 12 (bookworm) e Debian 13 (trixie)
- ✅ Funziona sia in container privilegiati che non privilegiati
- ✅ Idempotente: puoi rilanciarlo senza problemi
- ✅ I pacchetti non disponibili nella release vengono saltati con un avviso, senza interrompere l'installazione
- ❌ Niente Docker, niente servizi esposti: solo strumenti

## Cosa installa

| Gruppo      | Pacchetti |
|-------------|-----------|
| `base`      | ca-certificates, gnupg, apt-transport-https, lsb-release, locales, tzdata, sudo, bash-completion, less, man-db, file, bc |
| `network`   | net-tools, iproute2, iputils-ping, iputils-tracepath, iputils-arping, traceroute, mtr-tiny, bind9-dnsutils (dig/nslookup), ldnsutils (drill), whois, netcat-openbsd, socat, telnet, ethtool, ipcalc, sipcalc, nmap, tcpdump, tshark, arp-scan, fping, hping3, ngrep |
| `bandwidth` | speedtest-cli, iperf3, iperf, nload, iftop, bmon, nethogs, vnstat + **Ookla Speedtest CLI** ufficiale |
| `web`       | curl, wget, httpie, aria2, openssl, openssh-client, lftp |
| `system`    | htop, btop, atop, sysstat, lsof, strace, psmisc, procps, pciutils, usbutils, iotop, ncdu, tree |
| `tools`     | vim, nano, tmux, screen, git, jq, rsync, zip, unzip, p7zip-full, xz-utils, zstd |
| `dev`       | python3, python3-pip, python3-venv, build-essential |

Inoltre:

- **`speedtest-ookla`**: il client ufficiale Ookla, installato in `/usr/local/bin` con questo nome per non andare in conflitto con `speedtest-cli` di Debian.
- **`sandbox-info`**: comando che mostra un riepilogo del container (OS, risorse, IP, gateway, DNS).
- **vnStat** viene avviato per raccogliere le statistiche di traffico.
- Viene generato il locale `en_US.UTF-8`, se manca.

## Utilizzo

### ⚡ Installazione rapida (un solo comando)

Nella shell del container, come `root` (ad esempio da `pct enter <CTID>` o dalla console Proxmox):

```bash
apt-get update && apt-get install -y curl && bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh)
```

Il comando installa `curl` (nei template Debian minimali potrebbe mancare), scarica lo script e lo avvia. Lo script chiede conferma prima di procedere.

Senza conferme e con le opzioni che preferisci:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh) -y --timezone Europe/Rome
```

Funziona anche con la pipe classica (le opzioni vanno dopo `-s --`):

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh | bash -s -- -y
```

> 💡 Eseguire uno script scaricato da internet richiede fiducia: se vuoi, scaricalo e leggilo prima di lanciarlo (vedi sotto).

### Scaricare, controllare e lanciare

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh -o setup-sandbox.sh
```

```bash
less setup-sandbox.sh
```

```bash
chmod +x setup-sandbox.sh && ./setup-sandbox.sh
```

### Dall'host Proxmox

Senza entrare nel container, partendo dallo script scaricato sull'host:

```bash
pct push <CTID> setup-sandbox.sh /root/setup-sandbox.sh --perms 755
```

```bash
pct exec <CTID> -- /root/setup-sandbox.sh -y
```

### Opzioni

| Opzione | Descrizione |
|---------|-------------|
| `-y`, `--yes` | Non chiede conferma |
| `--skip-upgrade` | Salta `apt full-upgrade` |
| `--no-ookla` | Non installa lo Speedtest CLI di Ookla |
| `--only <gruppi>` | Installa solo i gruppi indicati, separati da virgola (`base` è sempre incluso) |
| `--exclude <gruppi>` | Esclude i gruppi indicati, separati da virgola |
| `--timezone <tz>` | Imposta il fuso orario, es. `Europe/Rome` |
| `--list` | Mostra i gruppi e i pacchetti, poi esce |
| `-h`, `--help` | Mostra l'aiuto |

Pacchetti aggiuntivi con la variabile `EXTRA_PACKAGES`:

```bash
EXTRA_PACKAGES="neovim ripgrep fd-find" ./setup-sandbox.sh -y
```

Esempi:

```bash
./setup-sandbox.sh -y --only network,bandwidth
```

```bash
./setup-sandbox.sh -y --exclude dev --timezone Europe/Rome
```

Il log completo viene scritto in `/var/log/setup-sandbox.log`.

## Note su LXC

- **Container non privilegiati**: `ping`, `tcpdump`, `nmap` e `tshark` funzionano grazie alle capability di rete del namespace del container. Alcune funzioni che richiedono accesso all'hardware o al kernel dell'host (es. `iotop`, alcune opzioni di `ethtool`, `lspci` dettagliato) possono mostrare dati parziali o errori: è normale.
- **Risorse consigliate**: 1 vCPU, 512 MB di RAM, 4 GB di disco bastano. Con il gruppo `dev` meglio 8 GB.
- Per i test di banda con `iperf3` serve un server iperf3 sull'altra estremità (`iperf3 -s`).

## Comandi utili per iniziare

```bash
sandbox-info              # riepilogo del container
speedtest-cli             # test di velocità (client Python)
speedtest-ookla           # test di velocità (client ufficiale Ookla)
mtr 1.1.1.1               # traceroute + ping continuo
dig example.com           # interrogazione DNS
nmap -sn 192.168.1.0/24   # host attivi nella sottorete
iperf3 -c <server>        # banda verso un server iperf3
nload                     # traffico in tempo reale
vnstat                    # statistiche di traffico storiche
```

## Licenza

[MIT](LICENSE)
