#!/bin/bash
# install_lamp.sh - Instal·la Apache, MariaDB 11.4 i PHP 8.3 amb les extensions de Moodle 5.3
# Ús: sudo ./install_lamp.sh
# Autor: Marc Sagrera (2n ASIX, 2026-27)
set -ex

if [ "$EUID" -ne 0 ]; then
    echo "Executa'l amb sudo: sudo $0" >&2
    exit 1
fi

DIR_SCRIPT="$(cd "$(dirname "$0")" && pwd)"
source "$DIR_SCRIPT/.env"

export DEBIAN_FRONTEND=noninteractive

# 1. Sistema actualitzat i eines bàsiques
apt-get update
apt-get upgrade -y
apt-get install -y curl ca-certificates unzip git gettext-base cron

# 2. Apache
apt-get install -y apache2
a2enmod ssl rewrite
systemctl enable --now apache2

# 3. MariaDB 11.4 LTS
# Moodle 5.3 demana MariaDB >= 11.4 (o MySQL >= 8.4). Ubuntu 24.04 porta MariaDB 10.11
# i MySQL 8.0, que l'instal·lador rebutja, així que afegim el repositori oficial de MariaDB.
if ! mariadb --version 2>/dev/null | grep -q "11\.4"; then
    curl -LsS https://r.mariadb.com/downloads/mariadb_repo_setup \
        | bash -s -- --mariadb-server-version="mariadb-11.4" --skip-maxscale
    apt-get update
    apt-get install -y mariadb-server mariadb-client
fi
systemctl enable --now mariadb

# 4. PHP 8.3 i extensions que demana Moodle
#    (sodium, exif, fileinfo, iconv, ctype, tokenizer... ja venen a php8.3-common)
apt-get install -y php8.3 libapache2-mod-php8.3 \
    php8.3-cli php8.3-common php8.3-mysql php8.3-curl php8.3-gd php8.3-intl \
    php8.3-mbstring php8.3-xml php8.3-zip php8.3-soap php8.3-bcmath \
    php8.3-opcache php8.3-readline

# 5. php.ini (Apache i línia d'ordres): max_input_vars = 5000
for INI in /etc/php/8.3/apache2/php.ini /etc/php/8.3/cli/php.ini; do
    sed -i -E 's/^;?\s*max_input_vars\s*=.*/max_input_vars = 5000/' "$INI"
    grep -q '^max_input_vars = 5000' "$INI"
done

systemctl restart apache2

# 6. Comprovacions
apache2 -v
mariadb --version
php -v
php -r 'echo "max_input_vars = " . ini_get("max_input_vars") . PHP_EOL;'
php -m | grep -E -i 'curl|gd|intl|mbstring|mysqli|soap|sodium|xml|zip'

echo "LAMP instal·lat correctament."
