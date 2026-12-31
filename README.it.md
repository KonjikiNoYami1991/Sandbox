<div align="center">

# 🧪 Linux Sandbox

**Da Linux appena installato a sandbox di rete e diagnostica, con un solo comando. Debian, Ubuntu, Fedora, Arch, Alpine. VM, container o macchina fisica.**

![Debian](https://img.shields.io/badge/Debian-12%20%7C%2013-A81D33?logo=debian&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Ubuntu-22.04%20%7C%2024.04%20%7C%2026.04-E95420?logo=ubuntu&logoColor=white)
![Fedora](https://img.shields.io/badge/Fedora-44%20%7C%2045-51A2DA?logo=fedora&logoColor=white)
![Arch Linux](https://img.shields.io/badge/Arch%20Linux-rolling-1793D1?logo=archlinux&logoColor=white)
![Alpine Linux](https://img.shields.io/badge/Alpine-3.24%20%7C%203.25-0D597F?logo=alpinelinux&logoColor=white)
![VM](https://img.shields.io/badge/VM-qualsiasi%20hypervisor-informational)
![LXC](https://img.shields.io/badge/LXC-Proxmox%20%7C%20LXD%20%7C%20Incus-E57000?logo=linuxcontainers&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-script-4EAA25?logo=gnubash&logoColor=white)
[![Tests](https://github.com/KonjikiNoYami1991/Sandbox/actions/workflows/tests.yml/badge.svg)](https://github.com/KonjikiNoYami1991/Sandbox/actions/workflows/tests.yml)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

🇬🇧 [English](README.md) · 🇮🇹 **Italiano**

</div>

---

Uno script bash che prende un **sistema Linux appena installato** (Debian, Ubuntu, Fedora, Arch Linux o Alpine Linux) e lo trasforma in una **sandbox** pronta all'uso. Dentro trovi strumenti di rete, test di banda, diagnostica di sistema e le utility da riga di comando di tutti i giorni.

Non importa dove gira il sistema: una **macchina virtuale** (Proxmox VE, VMware, Hyper-V, VirtualBox, KVM/libvirt, qualsiasi cloud), un **container LXC** (Proxmox VE, LXD, Incus, LXC puro), **WSL**, un container **Docker/Podman** o una **macchina fisica**. Lo script riconosce da solo distribuzione e ambiente: usa il gestore di pacchetti giusto (`apt`, `dnf`, `pacman` o `apk`) con i nomi dei pacchetti giusti, e adatta i suoi suggerimenti (ad esempio come aggiungere memoria o spazio su disco) al posto in cui gira.

La macchina o il container li crei tu, come preferisci: lo script pensa solo a quello che c'è dentro.

## 📑 Indice

- [Caratteristiche](#-caratteristiche)
- [Requisiti](#-requisiti)
- [Installazione rapida](#-installazione-rapida)
- [Altri modi di installazione](#-altri-modi-di-installazione)
- [Cosa viene installato](#-cosa-viene-installato)
- [Aggiornamento](#-aggiornamento)
- [Opzioni](#-opzioni)
- [Esempi](#-esempi)
- [Cosa vedi durante l'esecuzione](#-cosa-vedi-durante-lesecuzione)
- [Primi passi nella sandbox](#-primi-passi-nella-sandbox)
- [Guida agli strumenti](docs/TOOLS.it.md) 📖
- [Note sugli ambienti](#-note-sugli-ambienti)
- [Risoluzione problemi](#-risoluzione-problemi)
- [Come viene testato](#-come-viene-testato)
- [Licenza](#-licenza)

## ✨ Caratteristiche

- 🚀 **Un comando e via**: lo scarichi e lo lanci direttamente dalla shell del sistema.
- 🌍 **Gira ovunque**: VM, container LXC, WSL, Docker o macchina fisica, su Debian, Ubuntu, Fedora, Arch Linux e Alpine Linux; distribuzione e ambiente vengono riconosciuti in automatico.
- 🧭 **Programmi guidati**: `sandbox-menu` e i suoi comandi fanno i lavori comuni un passo alla volta (la connessione è sana? perché non raggiungo quell'host? quanto è veloce il NAS?), mostrando ogni comando che lanciano e spiegando il risultato, in italiano o in inglese. Non serve conoscere prima gli strumenti.
- 🧩 **Modulare**: i pacchetti sono divisi in gruppi; installi solo quelli che ti servono.
- 🛡️ **Tollerante**: se un pacchetto non esiste nella tua distribuzione o versione, viene saltato con un avviso e l'installazione prosegue.
- 🔏 **Download verificato**: l'archivio di Ookla viene installato solo se il suo checksum SHA-256 corrisponde a quello scritto nello script.
- 🔁 **Rilanciabile**: puoi eseguirlo più volte senza effetti collaterali, ad esempio per aggiungere un gruppo in un secondo momento.
- 🪶 **Leggero**: niente Docker, niente servizi esposti in rete, installazione con `--no-install-recommends`.
- 👀 **Mostra sempre cosa sta facendo**: riga di avanzamento live con spinner, percentuale, tempo trascorso e pacchetto in lavorazione; `-v` per l'output completo del gestore di pacchetti.
- 🕒 **Con data e ora**: ogni riga riporta data e ora nel tuo fuso orario reale, rilevato in automatico.
- ⏱️ **Non si pianta**: i comandi che potrebbero bloccarsi hanno un tempo massimo, e lo script prosegue.
- 📝 **Tracciabile**: ogni operazione viene registrata in `/var/log/setup-sandbox.log`.

## 📋 Requisiti

| Requisito | Dettaglio |
|-----------|-----------|
| Sistema | Debian 12/13 · Ubuntu 22.04/24.04/26.04 LTS · Fedora 44/45 · Arch Linux · Alpine Linux 3.24/3.25. Le derivate (es. Linux Mint, Pop!_OS, Raspberry Pi OS, Rocky/AlmaLinux, Manjaro, EndeavourOS) di solito funzionano, con un avviso |
| Ambiente | Qualsiasi: macchina virtuale (qualsiasi hypervisor o cloud), container LXC/LXD/Incus (privilegiato o non privilegiato), WSL 2, container Docker/Podman, macchina fisica |
| Utente | `root` (o `sudo`) |
| Rete | Accesso a internet per scaricare i pacchetti |
| Risorse | 1 vCPU · RAM: 1 GB minimo, **2 GB consigliati** (più un po' di swap) · disco: 4 GB minimo, **8 GB consigliati** |

## ⚡ Installazione rapida

Apri una shell di `root` sul sistema e lancia il comando qui sotto. Come ottenere la shell dipende da dove gira:

| Dove | Shell di root |
|------|---------------|
| VM, macchina fisica, WSL | accedi (console o `ssh`), poi `sudo -i` (o `su -`) |
| Container LXC su Proxmox VE | `pct enter <CTID>` dall'host, o la console di Proxmox |
| Container LXD / Incus | `incus exec <nome> -- bash` (LXD: `lxc exec <nome> -- bash`) |
| Container Docker / Podman | `docker exec -it <nome> bash` |

Poi lancia il comando della tua distribuzione. Si assicura che ci sia `curl` (nelle immagini minimali può mancare), scarica lo script e lo avvia. Prima di installare qualsiasi cosa, lo script ti mostra i gruppi scelti e chiede conferma.

**Debian / Ubuntu**

```bash
apt-get update && apt-get install -y curl && bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh)
```

**Fedora**

```bash
dnf install -y curl && bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh)
```

**Arch Linux** (`curl` fa già parte del sistema base)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh)
```

**Alpine Linux** (lo script richiede `bash`, che Alpine di default non ha)

```bash
apk add bash curl && bash -c 'bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh)'
```

Per un'installazione completamente automatica, aggiungi le opzioni in fondo:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh) -y --timezone Europe/Rome
```

> [!TIP]
> Eseguire uno script scaricato da internet richiede fiducia. Se preferisci, scaricalo e leggilo prima di lanciarlo: trovi come farlo nella sezione qui sotto.

## 📦 Altri modi di installazione

<details>
<summary><b>Con la pipe classica (<code>curl | bash</code>)</b></summary>

Le opzioni vanno passate dopo `-s --`:

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh | bash -s -- -y
```

</details>

<details>
<summary><b>Scaricare, controllare e lanciare</b></summary>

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
<summary><b>Da utente normale con <code>sudo</code></b></summary>

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh -o setup-sandbox.sh
```

```bash
sudo bash setup-sandbox.sh
```

</details>

<details>
<summary><b>Dall'host, senza entrare nel container</b></summary>

Scarica lo script sull'host, poi copialo nel container ed eseguilo.

Proxmox VE (sostituisci `<CTID>` con l'ID del container):

```bash
pct push <CTID> setup-sandbox.sh /root/setup-sandbox.sh --perms 755
```

```bash
pct exec <CTID> -- /root/setup-sandbox.sh -y
```

LXD / Incus (sostituisci `<nome>` con il nome del container; con LXD usa `lxc` al posto di `incus`):

```bash
incus file push setup-sandbox.sh <nome>/root/setup-sandbox.sh --mode 755
```

```bash
incus exec <nome> -- /root/setup-sandbox.sh -y
```

Docker / Podman:

```bash
docker cp setup-sandbox.sh <nome>:/root/setup-sandbox.sh
```

```bash
docker exec <nome> bash /root/setup-sandbox.sh -y
```

</details>

<details>
<summary><b>Su una VM nuova, con cloud-init</b></summary>

Sulle immagini cloud (e sulle VM di Proxmox VE con cloud-init), lo script può partire al primo avvio. Aggiungi questo allo `user-data`:

```yaml
#cloud-config
runcmd:
  - [bash, -c, "curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh | bash -s -- -y"]
```

L'output finisce in `/var/log/cloud-init-output.log`, il log completo in `/var/log/setup-sandbox.log`.

</details>

<details>
<summary><b>Clonando il repository</b></summary>

Installa prima `git` (`apt-get install -y git`, `dnf install -y git`, `pacman -S --needed git` o `apk add git`), poi:

```bash
git clone https://github.com/KonjikiNoYami1991/Sandbox.git
```

```bash
cd Sandbox && ./setup-sandbox.sh
```

</details>

## 🔄 Aggiornamento

Per aggiornare tutto (script, `speedtest-menu`, comandi delle città, comandi di supporto), rilancia il comando d'installazione. I pacchetti già installati vengono saltati, quindi ci mette pochi secondi:

```bash
bash <(curl -fsSL "https://raw.githubusercontent.com/KonjikiNoYami1991/Sandbox/main/setup-sandbox.sh?nocache=$(date +%s)") -y --skip-upgrade
```

La parte `?nocache=...` evita di ricevere una copia tenuta in cache da GitHub, fino a 5 minuti dopo un aggiornamento. La prima riga dell'output mostra la versione in esecuzione.

## 🧰 Cosa viene installato

| Gruppo | A cosa serve | Pacchetti |
|--------|--------------|-----------|
| `base` | Fondamenta del sistema, **sempre incluso** | ca-certificates, gnupg, apt-transport-https, lsb-release, locales, tzdata, sudo, bash-completion, less, man-db, file, bc, whiptail |
| `network` | Diagnostica e analisi di rete | net-tools, iproute2, iputils-ping, iputils-tracepath, iputils-arping, traceroute, mtr-tiny, bind9-dnsutils, ldnsutils, whois, netcat-openbsd, socat, telnet, ethtool, ipcalc, sipcalc, nmap, tcpdump, tshark, arp-scan, fping, hping3, ngrep, snmp, wireguard-tools |
| `bandwidth` | Test di velocità e monitoraggio del traffico | speedtest-cli, iperf3, iperf, nload, iftop, bmon, nethogs, vnstat + Ookla Speedtest CLI |
| `web` | Download, HTTP e connessioni remote | curl, wget, httpie, aria2, openssl, openssh-client, lftp |
| `system` | Monitoraggio e debug del sistema | htop, btop, atop, sysstat, lsof, strace, psmisc, procps, pciutils, usbutils, iotop, ncdu, tree, dmidecode, lshw, stress-ng |
| `storage` | Condivisioni di rete, velocità e salute dei dischi | smbclient, cifs-utils, smartmontools, fio, hdparm, nvme-cli, lsscsi, parted, util-linux, rclone |
| `tools` | Editor, terminale e archivi | vim, nano, tmux, screen, git, jq, rsync, zip, unzip, p7zip-full, xz-utils, zstd, ripgrep, fzf, mc, pv |
| `dev` | Scripting e compilazione | python3, python3-pip, python3-venv, build-essential |

I nomi qui sopra sono quelli di Debian e Ubuntu. Su **Fedora**, **Arch Linux** e **Alpine Linux** lo script installa gli stessi strumenti con i loro nomi (es. `bind-utils`, `bind` o `bind-tools` per `dig`; `wireshark-cli` al posto di `tshark`): lancia `./setup-sandbox.sh --list` sul sistema per vederli. Su **Ubuntu 26.04** `p7zip-full` non esiste più e al suo posto viene installato `7zip`. Ogni versione supportata viene installata da zero dai [test automatici](https://github.com/KonjikiNoYami1991/Sandbox/actions/workflows/tests.yml), che falliscono se un pacchetto viene saltato. Alcuni strumenti non esistono ovunque: `sipcalc` non è nei repository di Arch, `hping3` non è in quelli di Alpine; `ipcalc` e `nmap` coprono gran parte degli stessi usi.

Oltre ai pacchetti, lo script:

- 📶 installa il **client ufficiale Ookla Speedtest** come `speedtest-ookla`, in `/usr/local/bin`. Il nome diverso evita il conflitto con `speedtest-cli` della distribuzione, così hai entrambi;
- 🎛️ aggiunge **`speedtest-menu`**, uno speedtest interattivo: scegli zona, città e server dai menu, senza scrivere, come sul sito. Ogni città principale ha anche un suo comando, es. `speedtest-milan`, `speedtest-frankfurt`, `speedtest-new-york`;
- 🔎 aggiunge il comando **`speedtest-find`**, che cerca i server Speedtest in qualsiasi città o paese, es. `speedtest-find Frankfurt`;
- 🧭 aggiunge i **programmi guidati**: `sandbox-menu` e i comandi `sandbox-internet`, `sandbox-host`, `sandbox-dns`, `sandbox-web`, `sandbox-lan`, `sandbox-nas`, `sandbox-disk` e `sandbox-traffic`. Usano gli strumenti installati al posto tuo, mostrano ogni comando e spiegano il risultato (vedi la [Guida agli strumenti](docs/TOOLS.it.md#-programmi-guidati));
- 🧾 aggiunge il comando **`sandbox-info`**, che riassume ambiente (VM, container, WSL o macchina fisica), OS, risorse, indirizzi IP, gateway e DNS;
- 📊 avvia **vnStat**, che comincia a raccogliere le statistiche del traffico di rete (dove gira systemd o OpenRC);
- 🏠 fa in modo che ogni nuova shell abbia la variabile `HOME` impostata (vedi [Note sugli ambienti](#-note-sugli-ambienti));
- 🌐 genera il locale `en_US.UTF-8`, se manca, senza toccare quello già configurato (su Fedora tramite `glibc-langpack-en`; su Alpine non serve, perché la libc musl ha già l'UTF-8 integrato).

> [!NOTE]
> Puoi vedere in qualsiasi momento i gruppi e i nomi dei pacchetti della distribuzione su cui sei con `./setup-sandbox.sh --list`.

## 🔧 Opzioni

| Opzione | Descrizione |
|---------|-------------|
| `-y`, `--yes` | Non chiede conferma |
| `-v`, `--verbose` | Mostra l'output completo del gestore di pacchetti invece della riga di avanzamento |
| `--skip-upgrade` | Salta l'aggiornamento completo del sistema. Ignorata su Arch Linux, dove installare senza aggiornare (un "aggiornamento parziale") non è supportato |
| `--no-ookla` | Non installa il client Ookla Speedtest |
| `--only <gruppi>` | Installa solo i gruppi indicati, separati da virgola |
| `--exclude <gruppi>` | Esclude i gruppi indicati, separati da virgola |
| `--timezone <tz>` | Imposta il fuso orario, es. `Europe/Rome`; `auto` lo rileva dall'IP pubblico |
| `--keep-timezone` | Mantiene il fuso orario del sistema, senza rilevamento |
| `--list` | Mostra gruppi e pacchetti, poi esce |
| `-h`, `--help` | Mostra l'aiuto |

| Variabile d'ambiente | Descrizione |
|----------------------|-------------|
| `EXTRA_PACKAGES` | Pacchetti aggiuntivi da installare, separati da spazio |

## 💡 Esempi

Solo strumenti di rete e test di banda:

```bash
./setup-sandbox.sh -y --only network,bandwidth
```

Tutto tranne gli strumenti di sviluppo, con il fuso orario italiano:

```bash
./setup-sandbox.sh -y --exclude dev --timezone Europe/Rome
```

Con qualche pacchetto in più:

```bash
EXTRA_PACKAGES="neovim ripgrep fd-find" ./setup-sandbox.sh -y
```

Aggiungere un gruppo in un secondo momento, senza rifare l'aggiornamento del sistema:

```bash
./setup-sandbox.sh -y --skip-upgrade --only dev
```

## 👀 Cosa vedi durante l'esecuzione

Ogni riga riporta data e ora, e ogni operazione lunga mostra una riga di avanzamento live:

```text
[2026-12-02 08:14:42] ==> [3/6] Installing packages
[2026-12-02 08:14:42] [INFO]  Checking package availability...
                              base       12 packages
                              network    23 packages
                              79 packages to install (dependencies included)
⠴ Installing packages [1m12s] ████████░░░░░░░░░░░░  42%  Unpacking nmap-common (amd64)
```

Alla fine stampa un riepilogo con la durata di ogni fase.

**Fuso orario.** Data e ora usano il tuo fuso orario reale:

- con `--timezone Europe/Rome` usa quel fuso, e lo imposta anche nel sistema;
- senza opzioni, se il sistema è ancora in UTC (come i template e le immagini cloud appena creati), il fuso viene rilevato dal tuo IP pubblico tramite `ipinfo.io`, con `ipapi.co` come riserva, e impostato nel sistema;
- con `--keep-timezone` resta il fuso del sistema e non viene contattato nessun servizio esterno.

> [!NOTE]
> Il rilevamento automatico invia una richiesta dal sistema a `ipinfo.io` (o `ipapi.co`), che vedono il tuo indirizzo IP pubblico. Se preferisci evitarlo, usa `--timezone` o `--keep-timezone`.

**Senza terminale** (ad esempio con `pct exec`, `docker exec` senza `-t`, o cloud-init), la riga di avanzamento è sostituita da una riga di stato ogni 15 secondi.

## 🏁 Primi passi nella sandbox

| Comando | Cosa fa |
|---------|---------|
| `sandbox-menu` | **Parti da qui**: menu dei programmi guidati, che spiegano quello che fanno |
| `sandbox-internet` | Controlla la connessione un passo alla volta e dice dov'è il problema |
| `sandbox-host <host> [porta]` | Spiega perché un host o un servizio non è raggiungibile |
| `sandbox-info` | Riepilogo del sistema: ambiente, OS, risorse, rete |
| `speedtest-menu` | Speedtest interattivo: scegli città e server dai menu |
| `speedtest-milan` | Server di Milano, pronti per il test (un comando per ogni città principale) |
| `speedtest-ookla` | Test di velocità con il client ufficiale Ookla |
| `speedtest-cli` | Test di velocità con il client open source |
| `speedtest-find Frankfurt` | Trova i server Speedtest in qualsiasi città, da usare con `speedtest-ookla -s <ID>` |
| `mtr 1.1.1.1` | Traceroute con ping continuo, ottimo per trovare dove si perdono pacchetti |
| `dig example.com` | Interrogazione DNS |
| `nmap -sn 192.168.1.0/24` | Elenco degli host attivi nella sottorete |
| `iperf3 -c <server>` | Misura della banda verso un server iperf3 |
| `nload` | Traffico di rete in tempo reale |
| `vnstat` | Statistiche storiche del traffico |
| `btop` | Monitor di sistema interattivo |
| `smbclient -L //<nas> -U <utente>` | Elenca le condivisioni di un NAS o di un PC Windows |
| `fio`, `smartctl -a /dev/sda` | Velocità e salute dei dischi |
| `snmpwalk`, `wg` | Interrogazioni SNMP e tunnel WireGuard |

📖 Per tutti gli strumenti, con comandi pratici, server per gli speedtest, server iperf3 pubblici e ricette di diagnostica passo passo, vedi la **[Guida agli strumenti](docs/TOOLS.it.md)**.

## 🐧 Note sugli ambienti

L'installazione è la stessa ovunque; cambia quello che gli strumenti riescono a vedere.

**Macchine virtuali** (Proxmox VE, VMware, Hyper-V, VirtualBox, KVM, cloud)

- La VM ha un kernel tutto suo, quindi ogni strumento funziona al completo, compresi `iotop`, `ethtool` e `lspci`. L'hardware che vedono è quello virtuale: `ethtool` mostra la velocità della scheda di rete virtuale (es. `virtio_net`), non del collegamento fisico.
- Su Ubuntu l'interfaccia di rete di solito si chiama `ens18`, `enp0s3` o simili, non `eth0`: controlla con `ip -br a`.
- **Snapshot**: fanne uno prima di sperimentare, dall'hypervisor (Proxmox VE: `qm snapshot <VMID> pulito`, ripristino con `qm rollback <VMID> pulito`).

**Container LXC** (Proxmox VE, LXD, Incus)

- **Container non privilegiati**: gli strumenti di rete (`ping`, `tcpdump`, `nmap`, `tshark`) lavorano all'interno del namespace di rete del container. Gli strumenti che leggono l'hardware o il kernel dell'host, come `iotop`, `lspci` o alcune opzioni di `ethtool`, possono mostrare dati parziali o restituire errori: è un limite del container, non dello script.
- **Snapshot**: Proxmox VE: `pct snapshot <CTID> pulito` e `pct rollback <CTID> pulito`; Incus: `incus snapshot create <nome> pulito` e `incus snapshot restore <nome> pulito`.

**Docker / Podman**

- Di solito le immagini girano senza systemd: vnStat viene installato ma il suo servizio non parte (avvialo a mano con `vnstatd -d` se ti serve).
- Gli strumenti che usano socket raw (`ping`, `tcpdump`, `nmap -sS`, `arp-scan`) hanno bisogno dei permessi giusti: avvia il container con `--cap-add=NET_RAW --cap-add=NET_ADMIN`, oppure con `--network host` per vedere la rete dell'host.
- Le modifiche si perdono quando il container viene ricreato: salvalo come immagine (`docker commit`) se vuoi tenerti la sandbox.

**WSL 2**

- Di default WSL sta dietro un NAT virtuale: scansioni e catture vedono la rete di WSL, non la tua LAN. Con il [networking mirrored](https://learn.microsoft.com/it-it/windows/wsl/networking#mirrored-mode-networking) (`networkingMode=mirrored` in `.wslconfig`) condivide le interfacce di Windows.

**Note sulle distribuzioni**

| Distribuzione | Gestore di pacchetti | Da sapere |
|---------------|----------------------|-----------|
| Debian, Ubuntu | `apt` | Su Ubuntu molti strumenti stanno in `universe` (vedi [Risoluzione problemi](#-risoluzione-problemi)). I pacchetti vengono installati senza i "consigliati", per tenere il sistema leggero. |
| Fedora | `dnf` | Installa senza le dipendenze deboli. `wget` e `iotop` sono forniti da `wget2-wget` e `iotop-c`. Su Rocky Linux, AlmaLinux e RHEL quasi tutti gli strumenti sono in [EPEL](https://docs.fedoraproject.org/en-US/epel/): prima `dnf install epel-release`. |
| Arch Linux | `pacman` | Insieme ai pacchetti il sistema viene sempre aggiornato (Arch non supporta gli aggiornamenti parziali). Su un container appena creato lo script inizializza il portachiavi di pacman (`pacman-key --init` e `--populate archlinux`) e aggiorna prima `archlinux-keyring`. L'immagine Docker ufficiale non include pagine man e file dei locale. |
| Alpine Linux | `apk` | Serve `bash` per lanciarlo (`apk add bash`). Quasi tutti gli strumenti sono nel repository `community`: lo script avvisa se è disattivato. I servizi usano OpenRC (`rc-update`, `rc-service`); il servizio di vnStat si chiama `vnstatd`. Niente locale da generare: musl ha l'UTF-8 integrato. |

**Ovunque**

- **`HOME` mancante**: una shell aperta dall'host di un container (`pct enter`, `lxc-attach`, alcune configurazioni di `docker exec`) può partire senza la variabile `HOME`. I programmi che salvano le impostazioni nella cartella home allora si comportano male: il client di Ookla, ad esempio, va in crash con `basic_string::_M_construct null not valid`. Lo script risolve in modo permanente: aggiunge `/etc/profile.d/sandbox-home.sh` per le shell di login e un blocco contrassegnato in fondo a `/etc/bash.bashrc` per le shell interattive. Entrambi impostano `HOME` solo se manca, prendendola dalla configurazione dell'utente (`/root` per root). La modifica vale dalla prossima shell che apri, e non fa nulla dove `HOME` è già impostata. Per annullarla, elimina quel file e il blocco tra i marcatori `sandbox: HOME` (`proxmox-lxc-sandbox: HOME` nelle versioni precedenti alla 1.5.0, sostituito in automatico quando aggiorni).
- **iperf3**: per misurare la banda serve un server iperf3 dall'altra parte del collegamento, avviato con `iperf3 -s`.

## 🩺 Risoluzione problemi

<details>
<summary><b>Compare <code>[WARN] Not available on this release, skipped: ...</code></b></summary>

Alcuni pacchetti non esistono nella tua distribuzione o versione, oppure hanno cambiato nome. Lo script li salta e completa il resto dell'installazione. Se ti serve un pacchetto equivalente, aggiungilo con `EXTRA_PACKAGES`.

Su **Ubuntu** molti di questi strumenti stanno nel repository `universe`. Se vengono saltati tanti pacchetti, abilitalo e rilancia lo script:

```bash
add-apt-repository -y universe
```

Su **Alpine** vale lo stesso per il repository `community`: togli il `#` davanti alla sua riga in `/etc/apk/repositories`, poi rilancia lo script. Su **Rocky Linux, AlmaLinux o RHEL** abilita EPEL: `dnf install -y epel-release`.

</details>

<details>
<summary><b>Memoria esaurita: <code>killed</code>, exit code 137, <code>unexpected end of file or stream</code></b></summary>

Estrarre pacchetti grandi, come `libwireshark` (oltre 130 MB), può esaurire la memoria di una VM o di un container piccoli. Il kernel allora termina il processo: la fase fallisce con exit code **137**, e dpkg può segnalare `unexpected end of file or stream`, perché il decompressore è stato ucciso a metà. Lo script lo riconosce, si ferma e mostra i comandi per risolvere **adatti all'ambiente che ha rilevato**. Aggiungi memoria, poi rilancia lo script: completerà da solo l'installazione interrotta.

| Dove | Come aggiungere memoria |
|------|-------------------------|
| LXC su Proxmox VE | sull'host: `pct set <CTID> --memory 2048 --swap 1024` (senza riavvio) |
| VM su Proxmox VE | sull'host: `qm set <VMID> --memory 2048`, poi riavvia la VM (oppure aggiungi swap dentro la VM) |
| LXD / Incus | sull'host: `incus config set <nome> limits.memory 2GiB` |
| Altre VM | aumenta la RAM nelle impostazioni dell'hypervisor, oppure aggiungi swap dentro la VM (sotto) |
| Docker / Podman | ricrea il container con `--memory 2g --memory-swap 3g` |
| WSL 2 | in `%UserProfile%\.wslconfig`, sotto `[wsl2]`: `memory=4GB` e `swap=2GB`, poi `wsl --shutdown` |

Aggiungere 1 GB di swap dentro una VM o una macchina fisica (su ext4; non nei container):

```bash
fallocate -l 1G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
```

Per confermare che sia stato l'OOM killer, guarda il log del kernel (dentro la VM, oppure sull'host per un container):

```bash
journalctl -k --since "1 hour ago" | grep -iE 'oom|killed process'
```

</details>

<details>
<summary><b>Spazio su disco insufficiente / <code>No space left on device</code></b></summary>

Prima di installare, lo script confronta lo spazio richiesto dai pacchetti con quello libero e si ferma se non basta (su Debian e Ubuntu, dove apt lo dice in anticipo; `dnf`, `pacman` e `apk` lo controllano da soli). Se vedi `error processing archive ... (--unpack)` o `No space left on device`, il disco è pieno. Controlla con `df -h /`, recupera spazio, poi rilancia lo script:

| Dove | Come ingrandire il disco |
|------|--------------------------|
| LXC su Proxmox VE | sull'host: `pct resize <CTID> rootfs +4G` (immediato) |
| VM su Proxmox VE | sull'host: `qm resize <VMID> scsi0 +4G`, poi dentro la VM allarga partizione e filesystem |
| LXD / Incus | sull'host: `incus config device override <nome> root size=16GiB` |
| Altre VM | ingrandisci il disco virtuale nell'hypervisor, poi dentro la VM allarga partizione e filesystem |
| Docker / Podman | libera spazio sull'host, es. `docker system prune` |

Allargare partizione e filesystem dentro una VM (controlla i nomi dei dispositivi con `lsblk`; `growpart` è nel pacchetto `cloud-guest-utils`):

```bash
growpart /dev/sda 1 && resize2fs /dev/sda1
```

Con LVM (il default di Ubuntu Server) allarga invece il volume logico e il suo filesystem in un colpo solo:

```bash
lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
```

</details>

<details>
<summary><b>Lo script si ferma con <code>[FAIL]</code></b></summary>

Lo script mostra le righe di errore del gestore di pacchetti subito sotto la riga `[FAIL]`. Se un'installazione fallisce, svuota la cache dei pacchetti e ritenta una volta, cosa che risolve anche i download danneggiati; su Debian e Ubuntu prima ripara anche il sistema dei pacchetti (`dpkg --configure -a` e `apt-get -f install`). Su Debian e Ubuntu, all'avvio ripara anche i pacchetti lasciati a metà, danneggiati o con dipendenze mancanti da un'esecuzione precedente, e alla fine ricontrolla il sistema dei pacchetti: se qualcosa non va ancora, termina con **Sandbox ready, with warnings** invece di **Sandbox ready!** Il dettaglio completo è nel log:

```bash
tail -n 50 /var/log/setup-sandbox.log
```

La causa più frequente è un problema di rete o di DNS. Verifica che il mirror dei pacchetti risponda, es. `ping -c 3 deb.debian.org`, `archive.ubuntu.com`, `mirrors.fedoraproject.org`, `geo.mirror.pkgbuild.com` (Arch) o `dl-cdn.alpinelinux.org`.

Su **Arch Linux**, `signature is unknown trust` o `invalid or corrupted package (PGP signature)` indicano un portachiavi vecchio: lancia `pacman -Sy --needed archlinux-keyring`, poi di nuovo lo script.

</details>

<details>
<summary><b>Il download di Ookla Speedtest fallisce, o compare <code>wrong checksum</code></b></summary>

Lo script prova prima la versione più recente e poi la precedente. Un archivio il cui checksum SHA-256 è diverso da quello scritto nello script viene scartato e mai installato: se succede a ogni esecuzione, probabilmente lo script va aggiornato. Il resto dell'installazione prosegue comunque e `speedtest-cli` resta disponibile. Puoi riprovare più tardi rilanciando lo script con `--skip-upgrade --only bandwidth`.

</details>

<details>
<summary><b>Sembra bloccato</b></summary>

Guarda la riga di avanzamento: se il contatore del tempo va avanti, lo script sta lavorando. Alcune fasi, come l'aggiornamento del sistema su un sistema appena installato, possono richiedere diversi minuti. Per vedere esattamente cosa sta facendo il gestore di pacchetti, lancialo con `-v`, oppure segui il log da una seconda shell:

```bash
tail -f /var/log/setup-sandbox.log
```

</details>

<details>
<summary><b>Con <code>curl | bash</code> lo script esce senza installare nulla</b></summary>

Senza un terminale collegato lo script non può chiedere conferma, quindi si ferma per sicurezza. Aggiungi `-y`: `curl -fsSL <url> | bash -s -- -y`.

</details>

## ✅ Come viene testato

Ogni modifica al repository fa partire questi [test automatici](https://github.com/KonjikiNoYami1991/Sandbox/actions/workflows/tests.yml) su GitHub:

| Test | Cosa controlla |
|------|----------------|
| ShellCheck | Lo script e i test non hanno errori di sintassi né gli errori di shell più comuni |
| Installazione su ogni versione | Un'installazione completa da zero in un container di Debian 12/13, Ubuntu 22.04/24.04/26.04, Fedora 44/45, Arch Linux e Alpine 3.24/3.25. Fallisce se un pacchetto viene saltato, se un passo fallisce o se manca un comando mostrato nella [Guida agli strumenti](docs/TOOLS.it.md) |
| Checksum di Ookla | Gli archivi sul sito di Ookla corrispondono ancora ai checksum scritti nello script |
| speedtest-menu | Il menu legge correttamente risultati ed errori, con un client simulato |
| Programmi guidati | `sandbox-internet`, `sandbox-host`, `sandbox-dns` e gli altri danno il verdetto giusto in situazioni simulate: linea sana, DNS rotto, linea giù, perdita di pacchetti, porta chiusa o filtrata |
| Test di velocità reale | Un test vero con `speedtest-menu`, i programmi guidati sulla rete reale, più un controllo dei server di riferimento della guida. È solo informativo: dipende dai server di Ookla, quindi non blocca mai una modifica |

Per lanciarli da te servono `shellcheck`, `jq` e Docker:

```bash
shellcheck setup-sandbox.sh tests/*.sh && tests/speedtest-menu.sh && tests/sandbox-menu.sh
```

```bash
tests/install.sh debian:13
```

Cosa i test non coprono: girano in container Docker, quindi i servizi (vnStat), i container LXC veri, le VM, WSL e gli strumenti che hanno bisogno di hardware reale non vengono provati.

## 📄 Licenza

Distribuito con licenza [MIT](LICENSE): usalo, modificalo e condividilo liberamente.
