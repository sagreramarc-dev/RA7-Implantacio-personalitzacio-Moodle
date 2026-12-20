# RA7 Pràctica: Implantació i personalització de Moodle

- **Mòdul:** M09 Implantació d'aplicacions web
- **Cicle:** ASIX (2n curs, 2026-27)
- **Alumne:** Marc Sagrera
- **Data:** 20/12/2026

> **Canvi de plataforma.** No tinc targeta, i AWS la demana per registrar-se. Tal com va permetre la professora al comentari de la tasca (17/12), ho he provat amb **Azure for Students**, però va rebutjar la verificació del centre (captura 1). Al final he fet el servidor amb un **Ubuntu Server 24.04 a WSL2** al meu ordinador, amb un subdomini de **DuckDNS** i un certificat real de **Let's Encrypt**. Els scripts són els mateixos que a AWS: només canvien les ordres de crear la màquina.

| AWS (enunciat) | El que he fet servir |
|---|---|
| Instància EC2 Ubuntu Server 24.04 | Distribució WSL2 `servidor-moodle-marcsagrera` amb Ubuntu 24.04.5 LTS |
| Grup de seguretat (22, 80, 443) | Tallafocs `ufw` amb els ports 22, 80 i 443 |
| Parell de claus (`.pem`) | Clau SSH `clau-marcsagrera` (ed25519); l'accés amb contrasenya està desactivat |
| IP elàstica | IP fixa `127.0.0.1`: el servidor és el mateix ordinador |
| Subdomini DuckDNS → IP pública | Subdomini DuckDNS → `127.0.0.1` |
| Certificat amb el repte HTTP | Certificat amb el repte **DNS** de DuckDNS (Let's Encrypt no pot entrar al meu ordinador pel port 80) |
| Esborrar la instància, el disc i la IP | Esborrar la distribució WSL i el subdomini |

![Azure rebutjat](captures/01-azure-rebutjat.png)
*Azure for Students rebutja la verificació: el centre no compleix els requisits del programa.*

## Accés al Moodle

- **Adreça:** https://moodle-marcsagrera.duckdns.org (el domini apunta a `127.0.0.1`, de manera que només s'obre des del meu ordinador mentre el servidor està engegat; ho puc ensenyar a classe).
- **Professor de prova:** `profe.aurora` / `Profe-Aurora-17cd08!`
- **Alumne de prova:** `alumne.aurora` / `Alumne-Aurora-b548ce!`
- **Curs de prova:** *Implantació d'aplicacions web (curs de prova de Marc Sagrera)* (`IAW-PROVA`)

## Estructura del repositori

```
.
├── README.md
├── captures/                     # captures de pantalla d'aquest document
├── conf
│   └── moodle.conf               # host virtual d'Apache (plantilla amb ${DOMINI})
├── scripts
│   ├── .env.example              # variables, amb valors d'exemple
│   ├── install_lamp.sh
│   ├── setup_letsencrypt_https.sh
│   └── deploy_moodle.sh
└── theme
    └── aurora/                   # tema fill de Boost (theme_aurora)
```

---

## Activitat 1. El servidor

### 1.1 La màquina Ubuntu Server 24.04

Des de PowerShell, instal·lo una distribució nova d'Ubuntu 24.04 amb el nom del servidor i hi creo l'usuari `marc`:

```powershell
wsl --install -d Ubuntu-24.04 --name servidor-moodle-marcsagrera
```

Dins de la màquina activo `systemd` (per tenir serveis com Apache, MariaDB i cron) i poso el nom del servidor:

```bash
printf '[boot]\nsystemd=true\n' | sudo tee /etc/wsl.conf
sudo hostnamectl set-hostname servidor-moodle-marcsagrera
```

![Servidor Ubuntu](captures/02-servidor-ubuntu.png)
*El servidor: Ubuntu 24.04.5 LTS, l'usuari marc i la xarxa.*

### 1.2 Clau SSH i tallafocs

Genero el parell de claus a Windows, poso la clau pública a `~/.ssh/authorized_keys` de `marc` i desactivo l'entrada amb contrasenya. Després obro només els ports 22, 80 i 443:

```powershell
ssh-keygen -t ed25519 -f $HOME\.ssh\clau-marcsagrera -C "Marc Sagrera"
```

```bash
sudo apt install -y openssh-server
sudo sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
sudo systemctl restart ssh
sudo ufw allow 22/tcp comment SSH
sudo ufw allow 80/tcp comment HTTP
sudo ufw allow 443/tcp comment HTTPS
sudo ufw enable
```

Comprovo la connexió amb la clau i el domini:

```bash
ssh -i ~/.ssh/clau-marcsagrera marc@moodle-marcsagrera.duckdns.org
```

![SSH i tallafocs](captures/03-ssh-tallafocs.png)
*Connexió SSH amb la clau al servidor (nom, usuari, versió, memòria i disc) i les regles de ufw: només 22, 80 i 443.*

### 1.3 Domini a DuckDNS

A https://www.duckdns.org entro amb el compte de GitHub (el de Google del centre està bloquejat per a aplicacions externes), creo el subdomini `moodle-marcsagrera` i hi poso la IP `127.0.0.1`.

![DuckDNS](captures/04-duckdns.png)
*El subdomini moodle-marcsagrera.duckdns.org a DuckDNS.*

```powershell
nslookup moodle-marcsagrera.duckdns.org
```

![nslookup](captures/05-nslookup.png)
*nslookup resol el domini a 127.0.0.1.*

---

## Activitat 2. El desplegament automatitzat

Tots els scripts carreguen les variables de `scripts/.env` (no es puja a GitHub; hi ha `scripts/.env.example`), comencen amb `set -ex` (mostren cada ordre i s'aturen al primer error) i s'executen amb `sudo`.

```bash
cd ~/ra7-moodle/scripts
cp .env.example .env
nano .env                         # domini, token de DuckDNS, correu i contrasenyes
chmod +x *.sh
sudo ./install_lamp.sh
sudo ./setup_letsencrypt_https.sh
sudo ./deploy_moodle.sh
```

### 2.1 `install_lamp.sh`

- Actualitza el sistema i instal·la Apache amb els mòduls `ssl` i `rewrite`.
- Instal·la **MariaDB 11.4** des del repositori oficial (la d'Ubuntu 24.04 és la 10.11 i Moodle 5.3 demana la 11.4 o més).
- Instal·la PHP 8.3 amb les extensions de Moodle (`mysql`, `curl`, `gd`, `intl`, `mbstring`, `xml`, `zip`, `soap`, `bcmath`, `opcache`…).
- Posa `max_input_vars = 5000` al `php.ini` d'Apache i al de la línia d'ordres i ho comprova.

![install_lamp.sh](captures/06-install-lamp.png)
*Final de install_lamp.sh: MariaDB 11.4, PHP 8.3, max_input_vars = 5000 i les extensions.*

### 2.2 `setup_letsencrypt_https.sh`

Com que el servidor no és accessible des d'internet, Let's Encrypt no pot fer el repte HTTP. Faig servir el **repte DNS**: certbot crida un *hook* que posa el codi de verificació com a registre TXT a DuckDNS (amb el token del `.env`), Let's Encrypt el consulta i després un altre *hook* l'esborra. Tot en mode no interactiu:

```bash
certbot certonly --manual --preferred-challenges dns \
    --manual-auth-hook /etc/letsencrypt/duckdns/posa_txt.sh \
    --manual-cleanup-hook /etc/letsencrypt/duckdns/treu_txt.sh \
    -d "$DOMINI" --agree-tos -m "$CORREU_ADMIN" --no-eff-email --non-interactive
```

També afegeix un *hook* perquè Apache recarregui el certificat quan `certbot.timer` el renovi.

![Let's Encrypt](captures/07-letsencrypt.png)
*certbot obté el certificat de Let's Encrypt per a moodle-marcsagrera.duckdns.org.*

### 2.3 `deploy_moodle.sh`

1. Descarrega la darrera versió de Moodle 5.3 (`moodle-latest-503.tgz`) a `/var/www/moodle`.
2. Instal·la les dependències amb `composer install --no-dev` (el paquet de Moodle 5.3 ja no porta la carpeta `vendor/`).
3. Crea `/var/moodledata` **fora** de la carpeta web, de `www-data` i amb permisos `2770`.
4. Crea la base de dades (`utf8mb4`) i l'usuari de Moodle.
5. Genera l'host virtual a partir de `conf/moodle.conf` amb `envsubst`, l'activa i desactiva el de per defecte.
6. Instal·la Moodle amb `admin/cli/install.php --non-interactive --agree-license`.
7. Afegeix `$CFG->routerconfigured = true;` al `config.php` i el cron de `www-data` cada minut.

L'host virtual (`conf/moodle.conf`), resumit:

```apache
<VirtualHost *:80>
    ServerName ${DOMINI}
    Redirect permanent / https://${DOMINI}/
</VirtualHost>

<VirtualHost *:443>
    ServerName ${DOMINI}
    DocumentRoot /var/www/moodle/public
    <Directory /var/www/moodle/public>
        Options -Indexes +FollowSymLinks
        AllowOverride None
        Require all granted
        DirectoryIndex index.php
        FallbackResource /r.php
        RewriteEngine On
        RewriteCond %{REQUEST_FILENAME} \.php$
        RewriteCond %{REQUEST_FILENAME} !-f
        RewriteRule ^ /r.php [L]
    </Directory>
    SSLEngine on
    SSLCertificateFile    /etc/letsencrypt/live/${DOMINI}/fullchain.pem
    SSLCertificateKeyFile /etc/letsencrypt/live/${DOMINI}/privkey.pem
</VirtualHost>
```

![deploy_moodle.sh](captures/08-deploy-moodle.png)
*Final de deploy_moodle.sh: Moodle instal·lat i la pàgina d'inici de sessió respon amb HTTP 200.*

![Cron i host virtual](captures/20-cron-vhost.png)
*El cron de www-data cada minut, moodledata fora de la carpeta web i el DocumentRoot amb el FallbackResource.*

### 2.4 Resultat

![Certificat vàlid](captures/19-certificat-valid.png)
*La connexió HTTPS: certificat emès per Let's Encrypt per al domini, verificació correcta i HTTP 200.*

![Entorn sense errors](captures/10-entorn.png)
*Administració del lloc → Servidor → Entorn: totes les comprovacions correctes.*

### 2.5 Prova des de zero

Els scripts s'han executat en una distribució Ubuntu 24.04 acabada d'instal·lar, sense res fet a mà abans. Abans ja els havia provat en un contenidor Ubuntu 24.04 net, i així vaig trobar els problemes del router (vegeu *Problemes*). Es poden tornar a executar: si una part ja està feta (Moodle descarregat, `config.php` creat…), se la salten.

---

## Activitat 3. La personalització

El centre inventat és l'**Institut Aurora Boreal** (Vic), amb el color blau verdós `#0f6e78` i el taronja `#f28c28`. No he tocat cap fitxer del nucli: tot és el tema fill, un connector i la personalització de l'idioma.

### 3.1 L'estructura de directoris

| Element | Per a què serveix |
|---|---|
| `/var/www/moodle/public/` | L'única carpeta que publica Apache (`DocumentRoot`). Hi ha els PHP que es demanen des del navegador (`index.php`, `login/`, `course/`…), el router `r.php`, els temes i els connectors. El que no és aquí no es pot demanar per URL. |
| `/var/www/moodle/config.php` | La configuració del lloc: base de dades, usuari i contrasenya, `wwwroot` (l'adreça) i `dataroot` (on és moodledata). Té contrasenyes i per això és **fora** de `public/`. |
| `/var/moodledata/` | Les dades que genera Moodle: fitxers pujats pels usuaris, memòria cau, sessions, paquets d'idioma i les cadenes personalitzades (`lang/ca_local`). Hi ha de poder escriure `www-data`. |
| `/var/www/moodle/admin/cli/` | Scripts per administrar des de la consola: `install.php`, `upgrade.php`, `cron.php`, `purge_caches.php`… Són els que fan servir els meus scripts. |
| `/var/www/moodle/public/theme/` | Els temes. Cada subcarpeta és un tema (`boost` i el meu `aurora`). |
| `public/mod/attendance/` (un connector) | Té `version.php` (nom, versió i versió mínima de Moodle), `lang/` (textos), `db/` (taules i permisos), `lib.php` i `classes/`. Moodle el detecta per la carpeta on és i en crea les taules en actualitzar. |

**Què passaria si moodledata fos dins de `public/`?** Tot el que hi ha es podria baixar directament des del navegador sense passar pels permisos de Moodle: fitxers privats dels alumnes, les sessions (es podria robar la d'un usuari) i la memòria cau. Per això ha d'estar fora del web.

### 3.2 El tema fill `theme_aurora`

```
theme/aurora/
├── config.php                              # $THEME->parents = ['boost']
├── version.php                             # theme_aurora, per a Moodle 5.3
├── lib.php                                 # SCSS de Boost + el del tema
├── lang/en/theme_aurora.php
├── pix/logo.svg                            # logo del centre
├── scss/pre.scss                           # variables: $primary = color del centre
├── scss/aurora.scss                        # regles SCSS pròpies
└── templates/theme_boost/footer.mustache   # peu de pàgina sobreescrit
```

- **Logo i color:** el color és `$primary: #0f6e78` a `scss/pre.scss`. El logo (`pix/logo.svg`) surt al peu, i l'he pujat a *Aparença → Logos* perquè surti a la barra superior i a l'inici de sessió.
- **Regles SCSS** (`scss/aurora.scss`): 1) barra superior del color del centre amb vora taronja i text blanc; 2) requadre d'inici de sessió amb vora taronja i ombra; 3) botons principals arrodonits que pugen en passar-hi el ratolí; 4) targetes de curs amb vora de color; 5) l'estil del peu.
- **Plantilla Mustache:** he copiat `public/theme/boost/templates/footer.mustache` a `theme/aurora/templates/theme_boost/footer.mustache` i hi he afegit el bloc amb el logo, el nom, l'adreça i el contacte del centre.

Instal·lació del tema:

```bash
sudo cp -r ~/ra7-moodle/theme/aurora /var/www/moodle/public/theme/
sudo chown -R www-data:www-data /var/www/moodle/public/theme/aurora
sudo -u www-data php /var/www/moodle/admin/cli/upgrade.php --non-interactive
sudo -u www-data php /var/www/moodle/admin/cli/cfg.php --name=theme --set=aurora
sudo -u www-data php /var/www/moodle/admin/cli/purge_caches.php
```

![Tema instal·lat](captures/11-tema-instal-lat.png)
*El tema aurora instal·lat amb upgrade.php, activat i amb la memòria cau buidada.*

![Inici de sessió](captures/12-login-aurora.png)
*La pàgina d'inici de sessió amb el tema Aurora.*

### 3.3 El connector: Attendance (`mod_attendance`)

He triat **Attendance** (https://moodle.org/plugins/mod_attendance) perquè passar llista és una feina diària a l'institut i a FP l'assistència compta per a l'avaluació contínua. Té versió per a Moodle 5.3 (2026111201), el manté Catalyst IT i és dels connectors més utilitzats.

```bash
cd /tmp
curl -L -o attendance.zip https://marketplace.moodle.com/api/plugins/mod_attendance/versions/2026111201/download
sudo unzip -q attendance.zip -d /var/www/moodle/public/mod/
sudo chown -R www-data:www-data /var/www/moodle/public/mod/attendance
sudo -u www-data php /var/www/moodle/admin/cli/upgrade.php --non-interactive
```

![Attendance instal·lat](captures/14-attendance-instal-lat.png)
*El connector mod_attendance instal·lat amb upgrade.php.*

Al curs de prova hi he afegit l'activitat *Control d'assistència M09*, he creat una sessió i he passat llista.

![Passar llista](captures/15-attendance-passar-llista.png)
*Passant llista a l'alumne de prova.*

### 3.4 Textos (personalització de l'idioma)

A *Administració del lloc → Idioma → Personalització de l'idioma → Català*:

| Component | Identificador | Original | Personalitzat |
|---|---|---|---|
| core | `myhome` | Tauler | El meu Aurora |
| core | `mycourses` | Els meus cursos | Les meves matèries |
| core | `sitehome` | Pàgina d'inici | Inici del campus |

Els canvis es desen a `moodledata/lang/ca_local/moodle.php` i per això es mantenen quan s'actualitza Moodle.

![Personalització de l'idioma](captures/16-personalitzacio-idioma.png)
*Les tres cadenes personalitzades a l'editor del paquet d'idioma.*

### 3.5 Verificació amb professor i alumne

He creat els usuaris `profe.aurora` (professor amb permís d'edició) i `alumne.aurora` (estudiant) al curs de prova. He buidat la memòria cau i després ho he comprovat amb cada usuari:

```bash
sudo -u www-data php /var/www/moodle/admin/cli/purge_caches.php
```

![Professor: assistència](captures/17-professor-attendance.png)
*Com a professor: la barra amb «El meu Aurora» i les sessions d'assistència que pot gestionar.*

![Professor: peu](captures/18-professor-peu.png)
*Com a professor: el tauler «El meu Aurora» i el peu amb el nom i l'adreça del centre.*

![Alumne](captures/21-alumne.png)
*Com a alumne (alumne.aurora, iniciant la sessió amb el seu usuari): el tauler «El meu Aurora» amb el tema i el curs de prova.*

### Taula de personalitzacions

| Què | Per què | Fitxers | Com ho he comprovat |
|---|---|---|---|
| Tema fill `aurora` de Boost | Imatge del centre sense tocar Boost | `theme/aurora/*` | Tema actiu després de `purge_caches.php` |
| Color `#0f6e78` | Color del centre | `scss/pre.scss` (`$primary`) | Botons i enllaços del color del centre |
| Logo | Identitat del centre | `pix/logo.svg`, *Aparença → Logos* | Barra superior, inici de sessió i peu |
| Barra superior de color | Que es reconegui el campus | `scss/aurora.scss` (regla 1) | Totes les pàgines |
| Inici de sessió amb vora taronja | Estil propi | `scss/aurora.scss` (regla 2) | `/login/index.php` |
| Botons arrodonits | Estil propi | `scss/aurora.scss` (regla 3) | Passant-hi el ratolí |
| Targetes de curs | Estil propi | `scss/aurora.scss` (regla 4) | *Les meves matèries* |
| Peu amb nom i adreça | Dades del centre visibles | `templates/theme_boost/footer.mustache` | Peu com a professor i alumne |
| Connector Attendance | Passar llista | `public/mod/attendance` | Sessió creada i llista passada |
| 3 cadenes d'idioma | Vocabulari del centre | `moodledata/lang/ca_local/moodle.php` | Menú superior i títols |

---

## Activitat 4. Neteja

Quan la pràctica estigui avaluada, ho esborro tot: la distribució WSL (servidor, base de dades, Moodle i certificat), la clau SSH i el subdomini de DuckDNS (*delete domain* al web).

```powershell
wsl --terminate servidor-moodle-marcsagrera
wsl --unregister servidor-moodle-marcsagrera
Remove-Item $HOME\.ssh\clau-marcsagrera, $HOME\.ssh\clau-marcsagrera.pub
wsl --list --verbose
```

La captura de la neteja la faré quan la pràctica estigui avaluada, perquè fins llavors el servidor ha d'estar funcionant.

---

## Problemes i solucions

| Problema | Solució |
|---|---|
| AWS demana targeta i no en tinc. | Vaig provar Azure for Students, però va rebutjar el centre. He fet el servidor amb WSL2 al meu ordinador. |
| A DuckDNS no podia entrar amb el compte de Google del centre (bloquejat per l'administrador). | He entrat amb el compte de GitHub. |
| Let's Encrypt no pot connectar al meu ordinador pel port 80 (repte HTTP). | Repte DNS: un *hook* de certbot posa el registre TXT a DuckDNS amb la seva API. |
| Moodle 5.3 demana **MariaDB ≥ 11.4** i Ubuntu 24.04 porta la 10.11. | `install_lamp.sh` instal·la la 11.4 des del repositori oficial de MariaDB. |
| La pàgina *Entorn* avisava «Composer installed data not found». | El paquet de Moodle 5.3 no porta `vendor/`: `deploy_moodle.sh` executa `composer install --no-dev`. |
| *Entorn* deia que el router no estava configurat. | Cal `$CFG->routerconfigured = true;` al `config.php`, a més del `FallbackResource`. |
| La comprovació del router fallava amb les adreces `.php` que no existeixen. | Amb `mod_php`, aquestes peticions no arriben al `FallbackResource`; una regla de `mod_rewrite` les envia a `/r.php`. |
| El logo sortia dues vegades a l'inici de sessió. | Moodle 5.3 ja mostra el logo del lloc; he tret el que posava el tema. |
| «Administració del lloc» i «Mode d'edició» no es llegien sobre la barra de color. | A Moodle 5.3 són `.mds-nav-pill` i `.mds-switch-label`; els he afegit a la regla 1 amb text blanc. |
| Els canvis de la personalització de l'idioma desapareixien. | Faltava confirmar *Desa els canvis al paquet d'idioma*; fins llavors només eren a la base de dades. |
| Els canvis del tema no es veien. | Cal `purge_caches.php` després de canviar l'SCSS o les plantilles. |

## Valoració personal

El que m'ha costat més ha estat no poder fer servir AWS ni Azure, perquè he hagut de buscar com tenir un domini i un certificat real sense IP pública. El repte DNS de Let's Encrypt m'ha servit per entendre que hi ha més d'una manera de demostrar que un domini és teu. També he vist que Moodle 5.3 canvia força respecte a les versions anteriors: la carpeta `public/`, el router i el `composer`. Ho he après llegint els errors de la pàgina *Entorn*. Fer-ho tot amb scripts i un `.env` em permet tornar a muntar el servidor de zero en pocs minuts. Si ho tornés a fer, el muntaria en un proveïdor al núvol amb IP pública perquè la professora hi pogués entrar directament.

## Temps dedicat

| Activitat | Hores |
|---|---|
| Lectura de l'enunciat i proves amb Azure | 1 |
| 1. El servidor (WSL, SSH, tallafocs, DuckDNS) | 1,5 |
| 2. Desplegament automatitzat (scripts i proves) | 3 |
| 3. Personalització (tema, connector, idioma, verificació) | 2,5 |
| 4. Neteja i README | 1 |
| **Total** | **9** |
