<div align="center">

# 🧰 Guida agli strumenti

**Comandi pratici per ogni strumento installato da Linux Sandbox.**

🇬🇧 [English](TOOLS.md) · 🇮🇹 **Italiano** · ⬅️ [Torna al README](../README.it.md)

</div>

---

> [!IMPORTANT]
> Scansiona, intercetta e metti sotto stress **solo reti e host tuoi o che hai il permesso di testare**. Strumenti come `nmap`, `hping3` e `tcpdump` sono strumenti di diagnostica legittimi, ma usarli contro terzi può essere illegale.

Gli esempi usano `eth0`, il nome abituale dell'interfaccia nei container LXC e Docker. In una VM o su una macchina fisica spesso si chiama `ens18`, `enp0s3` o simili: trova la tua con `ip -br a`. Sostituisci `eth0`, `192.168.1.0/24` e gli altri valori di esempio con i tuoi.

## 📑 Indice

- [Programmi guidati](#-programmi-guidati)
- [Test di velocità](#-test-di-velocità)
  - [Speedtest interattivo](#speedtest-interattivo-speedtest-menu)
  - [Ookla Speedtest CLI](#ookla-speedtest-cli-speedtest-ookla)
  - [speedtest-cli](#speedtest-cli)
  - [Trovare server ovunque](#trovare-server-ovunque-speedtest-find)
  - [Server di riferimento](#server-di-riferimento)
  - [iperf3](#iperf3)
- [Interfacce, indirizzi e rotte](#-interfacce-indirizzi-e-rotte)
- [Connettività e percorso](#-connettività-e-percorso)
- [DNS e domini](#-dns-e-domini)
- [Scoperta della rete](#-scoperta-della-rete)
- [Cattura dei pacchetti](#-cattura-dei-pacchetti)
- [Porte, socket e connessioni dirette](#-porte-socket-e-connessioni-dirette)
- [Monitoraggio del traffico](#-monitoraggio-del-traffico)
- [HTTP, TLS e download](#-http-tls-e-download)
- [SNMP e WireGuard](#️-snmp-e-wireguard)
- [Dischi, condivisioni e storage](#-dischi-condivisioni-e-storage)
- [Monitoraggio e debug del sistema](#-monitoraggio-e-debug-del-sistema)
- [Terminale e file](#-terminale-e-file)
- [Ricette di diagnostica](#-ricette-di-diagnostica)
- [Fonti](#-fonti)

---

## 🧭 Programmi guidati

Non serve conoscere i comandi. Questi programmi fanno al posto tuo i lavori più comuni, un passo alla volta. Ognuno:

- dice con parole semplici cosa sta per controllare e perché;
- mostra il **comando esatto** che lancia, così lo impari e puoi ripeterlo a mano;
- spiega cosa significa il risultato, con un verdetto: `[ OK ]`, `[ !! ]` (attenzione) o `[FAIL]`;
- chiude con un riepilogo e l'elenco dei comandi usati.

Sono comandi normali: scrivi il nome da qualsiasi cartella.

```bash
sandbox-menu
```

| Comando | La domanda a cui risponde | Cosa controlla |
|---------|---------------------------|----------------|
| `sandbox-menu` | Da dove comincio? | Menu con tutti i programmi qui sotto, più lo speedtest e il riepilogo del sistema |
| `sandbox-internet` | La connessione è sana? Dov'è il problema? | Rotta predefinita, gateway, internet per indirizzo, DNS, un sito web; a richiesta la qualità di tutto il percorso |
| `sandbox-host 192.168.1.10 443` | Perché non raggiungo questo host o servizio? | Nome, rotta, ping, ARP in rete locale, la porta (aperta, rifiutata o filtrata), il percorso |
| `sandbox-dns example.com` | I nomi funzionano, e quanto in fretta? | Il tuo DNS a confronto con tre pubblici: risposte e tempi |
| `sandbox-web https://example.com` | Un sito risponde? | Tempo di ogni fase della richiesta, stato HTTP, certificato e giorni alla scadenza |
| `sandbox-lan` | Quali dispositivi ci sono nella mia rete? | Scansione della tua rete: indirizzo, MAC e produttore di ogni dispositivo |
| `sandbox-nas 192.168.1.20` | Il NAS è raggiungibile, e quanto è veloce? | Ping, servizi per i file (SMB, NFS, SSH), elenco delle condivisioni, velocità della rete con iperf3, velocità di una condivisione montata |
| `sandbox-disk` | Che dischi ci sono, sono in salute, quanto sono veloci? | Dischi e partizioni, spazio libero, salute SMART, velocità di lettura e scrittura di una cartella |
| `sandbox-traffic` | Chi sta usando la rete? | Traffico nel tempo (vnStat), poi in diretta per connessione o per programma |

Senza argomenti chiedono quello che serve (quale host, quale cartella), proponendo un valore predefinito. Opzioni, da mettere prima degli argomenti:

| Opzione | Cosa fa |
|---------|---------|
| `-n`, `--dry-run` | Mostra e spiega i comandi **senza eseguirli**: utile per imparare, o per vedere cosa farebbe un programma |
| `-y`, `--yes` | Non chiede conferma prima dei passi più lunghi o pesanti e usa i valori predefiniti: comodo negli script |
| `--lang it` / `--lang en` | Lingua delle spiegazioni. Di default è la lingua del sistema; il menu ha una voce per cambiarla, e la ricorda |
| `-h`, `--help` | Aiuto breve |

Un esempio, con le spiegazioni in italiano e senza eseguire nulla:

```bash
sandbox-host --lang it --dry-run 192.168.1.10 443
```

> [!NOTE]
> I programmi leggono e misurano soltanto: non cambiano nulla sul sistema né sulla rete. Due scrivono un file temporaneo, che eliminano alla fine: `sandbox-disk` e `sandbox-nas`, quando chiedi di misurare la velocità di una cartella (256 MB). `sandbox-lan` scansiona la rete a cui sei collegato: usalo solo su reti tue o che sei autorizzato a provare.

Rilanciare lo script di setup aggiorna i programmi.

---

## 📶 Test di velocità

### Speedtest interattivo: `speedtest-menu`

Il modo più semplice per fare uno speedtest, come sul sito, **senza scrivere comandi**: si sceglie tutto dai menu, con le frecce e Invio.

```bash
speedtest-menu
```

| Voce del menu | Cosa fa |
|---------------|---------|
| Quick test | Test sul server migliore, scelto in automatico da Ookla |
| Nearby servers | Elenco dei server più vicini a te, ne scegli uno |
| Italy / Europe / Americas / Asia, Oceania, Africa | Scegli una città, poi uno dei suoi server |
| Search a city or provider | Per i luoghi che non sono negli elenchi (l'unica voce in cui si scrive) |
| Results history | Gli ultimi 30 risultati: data, server, download, upload, ping |
| Which server should I choose? | Breve guida, vedi [Quale scegliere](#server-di-riferimento) |

Come funziona:

1. Scegli una zona, poi una città: il menu scarica l'elenco dei server **attivi in quel momento** in quella città, dalla stessa ricerca pubblica usata da speedtest.net, quindi non invecchia mai.
2. Scegli un server: il test parte e mostra il server in uso e una riga in diretta per ogni fase (ping, download, upload), con il valore corrente e la percentuale.
3. Alla fine compare un riquadro riassuntivo (download, upload, ping, pacchetti persi) e il risultato viene salvato nello storico. Premi Invio per tornare al menu e provare un altro server.

La prima volta il menu ti chiede di accettare la licenza e l'informativa privacy di Ookla (Sì/No). Lo storico è salvato in `~/.local/share/speedtest-menu/history.csv`, che puoi aprire con un foglio di calcolo.

**Un comando per ogni città.** Per saltare i primi menu, ogni città degli elenchi ha anche un suo comando, che apre direttamente i suoi server:

| Zona | Comandi |
|------|----------|
| 🇮🇹 Italia | `speedtest-milan` · `speedtest-rome` · `speedtest-turin` · `speedtest-bologna` · `speedtest-florence` · `speedtest-naples` · `speedtest-venice` · `speedtest-genoa` · `speedtest-padua` · `speedtest-verona` · `speedtest-bari` · `speedtest-palermo` · `speedtest-catania` · `speedtest-cagliari` |
| 🇪🇺 Europa | `speedtest-frankfurt` · `speedtest-munich` · `speedtest-berlin` · `speedtest-amsterdam` · `speedtest-paris` · `speedtest-london` · `speedtest-madrid` · `speedtest-barcelona` · `speedtest-zurich` · `speedtest-vienna` · `speedtest-brussels` · `speedtest-warsaw` · `speedtest-prague` · `speedtest-stockholm` · `speedtest-lisbon` |
| 🌎 Americhe | `speedtest-new-york` · `speedtest-los-angeles` · `speedtest-chicago` · `speedtest-miami` · `speedtest-toronto` · `speedtest-sao-paulo` · `speedtest-mexico-city` |
| 🌏 Asia, Oceania, Africa | `speedtest-tokyo` · `speedtest-singapore` · `speedtest-hong-kong` · `speedtest-mumbai` · `speedtest-dubai` · `speedtest-sydney` · `speedtest-johannesburg` |

> [!TIP]
> **Quale scegliere?** Parti dalla tua città, o dalla più vicina: prova prima il server del tuo provider, poi quello di un altro provider. Poi prova un grande nodo europeo (`speedtest-milan`, `speedtest-frankfurt`, `speedtest-amsterdam`) per vedere le prestazioni internazionali. Le città lontane (`speedtest-new-york`, `speedtest-tokyo`) mostrano i collegamenti a lunga distanza: lì velocità più basse e latenze più alte sono normali.

Rilanciando lo script di setup, `speedtest-menu` viene aggiornato e i comandi delle città rigenerati.

### Ookla Speedtest CLI (`speedtest-ookla`)

Il client ufficiale di Ookla, l'azienda di speedtest.net. Lo script lo installa come `speedtest-ookla`, così non va in conflitto con `speedtest-cli` della distribuzione.

**Primo avvio.** Ookla chiede di accettare la licenza e l'informativa sulla privacy. Accettale una volta passando entrambe le opzioni. L'accettazione viene poi ricordata per quell'utente, quindi le volte successive non le chiede più:

```bash
speedtest-ookla --accept-license --accept-gdpr
```

| Comando | Cosa fa |
|---------|---------|
| `speedtest-ookla` | Test sul server scelto in automatico da Ookla, di solito il più vicino |
| `speedtest-ookla -L` | Elenco dei server vicini con il loro ID |
| `speedtest-ookla -s 7839` | Test su un server preciso, indicato per ID |
| `speedtest-ookla -o speedtest.example.net` | Test su un server indicato per nome host |
| `speedtest-ookla --selection-details` | Mostra come è stato scelto il server (latenza di ogni candidato) |
| `speedtest-ookla -I eth0` | Usa una specifica interfaccia di rete |
| `speedtest-ookla -i 192.168.1.50` | Usa uno specifico indirizzo IP di origine |
| `speedtest-ookla -u Mbps` | Unità fissa (`bps`, `kbps`, `Mbps`, `Gbps`, `B/s`, `kB/s`, `MB/s`, `GB/s`) |
| `speedtest-ookla -a` | Unità automatica, in bit decimali (Mbps, Gbps...); `-A` per i byte, `-b` e `-B` per i prefissi binari |
| `speedtest-ookla -P 0` | Numero di decimali, da 0 a 8 (predefinito 2) |
| `speedtest-ookla -p no` | Senza barra di avanzamento, output più pulito per i log |
| `speedtest-ookla -f json-pretty` | Output JSON leggibile |
| `speedtest-ookla -f csv --output-header` | Output CSV con intestazione, comodo per i fogli di calcolo |

> [!NOTE]
> Il client di Ookla salva le sue impostazioni in `~/.config/ookla` e va in crash con `basic_string::_M_construct null not valid` se la variabile `HOME` non è impostata, cosa che può capitare in una shell aperta dall'host di un container (`pct enter`, `lxc-attach`). Il comando `speedtest-ookla` installato dallo script imposta `HOME` in automatico. Con un'installazione precedente, lancialo come `HOME=/root speedtest-ookla`, oppure rilancia lo script di setup.

Altri formati per `-f`: `human-readable` (predefinito), `csv`, `tsv`, `json`, `jsonl`, `json-pretty`.

Comandi pronti:

```bash
# Solo download, upload e latenza, in Mbps
speedtest-ookla -f json | jq '{down_mbps: (.download.bandwidth*8/1e6), up_mbps: (.upload.bandwidth*8/1e6), ping_ms: .ping.latency}'
```

```bash
# Aggiunge una riga CSV a un file, ad esempio da cron
speedtest-ookla -f csv >> ~/speedtest-storico.csv
```

```bash
# Lo stesso test su tre server, uno dopo l'altro
for id in 7839 4302 27363; do speedtest-ookla -s "$id" -p no; done
```

> [!TIP]
> Il link stampato alla fine (`Result URL`) apre il risultato su speedtest.net e si può condividere.

### speedtest-cli

Il client open source in Python, dai repository della distribuzione. È disponibile anche come `speedtest`: in questa sandbox `speedtest` è il client Python e `speedtest-ookla` quello ufficiale.

| Comando | Cosa fa |
|---------|---------|
| `speedtest-cli` | Test sul server migliore |
| `speedtest-cli --simple` | Solo ping, download e upload |
| `speedtest-cli --list` | I server più vicini a te (circa 100), ordinati per distanza, con ID |
| `speedtest-cli --list \| grep -i vodafone` | Filtra i server vicini per provider o città |
| `speedtest-cli --server 7839` | Test su un server preciso, indicato per ID |
| `speedtest-cli --no-upload` | Solo download |
| `speedtest-cli --bytes` | Risultati in byte invece che in bit |
| `speedtest-cli --secure` | Comunica con i server in HTTPS |
| `speedtest-cli --share` | Genera un'immagine del risultato da condividere |
| `speedtest-cli --json` | Output JSON |

> [!NOTE]
> Gli ID dei server sono gli stessi per i due client: un ID trovato con uno funziona anche con l'altro. Su connessioni veloci, da qualche centinaio di Mbps in su, il client Python può sottostimare la velocità. Per le linee in fibra da 1 Gbps o più, fidati di `speedtest-ookla`.

### Trovare server ovunque: `speedtest-find`

`speedtest-ookla -L` e `speedtest-cli --list` mostrano solo i server **vicini a te**. Per trovare server in un'altra città o in un altro paese usa `speedtest-find`, un piccolo comando aggiunto dallo script. Usa la stessa ricerca pubblica dei server del sito speedtest.net:

| Comando | Cosa fa |
|---------|---------|
| `speedtest-find Frankfurt` | Server a Francoforte, con ID, provider e host |
| `speedtest-find -n 50 Tokyo` | Fino a 50 risultati (predefinito 20, massimo 100) |
| `speedtest-find Vodafone` | Ricerca per nome del provider |
| `speedtest-find --json London` | Risposta JSON grezza, per gli script |

```text
ID      PROVIDER                       LOCATION                 COUNTRY            HOST
10010   fdcservers.net                 Frankfurt                Germany            ...
```

Poi fai il test sul server che preferisci con `speedtest-ookla -s <ID>`.

> [!TIP]
> Cerca per **nome della città in inglese** (Munich, Rome, Vienna) o per provider. I nomi dei paesi non sempre vengono riconosciuti.

### Server di riferimento

Gli ID dei server cambiano nel tempo: i server vengono aggiunti, spostati e dismessi. Controllali sempre prima di farci affidamento:

```bash
speedtest-ookla -L
```

```bash
speedtest-find Milan
```

**Italia (esempi).** Gli ID qui sotto vengono da test pubblicati dagli utenti sul forum FibraClick, non da un elenco ufficiale di Ookla. Alcuni potrebbero non essere raggiungibili da tutte le reti. Quelli segnati con ✓ sono stati trovati nella ricerca pubblica dei server di Ookla per la loro città il 28 dicembre 2026; i server che non c'erano più sono stati tolti.

| Città | Provider | ID |
|-------|----------|----|
| Milano | TIM ✓ | `3667` |
| Milano | Fastweb ✓ | `7839` |
| Milano | Vodafone ✓ | `4302` |
| Milano | Wind Tre ✓ | `27363` |
| Milano | Iliad ✓ | `65035` |
| Roma | Vodafone ✓ | `11842` |
| Roma | Iliad ✓ | `65036` |

**Paesi principali (esempi).** Raccolti da elenchi della community, post nei forum e pagine dei provider: alcuni hanno qualche anno. Quelli segnati con ✓ sono stati trovati nella ricerca pubblica dei server di Ookla il 28 dicembre 2026, e quelli non più presenti sono stati tolti (Vivo non è verificabile, perché San Paolo ha più server di quanti ne restituisca una ricerca). Verificali con `speedtest-find <città>` prima di farci affidamento.

| Paese | Città | Provider | ID |
|-------|-------|----------|----|
| 🇩🇪 Germania | Francoforte | fdcservers.net ✓ | `10010` |
| 🇳🇱 Paesi Bassi | Amsterdam | fdcservers.net ✓ | `9913` |
| 🇫🇷 Francia | Parigi | fdcservers.net ✓ | `6027` |
| 🇬🇧 Regno Unito | Londra | Coreix ✓ | `8066` |
| 🇬🇧 Regno Unito | Londra | Structured Communications ✓ | `11445` |
| 🇨🇦 Canada | Toronto | Nexicom ✓ | `826` |
| 🇧🇷 Brasile | San Paolo | Claro ✓ | `18103` |
| 🇧🇷 Brasile | San Paolo | Vivo | `6696` |
| 🇧🇷 Brasile | San Paolo | ASAP Global Telecom ✓ | `7690` |
| 🇯🇵 Giappone | Tokyo | IPA CyberLab 400G ✓ | `48463` |
| 🇸🇬 Singapore | Singapore | Singtel ✓ | `13623` |
| 🇸🇬 Singapore | Singapore | ViewQwest ✓ | `2054` |
| 🇮🇳 India | Mumbai | Airtel ✓ | `19081` |
| 🇦🇺 Australia | Sydney | Optus ✓ | `1267` |

Per qualsiasi altro paese o città, `speedtest-find` ti dà l'elenco aggiornato.

**Quale scegliere:**

- **Il server del tuo provider** ti dice se ricevi la velocità che paghi, ed è quello che l'assistenza del provider ti chiederà di usare.
- **Il server di un altro provider** mostra quanto bene il tuo provider è collegato al resto di internet. È più vicino all'uso reale.
- **Un server all'estero**, come Francoforte, uno dei principali punti di interscambio europei, mostra le prestazioni internazionali.
- Fai **almeno tre test**, in momenti diversi della giornata, e confrontali.

### iperf3

Misura la banda effettiva tra due macchine che controlli tu, ad esempio tra due VM o container, tra la sandbox e il NAS, o tra due sedi collegate in VPN. A differenza di uno speedtest, misura **la tua** rete, non internet.

Sulla macchina che riceve:

```bash
iperf3 -s
```

Sulla sandbox:

| Comando | Cosa fa |
|---------|---------|
| `iperf3 -c 192.168.1.10` | Test TCP di 10 secondi, sandbox → server |
| `iperf3 -c 192.168.1.10 -R` | Direzione inversa, server → sandbox |
| `iperf3 -c 192.168.1.10 --bidir` | Entrambe le direzioni contemporaneamente |
| `iperf3 -c 192.168.1.10 -P 4` | 4 flussi paralleli, utile per saturare i collegamenti veloci |
| `iperf3 -c 192.168.1.10 -t 30` | Test di 30 secondi |
| `iperf3 -c 192.168.1.10 -u -b 500M` | UDP a 500 Mbit/s, riporta jitter e pacchetti persi |
| `iperf3 -c 192.168.1.10 -J` | Output JSON |
| `iperf3 -c 192.168.1.10 -p 5202` | Porta diversa (predefinita `5201`) |

**Server iperf3 pubblici.** Su internet esistono anche server iperf3 pubblici. Spesso sono occupati, perché molti accettano un test alla volta, e i loro indirizzi cambiano. Elenchi mantenuti dalla community:

- [iperf3serverlist.net](https://iperf3serverlist.net/), il più completo
- [R0GGER/public-iperf3-servers](https://github.com/R0GGER/public-iperf3-servers) su GitHub
- [iperf.fr - server pubblici](https://iperf.fr/iperf-servers.php)

Due esempi, da verificare su quegli elenchi prima dell'uso:

```bash
# HostKey, Milano, porta 5201
iperf3 -c spd-itsrv.hostkey.com -p 5201
```

```bash
# Scaleway, Parigi (Francia), porte 5200-5209
iperf3 -c ping.online.net -p 5201
```

Se compare `the server is busy running a test`, aspetta un momento o prova un'altra porta o un altro server.

---

## 🔌 Interfacce, indirizzi e rotte

| Comando | Cosa fa |
|---------|---------|
| `ip -br a` | Tutte le interfacce con i loro indirizzi, una per riga |
| `ip -br link` | Stato delle interfacce (UP/DOWN) e indirizzo MAC |
| `ip r` | Tabella di routing |
| `ip route get 1.1.1.1` | Quale interfaccia e quale gateway servono per raggiungere un indirizzo |
| `ip -6 r` | Tabella di routing IPv6 |
| `ip neigh` | Tabella ARP / vicini |
| `ip -s link show eth0` | Contatori dell'interfaccia: byte, pacchetti, errori, scarti |
| `ifconfig` / `route -n` / `arp -n` / `netstat -rn` | Gli equivalenti classici di `net-tools` |
| `ethtool eth0` | Velocità e duplex del collegamento (spesso limitato dentro un container; in una VM mostra la scheda virtuale) |
| `ipcalc 192.168.1.0/24` | Rete, broadcast e intervallo di host di una sottorete |
| `sipcalc 192.168.1.0/24` | Lo stesso, più dettagliato; supporta anche IPv6 |
| `curl -s ifconfig.me` | Il tuo indirizzo IPv4 pubblico |
| `curl -s -6 ifconfig.me` | Il tuo indirizzo IPv6 pubblico, se ne hai uno |

---

## 🧭 Connettività e percorso

| Comando | Cosa fa |
|---------|---------|
| `ping -c 4 1.1.1.1` | 4 richieste ICMP echo |
| `ping -c 100 -i 0.2 1.1.1.1` | 100 ping ogni 0,2 s, controllo rapido della perdita di pacchetti |
| `ping -M do -s 1472 1.1.1.1` | Test MTU: 1472 + 28 byte di intestazione = 1500 byte, senza frammentazione |
| `fping -a -g 192.168.1.0/24 2>/dev/null` | Quali host della sottorete rispondono al ping |
| `fping -c 10 1.1.1.1 8.8.8.8 9.9.9.9` | Confronta più destinazioni in parallelo |
| `mtr 1.1.1.1` | Traceroute live con perdita e latenza di ogni salto (`q` per uscire) |
| `mtr -rwzc 100 1.1.1.1` | Report su 100 cicli con numeri AS, ottimo da girare all'assistenza |
| `traceroute 1.1.1.1` | Traceroute classico (UDP) |
| `traceroute -T -p 443 example.com` | Traceroute TCP sulla porta 443, passa la maggior parte dei firewall |
| `tracepath 1.1.1.1` | Traceroute che scopre anche l'MTU del percorso |
| `arping -c 3 192.168.1.1` | Ping di livello 2: verifica un host della rete locale anche se blocca l'ICMP |
| `hping3 -S -p 443 -c 3 example.com` | Invia pacchetti TCP SYN alla porta 443, un "ping TCP" |

> [!TIP]
> In `mtr`, una perdita che compare su un salto intermedio ma **non** sui successivi di solito è solo un router che dà bassa priorità all'ICMP, non una perdita reale. Conta solo la perdita che prosegue fino all'ultimo salto.

---

## 🌐 DNS e domini

| Comando | Cosa fa |
|---------|---------|
| `dig example.com` | Record A, output completo |
| `dig +short example.com` | Solo l'indirizzo |
| `dig AAAA example.com` | Indirizzo IPv6 |
| `dig MX example.com +short` | Server di posta |
| `dig TXT example.com +short` | Record TXT (SPF, verifiche...) |
| `dig @1.1.1.1 example.com` | Interroga un server DNS preciso |
| `dig +trace example.com` | Segue la risoluzione a partire dai server radice |
| `dig -x 8.8.8.8 +short` | Risoluzione inversa (PTR) |
| `nslookup example.com` | Interrogazione classica |
| `drill -D example.com` | Interrogazione con DNSSEC (ldnsutils) |
| `whois example.com` | Dati di registrazione del dominio |
| `whois 8.8.8.8` | A chi appartiene un indirizzo IP / una rete |
| `cat /etc/resolv.conf` | I server DNS usati dal sistema (con systemd-resolved, es. su Ubuntu, mostra `127.0.0.53`: usa `resolvectl dns`) |

Confronta il tempo di risposta di più resolver:

```bash
for s in 1.1.1.1 8.8.8.8 9.9.9.9; do echo -n "$s: "; dig @"$s" example.com | awk '/Query time/ {print $4 " ms"}'; done
```

---

## 🔭 Scoperta della rete

| Comando | Cosa fa |
|---------|---------|
| `arp-scan -l` | Tutti i dispositivi della rete locale, con indirizzo MAC e produttore |
| `arp-scan -I eth0 192.168.1.0/24` | Lo stesso, su un'interfaccia e una sottorete precise |
| `nmap -sn 192.168.1.0/24` | Solo gli host attivi, senza scansione delle porte |
| `nmap 192.168.1.10` | Le 1000 porte TCP più comuni |
| `nmap -p- 192.168.1.10` | Tutte le 65535 porte TCP |
| `nmap -sV 192.168.1.10` | Riconosce i servizi e le versioni sulle porte aperte |
| `nmap -O 192.168.1.10` | Prova a indovinare il sistema operativo |
| `nmap -sU --top-ports 50 192.168.1.10` | Le 50 porte UDP più comuni (lento) |
| `nmap -p 22,80,443 192.168.1.0/24 --open` | Host della sottorete con quelle porte aperte |
| `nmap --script ssl-enum-ciphers -p 443 example.com` | Versioni TLS e cifrari offerti da un server |

---

## 🎣 Cattura dei pacchetti

| Comando | Cosa fa |
|---------|---------|
| `tcpdump -i eth0 -n` | Tutto il traffico, senza risolvere i nomi |
| `tcpdump -i eth0 -n host 192.168.1.10` | Traffico da o verso un host |
| `tcpdump -i eth0 -n port 53` | Solo il traffico DNS |
| `tcpdump -i eth0 -n icmp` | Solo ping ed errori ICMP |
| `tcpdump -i eth0 -n 'tcp[tcpflags] & (tcp-syn\|tcp-ack) == tcp-syn'` | Solo le nuove connessioni TCP (SYN senza ACK) |
| `tcpdump -i eth0 -w cattura.pcap` | Salva su file, da aprire poi con Wireshark |
| `tcpdump -r cattura.pcap -n` | Legge una cattura salvata |
| `tshark -i eth0` | Wireshark nel terminale |
| `tshark -i eth0 -Y dns -T fields -e dns.qry.name` | I nomi di dominio che vengono risolti, in diretta |
| `tshark -r cattura.pcap -q -z conv,ip` | Statistiche delle conversazioni in una cattura |
| `ngrep -d eth0 -q 'GET\|POST' port 80` | Cerca del testo dentro i pacchetti non cifrati |

> [!TIP]
> Per analizzare una cattura con Wireshark grafico sul tuo PC, salvala con `-w cattura.pcap` e copiala fuori con `scp`, oppure dall'host di un container: `pct pull <CTID> /root/cattura.pcap cattura.pcap` (Proxmox VE), `incus file pull <nome>/root/cattura.pcap .` (Incus), `docker cp <nome>:/root/cattura.pcap .` (Docker).

---

## 🔗 Porte, socket e connessioni dirette

| Comando | Cosa fa |
|---------|---------|
| `ss -tulpn` | Porte TCP/UDP in ascolto e i processi che le usano |
| `ss -tn state established` | Connessioni TCP attive |
| `netstat -tulpn` | L'equivalente classico di `net-tools` |
| `lsof -i :443` | Quale processo sta usando la porta 443 |
| `nc -zv 192.168.1.10 22` | La porta TCP 22 è aperta? |
| `nc -zv 192.168.1.10 20-25` | Controlla un intervallo di porte |
| `nc -l -p 9000` | Ascolta sulla porta 9000 (per testare la raggiungibilità da un altro host) |
| `nc 192.168.1.10 9000` | Si collega e invia il testo che scrivi |
| `socat - TCP:example.com:80` | Connessione TCP diretta, come nc |
| `socat TCP-LISTEN:8080,fork TCP:192.168.1.10:80` | Semplice inoltro di porta |
| `telnet example.com 25` | Dialoga a mano con un protocollo testuale (SMTP, HTTP...) |
| `ssh utente@192.168.1.10` | Sessione SSH |

---

## 📈 Monitoraggio del traffico

| Comando | Cosa fa |
|---------|---------|
| `nload eth0` | Grafico live della banda in entrata e in uscita |
| `iftop -i eth0 -n` | Banda per singola connessione, in diretta |
| `iftop -i eth0 -n -P` | Lo stesso, mostrando le porte |
| `nethogs eth0` | Banda per processo |
| `bmon` | Panoramica di tutte le interfacce con grafici |
| `vnstat` | Totali del traffico raccolti in background |
| `vnstat -h` / `-d` / `-m` | Per ora / giorno / mese |
| `vnstat -l -i eth0` | Modalità live con riepilogo finale |

> [!NOTE]
> Dopo l'installazione, `vnstat` ha bisogno di qualche minuto prima di mostrare dei dati.

---

## 🌍 HTTP, TLS e download

| Comando | Cosa fa |
|---------|---------|
| `curl -I https://example.com` | Solo le intestazioni della risposta |
| `curl -sSL -o file.iso https://example.com/file.iso` | Download seguendo i redirect |
| `curl -v https://example.com -o /dev/null` | Dettaglio completo della connessione (DNS, TLS, intestazioni) |
| `curl -s -o /dev/null -w "dns %{time_namelookup}s · connect %{time_connect}s · tls %{time_appconnect}s · primo byte %{time_starttransfer}s · totale %{time_total}s\n" https://example.com` | Tempi di ogni fase di una richiesta |
| `curl -o /dev/null https://proof.ovh.net/files/1Gb.dat` | Scarica un file di prova grande per misurare la velocità |
| `http GET https://httpbin.org/get` | Richiesta HTTP leggibile (httpie) |
| `http POST https://httpbin.org/post nome=test` | POST in JSON (httpie) |
| `wget -c https://example.com/file.iso` | Download che riprende se interrotto |
| `aria2c -x 8 https://example.com/file.iso` | Download con 8 connessioni parallele |
| `openssl s_client -connect example.com:443 -servername example.com </dev/null` | Handshake TLS e catena dei certificati |
| `echo \| openssl s_client -connect example.com:443 -servername example.com 2>/dev/null \| openssl x509 -noout -dates -subject -issuer` | Scadenza, soggetto ed emittente del certificato |
| `lftp ftp://utente@ftp.example.com` | Client FTP/SFTP |

---

## 🛰️ SNMP e WireGuard

**SNMP** legge contatori e stato di switch, router, access point, NAS e UPS che lo hanno attivo.

| Comando | Cosa fa |
|---------|---------|
| `snmpwalk -v2c -c public 192.168.1.1 1.3.6.1.2.1.1` | Descrizione, nome, posizione e uptime di un dispositivo |
| `snmpget -v2c -c public 192.168.1.1 1.3.6.1.2.1.1.3.0` | Solo l'uptime |
| `snmpwalk -v2c -c public 192.168.1.1 1.3.6.1.2.1.2.2.1.2` | Nomi delle interfacce di rete |
| `snmpwalk -v2c -c public 192.168.1.1 1.3.6.1.2.1.31.1.1.1.6` | Byte ricevuti su ogni interfaccia (contatori a 64 bit) |
| `snmpwalk -v3 -l authPriv -u utente -a SHA -A <password-auth> -x AES -X <password-priv> 192.168.1.1 1.3.6.1.2.1.1` | Lo stesso con SNMPv3, autenticato e cifrato |

> [!NOTE]
> Gli esempi usano OID numerici perché funzionano ovunque: su Debian e Ubuntu i file che traducono nomi come `sysUpTime` (le MIB) non sono installati di default. `public` è la community predefinita più comune, sostituiscila con la tua. SNMP v1 e v2c inviano la community in chiaro: preferisci la v3 dove il dispositivo la supporta.

Gli strumenti di **WireGuard**, per creare le chiavi e attivare o disattivare un tunnel VPN.

| Comando | Cosa fa |
|---------|---------|
| `wg genkey \| tee private.key \| wg pubkey > public.key` | Crea una coppia di chiavi |
| `wg show` | Tunnel attivi, peer, ultimo handshake e traffico |
| `wg-quick up wg0` | Attiva il tunnel descritto in `/etc/wireguard/wg0.conf` |
| `wg-quick down wg0` | Lo disattiva |

> [!NOTE]
> WireGuard vive nel kernel. Una VM o una macchina fisica hanno tutto il necessario. Un container usa il kernel dell'host: il modulo deve essere caricato sull'host e il container deve poter creare interfacce di rete (in Docker `--cap-add=NET_ADMIN`).

---

## 💾 Dischi, condivisioni e storage

**Condivisioni di rete (SMB/CIFS)**, come quelle di un NAS o di un PC Windows.

| Comando | Cosa fa |
|---------|---------|
| `smbclient -L //192.168.1.20 -U utente` | Elenca le condivisioni di un server |
| `smbclient -L //192.168.1.20 -N` | Lo stesso, senza password (accesso guest) |
| `smbclient //192.168.1.20/share -U utente` | Apre una condivisione con un prompt simile a FTP (`ls`, `get`, `put`, `exit`) |
| `smbclient //192.168.1.20/share -U utente -c 'ls'` | Esegue un solo comando ed esce, comodo negli script |
| `mount -t cifs //192.168.1.20/share /mnt -o username=utente,vers=3.1.1` | Monta una condivisione come cartella (VM, macchina fisica o container privilegiato) |
| `rclone config` | Configurazione guidata di un remote: SMB, SFTP, WebDAV, S3 e molti servizi cloud |
| `rclone lsd remote:` | Cartelle di un remote configurato |
| `rclone copy -P cartella remote:backup` | Copia una cartella sul remote, con avanzamento |
| `rclone sync -P --dry-run cartella remote:backup` | Mostra cosa cambierebbe una sincronizzazione, senza farla |

> [!NOTE]
> Il client NFS non viene installato, perché su Debian e Ubuntu porta con sé `rpcbind`, un servizio in ascolto sulla rete. Se ti serve, aggiungilo tu: `EXTRA_PACKAGES="nfs-common" ./setup-sandbox.sh -y --skip-upgrade` (`nfs-utils` su Fedora, Arch e Alpine).

**Velocità di un disco o di una condivisione.**

| Comando | Cosa fa |
|---------|---------|
| `fio --name=write --filename=/mnt/fio.test --size=1G --bs=1M --rw=write --direct=1 --end_fsync=1` | Scrittura sequenziale di 1 GB |
| `fio --name=read --filename=/mnt/fio.test --size=1G --bs=1M --rw=read --direct=1` | Lettura sequenziale dello stesso file |
| `fio --name=random --filename=/mnt/fio.test --size=1G --bs=4k --rw=randrw --direct=1 --numjobs=4 --group_reporting --runtime=30 --time_based` | Letture e scritture casuali da 4k per 30 secondi, 4 processi |
| `pv file-grande.iso > /mnt/file-grande.iso` | Copia un file mostrando velocità, avanzamento e tempo rimasto |
| `hdparm -Tt /dev/sda` | Test rapido di lettura di un disco e della cache |

Alla fine elimina il file di prova: `rm /mnt/fio.test`.

**Dischi e loro salute.**

| Comando | Cosa fa |
|---------|---------|
| `lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT` | Dischi, partizioni e dove sono montati |
| `lsscsi` | Dischi SCSI, SATA e USB, con il modello |
| `parted -l` | Tabelle delle partizioni di tutti i dischi |
| `smartctl --scan` | Dischi che supportano SMART |
| `smartctl -H /dev/sda` | Verdetto sulla salute di un disco |
| `smartctl -a /dev/sda` | Tutti i dati SMART: ore, temperatura, settori riallocati, errori |
| `smartctl -t short /dev/sda` | Avvia un self-test breve (il risultato si legge poi con `-a`) |
| `nvme list` | Unità NVMe |
| `nvme smart-log /dev/nvme0` | Usura, temperatura ed errori di un'unità NVMe |

> [!NOTE]
> `smartctl`, `hdparm`, `nvme` e `lsscsi` parlano con l'hardware reale. Su una macchina fisica vedono tutto. In una VM vedono i dischi virtuali, che non hanno dati SMART a meno che un disco non sia passato direttamente alla VM. In un container di solito non vedono nulla: usali sull'host.

---

## 💻 Monitoraggio e debug del sistema

| Comando | Cosa fa |
|---------|---------|
| `htop` | Elenco interattivo dei processi (F6 per ordinare, F9 per terminare) |
| `btop` | Monitor moderno: CPU, memoria, dischi, rete |
| `atop` | Monitor dettagliato, registra anche lo storico |
| `free -h` | Uso della memoria |
| `df -h` | Uso del disco |
| `ncdu /` | Esplora in modo interattivo cosa occupa spazio |
| `uptime` | Tempo di attività e carico medio |
| `mpstat 1` | Uso della CPU ogni secondo (sysstat) |
| `iostat -xz 1` | I/O dei dischi ogni secondo (sysstat) |
| `pidstat 1` | Uso per processo ogni secondo (sysstat) |
| `ps auxf` | Albero dei processi |
| `pstree -p` | Albero dei processi, compatto (psmisc) |
| `lsof -p <PID>` | File e socket aperti da un processo |
| `strace -p <PID>` | Chiamate di sistema di un processo in esecuzione |
| `strace -f -e trace=network curl -s example.com` | Chiamate di sistema di rete di un comando |
| `journalctl -f` | Log di sistema, in diretta |
| `journalctl -u vnstat` | Log di un servizio preciso |
| `dmidecode -t system` | Produttore, modello e numero di serie della macchina (`-t memory` per i moduli di RAM) |
| `lshw -short` | Riepilogo dell'hardware: CPU, memoria, dischi, schede di rete |
| `stress-ng --cpu 4 --timeout 30s --metrics-brief` | Carica 4 core per 30 secondi, per provare raffreddamento, limiti o monitoraggio |
| `stress-ng --vm 1 --vm-bytes 512M --timeout 30s` | Riempie e usa 512 MB di memoria per 30 secondi |
| `sandbox-info` | Riepilogo di questo sistema (ambiente, OS, risorse, rete) |

---

## 🧷 Terminale e file

| Comando | Cosa fa |
|---------|---------|
| `tmux` | Sessioni di terminale che sopravvivono alla disconnessione: `Ctrl+b d` per staccarsi, `tmux a` per riattaccarsi |
| `screen -S test` / `screen -r test` | La stessa idea, con screen |
| `tree -L 2` | Albero delle cartelle, 2 livelli |
| `jq . file.json` | Formatta e colora il JSON |
| `curl -s https://ipinfo.io \| jq -r .city` | Estrae un campo da una risposta JSON |
| `rsync -avh --progress origine/ destinazione/` | Copia o sincronizza cartelle |
| `tar -caf archivio.tar.zst cartella/` | Archivio compresso con Zstandard |
| `7z x archivio.7z` | Estrae un archivio 7-Zip |
| `git clone <url>` | Clona un repository |
| `python3 -m venv .venv && . .venv/bin/activate` | Ambiente Python isolato |
| `python3 -m http.server 8000` | Server web istantaneo per la cartella corrente |
| `bc -l` | Calcolatrice, es. `echo "940/8" \| bc -l` |
| `rg -n "error" /var/log` | Cerca testo nei file, in modo ricorsivo e veloce (ripgrep) |
| `rg -i timeout -g '*.conf' /etc` | Lo stesso, senza distinguere maiuscole e solo nei file `.conf` |
| `rg --files \| fzf` | Scegli un file da un elenco digitando qualche lettera del nome |
| `mc` | Midnight Commander: file manager a due pannelli, apre anche archivi e SFTP |

---

## 🧪 Ricette di diagnostica

I [programmi guidati](#-programmi-guidati) fanno gran parte di questo al posto tuo (`sandbox-internet`, `sandbox-dns`, `sandbox-host`, `sandbox-nas`). Qui trovi gli stessi percorsi a mano, per le domande più comuni. Ogni passo restringe il problema: fermati al primo che fallisce.

### "Internet sembra lento"

```bash
# 1. Dove sono, e da quale gateway e DNS esco?
sandbox-info
```

```bash
# 2. La rete locale è sana? Perdite o tempi alti qui indicano Wi-Fi, cavo o switch
ping -c 20 "$(ip route show default | awk '{print $3; exit}')"
```

```bash
# 3. Il percorso verso internet è sano? Conta solo la perdita che arriva fino all'ultimo hop
mtr -rwzc 50 1.1.1.1
```

```bash
# 4. Quanto va la linea adesso? Prova il server del tuo operatore, poi un altro
speedtest-menu
```

Se il passo 4 è lento ma i passi 2 e 3 sono puliti, il limite è la linea o l'operatore. Se già il passo 2 mostra perdite, sistema prima la rete locale.

### "Un sito non si apre: è il DNS?"

```bash
# 1. Il nome si risolve con il DNS del sistema?
dig +short example.com
```

```bash
# 2. E con un resolver pubblico? Se funziona solo questo, il problema è il tuo DNS
dig +short @1.1.1.1 example.com
```

```bash
# 3. Il server risponde? Mostra dove va il tempo: DNS, connessione, TLS, primo byte
curl -s -o /dev/null -w "dns %{time_namelookup}s · connect %{time_connect}s · tls %{time_appconnect}s · primo byte %{time_starttransfer}s\n" https://example.com
```

### "Non raggiungo un host o un servizio"

```bash
# 1. L'host è acceso? arping funziona anche se blocca il ping (solo rete locale)
ping -c 3 192.168.1.10; arping -c 3 192.168.1.10
```

```bash
# 2. La porta è aperta? "refused" = host acceso, servizio spento; "timed out" = firewall o rotta sbagliata
nc -zv -w 3 192.168.1.10 443
```

```bash
# 3. Dove si fermano i pacchetti? Traceroute TCP sulla stessa porta
traceroute -T -p 443 192.168.1.10
```

```bash
# 4. I miei pacchetti partono, e torna indietro qualcosa?
tcpdump -i eth0 -n host 192.168.1.10 and port 443
```

### "La copia verso il NAS è lenta"

```bash
# 1. Velocità pura della rete tra le due macchine (avvia "iperf3 -s" dall'altra parte)
iperf3 -c 192.168.1.20 -P 4
```

```bash
# 2. Velocità della condivisione, una volta montata su /mnt
fio --name=write --filename=/mnt/fio.test --size=1G --bs=1M --rw=write --direct=1 --end_fsync=1
```

```bash
# 3. Il collegamento è negoziato alla velocità attesa? (VM o macchina fisica)
ethtool eth0 | grep -E 'Speed|Duplex'
```

Se iperf3 è veloce e fio è lento, la rete è a posto e il limite sono i dischi o il protocollo di condivisione. Se anche iperf3 è lento, guarda cavi, porte dello switch e velocità del collegamento.

### "Chi sta usando tutta la banda?"

```bash
# Per connessione, poi per processo, poi nel tempo
iftop -i eth0 -n -P
nethogs eth0
vnstat -h
```

### "I pacchetti grandi si perdono" (MTU)

```bash
# 1472 + 28 byte di intestazioni = 1500. Se questo fallisce e 1400 funziona, il percorso ha una MTU più piccola
ping -c 3 -M do -s 1472 1.1.1.1
ping -c 3 -M do -s 1400 1.1.1.1
```

```bash
# Trova la MTU dell'intero percorso
tracepath 1.1.1.1
```

Tipico con le VPN e le linee PPPoE (MTU 1492).

---

## 📚 Fonti

- Opzioni di Ookla Speedtest CLI, dalla documentazione della community: [gist di mesampr](https://gist.github.com/mesampr/a3c86d1aa1e912628d32b6ea7ff9404e), [The Wiert Corner](https://wiert.me/2023/10/11/ookla-speedtest-cli-for-windows-has-some-undocumented-arguments-to-accept-license-and-gdpr)
- Manuale di speedtest-cli: [pagina man di Arch Linux](https://man.archlinux.org/man/speedtest-cli.1.en.html)
- ID dei server Speedtest italiani, da test pubblicati dagli utenti su FibraClick: [server Iliad](https://forum.fibra.click/d/55556-nuovi-server-iliad-ookla-speedtest/8), [Wind Tre Milano](https://forum.fibra.click/d/34963-latenze-da-palermo-iliad-e-windtre-a-confronto), [Wind Tre Roma / Netprotect Francoforte](https://forum.fibra.click/d/35337-ont-zte-25gbit-speedtest-anomali-upload/147), [Vodafone Milano](https://forum.fibra.click/d/35337-ont-zte-25gbit-speedtest-anomali-upload?page=18), [CWNET Milano](https://forum.fibra.click/d/40454/28), altri test degli utenti: [1](https://forum.fibra.click/d/24368-ftto-effetto-pratico-della-bmg?page=4), [2](https://forum.fibra.click/d/18083-packet-loss-su-speedtest), [3](https://forum.fibra.click/d/24500-ftth-unidata-e-sfp-per-fritzbox-5530?page=12), [4](https://forum.fibra.click/d/16031-fibra-aruba/229)
- ID dei server Speedtest degli altri paesi: [CrownCloud wiki](https://wiki.crowncloud.net/?Slow_speed_result_with_SpeedTest_test=), [stas-sl's gist](https://gist.github.com/stas-sl/eecfbf3ba2497d1171dcb28cc0fb73ee), [ofou's gist](https://gist.github.com/ofou/654efe67e173a6bff5c64ba26c09d058), [itsChris's gist](https://gist.github.com/itsChris/6f7a5d59b408f0cb774bf2570137a0ef), [HardwareZone forum (Singapore)](https://forums.hardwarezone.com.sg/threads/tools-for-troubleshooting-the-network-performance.6641164/page-4), [EDIS Global (Tokyo)](https://www.edisglobal.com/vps-hosting/japan-tokyo), [Firewalla (Mumbai)](https://help.firewalla.com/hc/en-us/articles/360056875493-Speed-Tests-and-Speed-Optimization-with-Firewalla), [Speedtest servers list (Sydney, Toronto)](https://gist.github.com/stacksize/0d618c04d7744e6bb20691cc116755a5), [FibraClick (Netprotect)](https://forum.fibra.click/d/16357-attivo-su-spadhausen-ftth-of?page=7)
- API di ricerca usata da `speedtest-find`: [Shapes0/speedsearch](https://github.com/Shapes0/speedsearch); limite dei 100 server più vicini: [Sparanoid's server list](https://sparanoid.com/lab/speedtest-list)
- Siti per cercare i server: [Speedtest Tracker explorer](https://explorer.speedtest-tracker.dev/), [linuxspeedtest.com](https://linuxspeedtest.com/servers/)
- Server iperf3 pubblici: [iperf3serverlist.net](https://iperf3serverlist.net/), [R0GGER/public-iperf3-servers](https://github.com/R0GGER/public-iperf3-servers), [iperf.fr](https://iperf.fr/iperf-servers.php), [documentazione HostKey](https://hostkey.com/documentation/technical/exist_server_using/speedtest/)
