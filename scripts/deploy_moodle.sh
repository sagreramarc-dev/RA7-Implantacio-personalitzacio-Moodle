#!/bin/bash
# deploy_moodle.sh - Descarrega, configura i instal·la Moodle 5.3 sense preguntes
# Ús: sudo ./deploy_moodle.sh   (després d'install_lamp.sh i setup_letsencrypt_https.sh)
# Autor: Marc Sagrera (2n ASIX, 2026-27)
set -ex

if [ "$EUID" -ne 0 ]; then
    echo "Executa'l amb sudo: sudo $0" >&2
    exit 1
fi

DIR_SCRIPT="$(cd "$(dirname "$0")" && pwd)"
DIR_REPO="$(dirname "$DIR_SCRIPT")"
set -a                     # exporta les variables del .env (envsubst les necessita)
source "$DIR_SCRIPT/.env"
set +a

PHP=/usr/bin/php

# Executa un script de admin/cli com a usuari del servidor web
moodle_cli() {
    local script="$1"
    shift
    sudo -u www-data "$PHP" "$MOODLE_DIR/admin/cli/$script" "$@"
}

# 1. Codi de Moodle: darrera versió de la branca 5.3 a /var/www/moodle
if [ ! -f "$MOODLE_DIR/public/version.php" ]; then
    cd /tmp
    curl -fL -o moodle.tgz \
        "https://download.moodle.org/download.php/direct/stable${MOODLE_BRANCA}/moodle-latest-${MOODLE_BRANCA}.tgz"
    tar -xzf moodle.tgz -C "$(dirname "$MOODLE_DIR")"     # crea /var/www/moodle
    rm moodle.tgz
fi
chown -R www-data:www-data "$MOODLE_DIR"

# Des de Moodle 5.x el paquet no porta les biblioteques de tercers (carpeta vendor/):
# s'instal·len amb Composer, tal com diu la pàgina Entorn.
apt-get install -y composer
if [ ! -f "$MOODLE_DIR/vendor/autoload.php" ]; then
    sudo -u www-data COMPOSER_HOME=/tmp/composer composer install \
        --no-dev --classmap-authoritative --no-interaction --working-dir="$MOODLE_DIR"
fi
find "$MOODLE_DIR" -type d -exec chmod 755 {} \;
find "$MOODLE_DIR" -type f -exec chmod 644 {} \;

# 2. moodledata fora de la carpeta web, només per a www-data
mkdir -p "$MOODLE_DATA"
chown -R www-data:www-data "$MOODLE_DATA"
chmod 2770 "$MOODLE_DATA"

# 3. Base de dades i usuari (només accessible des de localhost)
mariadb <<SQL
CREATE DATABASE IF NOT EXISTS \`${BD_NOM}\` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${BD_USUARI}'@'localhost' IDENTIFIED BY '${BD_CONTRASENYA}';
ALTER USER '${BD_USUARI}'@'localhost' IDENTIFIED BY '${BD_CONTRASENYA}';
GRANT ALL PRIVILEGES ON \`${BD_NOM}\`.* TO '${BD_USUARI}'@'localhost';
FLUSH PRIVILEGES;
SQL

# 4. Host virtual d'Apache a partir de la plantilla del repositori
envsubst '${DOMINI} ${CORREU_ADMIN}' < "$DIR_REPO/conf/moodle.conf" \
    > /etc/apache2/sites-available/moodle.conf
a2ensite moodle.conf
a2dissite 000-default.conf || true
apache2ctl configtest
systemctl reload apache2

# 5. Instal·lació de Moodle en mode no interactiu (crea config.php i la base de dades)
if [ ! -f "$MOODLE_DIR/config.php" ]; then
    moodle_cli install.php \
        --non-interactive --agree-license \
        --lang="$MOODLE_IDIOMA" \
        --wwwroot="https://$DOMINI" \
        --dataroot="$MOODLE_DATA" \
        --chmod=2770 \
        --dbtype=mariadb --dbhost=localhost \
        --dbname="$BD_NOM" --dbuser="$BD_USUARI" --dbpass="$BD_CONTRASENYA" \
        --fullname="$MOODLE_NOM_LLOC" --shortname="$MOODLE_NOM_CURT" \
        --adminuser="$MOODLE_ADMIN_USUARI" --adminpass="$MOODLE_ADMIN_CONTRASENYA" \
        --adminemail="$CORREU_ADMIN" --supportemail="$CORREU_ADMIN"
fi

# El router ja està configurat a Apache (FallbackResource /r.php): cal dir-ho a Moodle,
# o la pàgina Entorn / Comprovacions mostra l'error «El rúter no està configurat».
if ! grep -q 'routerconfigured' "$MOODLE_DIR/config.php"; then
    sed -i "/lib\/setup.php/i \$CFG->routerconfigured = true;" "$MOODLE_DIR/config.php"
fi
grep -n 'routerconfigured' "$MOODLE_DIR/config.php"
chmod 640 "$MOODLE_DIR/config.php"

# 6. Cron de Moodle cada minut, amb l'usuari www-data
echo "* * * * * $PHP $MOODLE_DIR/admin/cli/cron.php > /dev/null 2>&1" | crontab -u www-data -
crontab -u www-data -l

# 7. Comprovacions
apache2ctl -S
curl -sSI "https://$DOMINI/login/index.php" | head -n 1

echo "Moodle instal·lat: https://$DOMINI  (usuari: $MOODLE_ADMIN_USUARI)"
