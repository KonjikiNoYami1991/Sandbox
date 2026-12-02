<div align="center">

# 🧪 Proxmox LXC Sandbox

**Da container Debian vuoto a sandbox di rete e diagnostica, con un solo comando.**

![Debian](https://img.shields.io/badge/Debian-12%20%7C%2013-A81D33?logo=debian&logoColor=white)
![Proxmox VE](https://img.shields.io/badge/Proxmox%20VE-LXC-E57000?logo=proxmox&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-script-4EAA25?logo=gnubash&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

🇬🇧 [English](README.md) · 🇮🇹 **Italiano**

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
- [Aggiornamento](#-aggiornamento)
- [Opzioni](#-opzioni)
- [Esempi](#-esempi)
- [Cosa vedi durante l'esecuzione](#-cosa-vedi-durante-lesecuzione)
- [Primi passi nella sandbox](#-primi-passi-nella-sandbox)
- [Guida agli strumenti](docs/TOOLS.it.md) 📖
- [Note su LXC](#-note-su-lxc)
- [Risoluzione problemi](#-risoluzione-problemi)
- [Licenza](#-licenza)

## ✨ Caratteristiche

- 🚀 **Un comando e via**: lo scarichi e lo lanci direttamente dalla shell del container.
- 🧩 **Modulare**: i pacchetti sono divisi in gruppi; installi solo quelli che ti servono.
- 🛡️ **Tollerante**: se un pacchetto non esiste nella tua versione di Debian, viene saltato con un avviso e l'installazione prosegue.
- 🔁 **Rilanciabile**: puoi eseguirlo più volte senza effetti collaterali, ad esempio per aggiungere un gruppo in un secondo momento.
- 🪶 **Leggero**: niente Docker, niente servizi esposti in rete, installazione con `--no-install-recommends`.
- 👀 **Mostra sempre cosa sta facendo**: riga di avanzamento live con spinner, percentuale, tempo trascorso e pacchetto in lavorazione; `-v` per l'output completo di apt.
- 🕒 **Con data e ora**: ogni riga riporta data e ora nel tuo fuso orario reale, rilevato in automatico.
- ⏱️ **Non si pianta**: i comandi che potrebbero bloccarsi hanno un tempo massimo, e lo script prosegue.
- 📝 **Tracciabile**: ogni operazione viene registrata in `/var/log/setup-sandbox.log`.

## 📋 Requisiti

| Requisito | Dettaglio |
|-----------|-----------|
| Sistema | Debian 12 (bookworm) o Debian 13 (trixie) |
| Ambiente | Container LXC su Proxmox VE (privilegiato o non privilegiato) |
| Utente | `root` |
| Rete | Accesso a internet per scaricare i pacchetti |
| Risorse | 1 vCPU · RAM: 1 GB minimo, **2 GB consigliati** (più un po' di swap) · disco: 4 GB minimo, **8 GB consigliati** |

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

## 🔄 Aggiornamento

Per aggiornare tutto (script, `speedtest-menu`, comandi delle città, comandi di supporto), rilancia il comando d'installazione. I pacchetti già installati vengono saltati, quindi ci mette pochi secondi:

```bash
bash <(curl -fsSL "https://raw.githubusercontent.com/KonjikiNoYami1991/Proxmox-LXC-Sandbox/main/setup-sandbox.sh?nocache=$(date +%s)") -y --skip-upgrade
```

La parte `?nocache=...` evita di ricevere una copia tenuta in cache da GitHub, fino a 5 minuti dopo un aggiornamento. La prima riga dell'output mostra la versione in esecuzione.

## 🧰 Cosa viene installato

| Gruppo | A cosa serve | Pacchetti |
|--------|--------------|-----------|
| `base` | Fondamenta del sistema, **sempre incluso** | ca-certificates, gnupg, apt-transport-https, lsb-release, locales, tzdata, sudo, bash-completion, less, man-db, file, bc, whiptail |
| `network` | Diagnostica e analisi di rete | net-tools, iproute2, iputils-ping, iputils-tracepath, iputils-arping, traceroute, mtr-tiny, bind9-dnsutils, ldnsutils, whois, netcat-openbsd, socat, telnet, ethtool, ipcalc, sipcalc, nmap, tcpdump, tshark, arp-scan, fping, hping3, ngrep |
| `bandwidth` | Test di velocità e monitoraggio del traffico | speedtest-cli, iperf3, iperf, nload, iftop, bmon, nethogs, vnstat + Ookla Speedtest CLI |
| `web` | Download, HTTP e connessioni remote | curl, wget, httpie, aria2, openssl, openssh-client, lftp |
| `system` | Monitoraggio e debug del sistema | htop, btop, atop, sysstat, lsof, strace, psmisc, procps, pciutils, usbutils, iotop, ncdu, tree |
| `tools` | Editor, terminale e archivi | vim, nano, tmux, screen, git, jq, rsync, zip, unzip, p7zip-full, xz-utils, zstd |
| `dev` | Scripting e compilazione | python3, python3-pip, python3-venv, build-essential |

Oltre ai pacchetti, lo script:

- 📶 installa il **client ufficiale Ookla Speedtest** come `speedtest-ookla`, in `/usr/local/bin`. Il nome diverso evita il conflitto con `speedtest-cli` di Debian, così hai entrambi;
- 🎛️ aggiunge **`speedtest-menu`**, uno speedtest interattivo: scegli zona, città e server dai menu, senza scrivere, come sul sito. Ogni città principale ha anche un suo comando, es. `speedtest-milan`, `speedtest-frankfurt`, `speedtest-new-york`;
- 🔎 aggiunge il comando **`speedtest-find`**, che cerca i server Speedtest in qualsiasi città o paese, es. `speedtest-find Frankfurt`;
- 🧾 aggiunge il comando **`sandbox-info`**, che riassume OS, risorse, indirizzi IP, gateway e DNS del container;
- 📊 avvia **vnStat**, che comincia a raccogliere le statistiche del traffico di rete;
- 🏠 fa in modo che ogni nuova shell abbia la variabile `HOME` impostata (vedi [Note su LXC](#-note-su-lxc));
- 🌐 genera il locale `en_US.UTF-8`, se manca, senza toccare quello già configurato.

> [!NOTE]
> Puoi vedere l'elenco aggiornato dei gruppi in qualsiasi momento con `./setup-sandbox.sh --list`.

## 🔧 Opzioni

| Opzione | Descrizione |
|---------|-------------|
| `-y`, `--yes` | Non chiede conferma |
| `-v`, `--verbose` | Mostra l'output completo di apt invece della riga di avanzamento |
| `--skip-upgrade` | Salta l'aggiornamento completo del sistema (`apt full-upgrade`) |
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
- senza opzioni, se il container è ancora in UTC (come i template appena creati), il fuso viene rilevato dal tuo IP pubblico tramite `ipinfo.io`, con `ipapi.co` come riserva, e impostato nel sistema;
- con `--keep-timezone` resta il fuso del sistema e non viene contattato nessun servizio esterno.

> [!NOTE]
> Il rilevamento automatico invia una richiesta dal container a `ipinfo.io` (o `ipapi.co`), che vedono il tuo indirizzo IP pubblico. Se preferisci evitarlo, usa `--timezone` o `--keep-timezone`.

**Senza terminale** (ad esempio con `pct exec`), la riga di avanzamento è sostituita da una riga di stato ogni 15 secondi.

## 🏁 Primi passi nella sandbox

| Comando | Cosa fa |
|---------|---------|
| `sandbox-info` | Riepilogo del container |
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

📖 Per tutti gli strumenti, con comandi pratici, server per gli speedtest e server iperf3 pubblici, vedi la **[Guida agli strumenti](docs/TOOLS.it.md)**.

## 🐧 Note su LXC

- **Container non privilegiati**: gli strumenti di rete (`ping`, `tcpdump`, `nmap`, `tshark`) lavorano all'interno del namespace di rete del container. Gli strumenti che leggono l'hardware o il kernel dell'host, come `iotop`, `lspci` o alcune opzioni di `ethtool`, possono mostrare dati parziali o restituire errori: è un limite del container, non dello script.
- **`HOME` in `pct enter`**: una shell aperta con `pct enter` dall'host Proxmox può partire senza la variabile `HOME`. I programmi che salvano le impostazioni nella cartella home allora si comportano male: il client di Ookla, ad esempio, va in crash con `basic_string::_M_construct null not valid`. Lo script risolve in modo permanente: aggiunge `/etc/profile.d/sandbox-home.sh` per le shell di login e un blocco contrassegnato in fondo a `/etc/bash.bashrc` per le shell interattive. Entrambi impostano `HOME` solo se manca, prendendola dalla configurazione dell'utente (`/root` per root). La modifica vale dalla prossima shell che apri. Per annullarla, elimina quel file e il blocco tra i marcatori `proxmox-lxc-sandbox: HOME`.
- **iperf3**: per misurare la banda serve un server iperf3 dall'altra parte del collegamento, avviato con `iperf3 -s`.
- **Snapshot**: prima di sperimentare, fai uno snapshot del container dall'host con `pct snapshot <CTID> pulito`, così torni indietro in un attimo con `pct rollback <CTID> pulito`.

## 🩺 Risoluzione problemi

<details>
<summary><b>Compare <code>[WARN] Not available on this release, skipped: ...</code></b></summary>

Alcuni pacchetti non esistono nella tua versione di Debian, oppure hanno cambiato nome. Lo script li salta e completa il resto dell'installazione. Se ti serve un pacchetto equivalente, aggiungilo con `EXTRA_PACKAGES`.

</details>

<details>
<summary><b>Memoria esaurita: <code>killed</code>, exit code 137, <code>unexpected end of file or stream</code></b></summary>

Estrarre pacchetti grandi, come `libwireshark` (oltre 130 MB), può esaurire la memoria di un container piccolo. Il kernel allora termina il processo: la fase fallisce con exit code **137**, e dpkg può segnalare `unexpected end of file or stream`, perché il decompressore è stato ucciso a metà. Lo script lo riconosce, si ferma e mostra il comando per risolvere. Dai più memoria al container dall'host Proxmox (non serve riavviarlo), poi rilancia lo script: completerà da solo l'installazione interrotta.

```bash
pct set <CTID> --memory 2048 --swap 1024
```

Per confermare che sia stato l'OOM killer, sull'host Proxmox:

```bash
journalctl -k --since "1 hour ago" | grep -iE 'oom|killed process'
```

</details>

<details>
<summary><b>Spazio su disco insufficiente / <code>No space left on device</code></b></summary>

Prima di installare, lo script confronta lo spazio richiesto da apt con quello libero e si ferma se non basta. Se vedi `error processing archive ... (--unpack)` o `No space left on device`, il disco del container è pieno. Controlla con `df -h /`, poi ingrandisci il disco dall'host Proxmox e rilancia lo script:

```bash
pct resize <CTID> rootfs +4G
```

</details>

<details>
<summary><b>Lo script si ferma con <code>[FAIL]</code></b></summary>

Lo script mostra le righe di errore di apt subito sotto la riga `[FAIL]`. Se un'installazione fallisce, prima ripara il sistema dei pacchetti (svuota la cache dei pacchetti, poi `dpkg --configure -a` e `apt-get -f install`) e ritenta una volta. Questo risolve anche i download danneggiati. All'avvio ripara anche i pacchetti lasciati a metà, danneggiati o con dipendenze mancanti da un'esecuzione precedente, e alla fine ricontrolla il sistema dei pacchetti: se qualcosa non va ancora, termina con **Sandbox ready, with warnings** invece di **Sandbox ready!** Il dettaglio completo è nel log:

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
<summary><b>Sembra bloccato</b></summary>

Guarda la riga di avanzamento: se il contatore del tempo va avanti, lo script sta lavorando. Alcune fasi, come l'aggiornamento del sistema su un container appena creato, possono richiedere diversi minuti. Per vedere esattamente cosa sta facendo apt, lancialo con `-v`, oppure segui il log da una seconda shell:

```bash
tail -f /var/log/setup-sandbox.log
```

</details>

<details>
<summary><b>Con <code>curl | bash</code> lo script esce senza installare nulla</b></summary>

Senza un terminale collegato lo script non può chiedere conferma, quindi si ferma per sicurezza. Aggiungi `-y`: `curl -fsSL <url> | bash -s -- -y`.

</details>

## 📄 Licenza

Distribuito con licenza [MIT](LICENSE): usalo, modificalo e condividilo liberamente.
