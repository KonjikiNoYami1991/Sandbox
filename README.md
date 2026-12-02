<div align="center">

# 🧪 Proxmox LXC Sandbox

**Da container Debian vuoto a sandbox di rete e diagnostica, con un solo comando.**

![Debian](https://img.shields.io/badge/Debian-12%20%7C%2013-A81D33?logo=debian&logoColor=white)
![Proxmox VE](https://img.shields.io/badge/Proxmox%20VE-LXC-E57000?logo=proxmox&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-script-4EAA25?logo=gnubash&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

🇮🇹 **Italiano** · 🇬🇧 [English](README.en.md)

</div>

---

Uno script bash che prende un **container LXC Debian appena creato su Proxmox VE** e lo trasforma in una **sandbox** pronta all'uso. Dentro trovi strumenti di rete, test di banda, diagnostica di sistema e le utility da riga di comando di tutti i giorni.

Il container lo crei tu, come preferisci: lo script pensa solo a quello che c'è dentro.

## 📑 Indice

- [Caratteristiche](#-caratteristiche)
- [Requisiti](#-requisiti)
- [Installazione rapida](#-installazione-rapida)
- [Altri modi di installazione](#-altri-modi-di-installazione)
- [Cosa viene installato](#-cosa-viene-installato)
- [Opzioni](#-opzioni)
- [Esempi](#-esempi)
- [Primi passi nella sandbox](#-primi-passi-nella-sandbox)
- [Note su LXC](#-note-su-lxc)
- [Risoluzione problemi](#-risoluzione-problemi)
- [Licenza](#-licenza)

## ✨ Caratteristiche

- 🚀 **Un comando e via**: lo scarichi e lo lanci direttamente dalla shell del container.
- 🧩 **Modulare**: i pacchetti sono divisi in gruppi; installi solo quelli che ti servono.
- 🛡️ **Tollerante**: se un pacchetto non esiste nella tua versione di Debian, viene saltato con un avviso e l'installazione prosegue.
- 🔁 **Rilanciabile**: puoi eseguirlo più volte senza effetti collaterali, ad esempio per aggiungere un gruppo in un secondo momento.
- 🪶 **Leggero**: niente Docker, niente servizi esposti in rete, installazione con `--no-install-recommends`.
- 📝 **Tracciabile**: ogni operazione viene registrata in `/var/log/setup-sandbox.log`.

## 📋 Requisiti

| Requisito | Dettaglio |
|-----------|-----------|
| Sistema | Debian 12 (bookworm) o Debian 13 (trixie) |
| Ambiente | Container LXC su Proxmox VE (privilegiato o non privilegiato) |
| Utente | `root` |
| Rete | Accesso a internet per scaricare i pacchetti |
| Risorse | 1 vCPU, 512 MB di RAM, 4 GB di disco (8 GB se installi il gruppo `dev`) |

## ⚡ Installazione rapida

Apri la shell del container come `root` (con `pct enter <CTID>` dall'host o dalla console di Proxmox) e lancia:

```bash
apt-get update && apt-get install -y curl && bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh)
```

Il comando installa `curl` (nei template Debian minimali può mancare), scarica lo script e lo avvia. Prima di installare qualsiasi cosa, lo script ti mostra i gruppi scelti e chiede conferma.

Per un'installazione completamente automatica, aggiungi le opzioni in fondo:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh) -y --timezone Europe/Rome
```

> [!TIP]
> Eseguire uno script scaricato da internet richiede fiducia. Se preferisci, scaricalo e leggilo prima di lanciarlo: trovi come farlo nella sezione qui sotto.

## 📦 Altri modi di installazione

<details>
<summary><b>Con la pipe classica (<code>curl | bash</code>)</b></summary>

Le opzioni vanno passate dopo `-s --`:

```bash
curl -fsSL https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh | bash -s -- -y
```

</details>

<details>
<summary><b>Scaricare, controllare e lanciare</b></summary>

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
<summary><b>Dall'host Proxmox, senza entrare nel container</b></summary>

Scarica lo script sull'host, poi copialo nel container ed eseguilo (sostituisci `<CTID>` con l'ID del container):

```bash
pct push <CTID> setup-sandbox.sh /root/setup-sandbox.sh --perms 755
```

```bash
pct exec <CTID> -- /root/setup-sandbox.sh -y
```

</details>

<details>
<summary><b>Clonando il repository</b></summary>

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

## 🧰 Cosa viene installato

| Gruppo | A cosa serve | Pacchetti |
|--------|--------------|-----------|
| `base` | Fondamenta del sistema, **sempre incluso** | ca-certificates, gnupg, apt-transport-https, lsb-release, locales, tzdata, sudo, bash-completion, less, man-db, file, bc |
| `network` | Diagnostica e analisi di rete | net-tools, iproute2, iputils-ping, iputils-tracepath, iputils-arping, traceroute, mtr-tiny, bind9-dnsutils, ldnsutils, whois, netcat-openbsd, socat, telnet, ethtool, ipcalc, sipcalc, nmap, tcpdump, tshark, arp-scan, fping, hping3, ngrep |
| `bandwidth` | Test di velocità e monitoraggio del traffico | speedtest-cli, iperf3, iperf, nload, iftop, bmon, nethogs, vnstat + Ookla Speedtest CLI |
| `web` | Download, HTTP e connessioni remote | curl, wget, httpie, aria2, openssl, openssh-client, lftp |
| `system` | Monitoraggio e debug del sistema | htop, btop, atop, sysstat, lsof, strace, psmisc, procps, pciutils, usbutils, iotop, ncdu, tree |
| `tools` | Editor, terminale e archivi | vim, nano, tmux, screen, git, jq, rsync, zip, unzip, p7zip-full, xz-utils, zstd |
| `dev` | Scripting e compilazione | python3, python3-pip, python3-venv, build-essential |

Oltre ai pacchetti, lo script:

- 📶 installa il **client ufficiale Ookla Speedtest** come `speedtest-ookla`, in `/usr/local/bin`. Il nome diverso evita il conflitto con `speedtest-cli` di Debian, così hai entrambi;
- 🧾 aggiunge il comando **`sandbox-info`**, che riassume OS, risorse, indirizzi IP, gateway e DNS del container;
- 📊 avvia **vnStat**, che comincia a raccogliere le statistiche del traffico di rete;
- 🌐 genera il locale `en_US.UTF-8`, se manca, senza toccare quello già configurato.

> [!NOTE]
> Puoi vedere l'elenco aggiornato dei gruppi in qualsiasi momento con `./setup-sandbox.sh --list`.

## 🔧 Opzioni

| Opzione | Descrizione |
|---------|-------------|
| `-y`, `--yes` | Non chiede conferma |
| `--skip-upgrade` | Salta l'aggiornamento completo del sistema (`apt full-upgrade`) |
| `--no-ookla` | Non installa il client Ookla Speedtest |
| `--only <gruppi>` | Installa solo i gruppi indicati, separati da virgola |
| `--exclude <gruppi>` | Esclude i gruppi indicati, separati da virgola |
| `--timezone <tz>` | Imposta il fuso orario, es. `Europe/Rome` |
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

## 🏁 Primi passi nella sandbox

| Comando | Cosa fa |
|---------|---------|
| `sandbox-info` | Riepilogo del container |
| `speedtest-ookla` | Test di velocità con il client ufficiale Ookla |
| `speedtest-cli` | Test di velocità con il client open source |
| `mtr 1.1.1.1` | Traceroute con ping continuo, ottimo per trovare dove si perdono pacchetti |
| `dig example.com` | Interrogazione DNS |
| `nmap -sn 192.168.1.0/24` | Elenco degli host attivi nella sottorete |
| `iperf3 -c <server>` | Misura della banda verso un server iperf3 |
| `nload` | Traffico di rete in tempo reale |
| `vnstat` | Statistiche storiche del traffico |
| `btop` | Monitor di sistema interattivo |

## 🐧 Note su LXC

- **Container non privilegiati**: gli strumenti di rete (`ping`, `tcpdump`, `nmap`, `tshark`) lavorano all'interno del namespace di rete del container. Gli strumenti che leggono l'hardware o il kernel dell'host, come `iotop`, `lspci` o alcune opzioni di `ethtool`, possono mostrare dati parziali o restituire errori: è un limite del container, non dello script.
- **iperf3**: per misurare la banda serve un server iperf3 dall'altra parte del collegamento, avviato con `iperf3 -s`.
- **Snapshot**: prima di sperimentare, fai uno snapshot del container dall'host con `pct snapshot <CTID> pulito`, così torni indietro in un attimo con `pct rollback <CTID> pulito`.

## 🩺 Risoluzione problemi

<details>
<summary><b>Compare <code>[WARN] Not available on this release, skipped: ...</code></b></summary>

Alcuni pacchetti non esistono nella tua versione di Debian, oppure hanno cambiato nome. Lo script li salta e completa il resto dell'installazione. Se ti serve un pacchetto equivalente, aggiungilo con `EXTRA_PACKAGES`.

</details>

<details>
<summary><b>Lo script si ferma con <code>[FAIL]</code></b></summary>

Il dettaglio dell'errore è nel log:

```bash
tail -n 50 /var/log/setup-sandbox.log
```

La causa più frequente è un problema di rete o di DNS nel container. Verifica con `ping -c 3 deb.debian.org`.

</details>

<details>
<summary><b>Il download di Ookla Speedtest fallisce</b></summary>

Il resto dell'installazione prosegue comunque e `speedtest-cli` resta disponibile. Puoi riprovare più tardi rilanciando lo script con `--skip-upgrade --only bandwidth`.

</details>

<details>
<summary><b>Con <code>curl | bash</code> lo script esce senza installare nulla</b></summary>

Senza un terminale collegato lo script non può chiedere conferma, quindi si ferma per sicurezza. Aggiungi `-y`: `curl -fsSL <url> | bash -s -- -y`.

</details>

## 📄 Licenza

Distribuito con licenza [MIT](LICENSE): usalo, modificalo e condividilo liberamente.
