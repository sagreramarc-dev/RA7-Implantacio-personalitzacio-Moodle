#!/bin/bash
# setup_letsencrypt_https.sh - Demana un certificat de Let's Encrypt per al domini, sense preguntes
# Ús: sudo ./setup_letsencrypt_https.sh   (després d'install_lamp.sh i abans de deploy_moodle.sh)
# Autor: Marc Sagrera (2n ASIX, 2026-27)
#
# El servidor no és accessible des d'Internet, així que Let's Encrypt no pot comprovar
# el domini pel port 80. Es fa amb el repte DNS: certbot posa un registre TXT al domini
# de DuckDNS (amb el token del compte) i Let's Encrypt el consulta.
set -ex

if [ "$EUID" -ne 0 ]; then
    echo "Executa'l amb sudo: sudo $0" >&2
    exit 1
fi

DIR_SCRIPT="$(cd "$(dirname "$0")" && pwd)"
source "$DIR_SCRIPT/.env"
SUBDOMINI="${DOMINI%.duckdns.org}"

apt-get install -y certbot python3-certbot-apache dnsutils

# 1. Comprovació: el domini ha d'existir a DuckDNS
IP_DOMINI=$(dig +short "$DOMINI" A | head -n 1)
if [ -z "$IP_DOMINI" ]; then
    echo "ERROR: $DOMINI no resol. Revisa DuckDNS." >&2
    exit 1
fi
echo "$DOMINI apunta a $IP_DOMINI"

# 2. Credencials i scripts (hooks) que fa servir certbot per posar i treure el registre TXT
DIR_DUCK=/etc/letsencrypt/duckdns
install -d -m 700 "$DIR_DUCK"
set +x                                    # no mostris el token per pantalla
printf 'SUBDOMINI=%s\nDUCKDNS_TOKEN=%s\n' "$SUBDOMINI" "$DUCKDNS_TOKEN" > "$DIR_DUCK/credencials"
set -x
chmod 600 "$DIR_DUCK/credencials"

cat > "$DIR_DUCK/posa_txt.sh" <<'EOF'
#!/bin/bash
# Posa el registre TXT que demana Let's Encrypt i espera que es propagui
source /etc/letsencrypt/duckdns/credencials
curl -fsS "https://www.duckdns.org/update?domains=${SUBDOMINI}&token=${DUCKDNS_TOKEN}&txt=${CERTBOT_VALIDATION}" | grep -q OK
sleep 60
EOF
cat > "$DIR_DUCK/treu_txt.sh" <<'EOF'
#!/bin/bash
# Esborra el registre TXT quan Let's Encrypt ja ha comprovat el domini
source /etc/letsencrypt/duckdns/credencials
curl -fsS "https://www.duckdns.org/update?domains=${SUBDOMINI}&token=${DUCKDNS_TOKEN}&txt=removed&clear=true" > /dev/null
EOF
chmod 700 "$DIR_DUCK/posa_txt.sh" "$DIR_DUCK/treu_txt.sh"

# 3. Certificat, en mode no interactiu
if [ ! -f "/etc/letsencrypt/live/$DOMINI/fullchain.pem" ]; then
    certbot certonly --manual --preferred-challenges dns \
        --manual-auth-hook "$DIR_DUCK/posa_txt.sh" \
        --manual-cleanup-hook "$DIR_DUCK/treu_txt.sh" \
        -d "$DOMINI" \
        --agree-tos -m "$CORREU_ADMIN" --no-eff-email \
        --non-interactive
fi

# 4. Quan es renovi, Apache ha de tornar a llegir el certificat
mkdir -p /etc/letsencrypt/renewal-hooks/deploy
cat > /etc/letsencrypt/renewal-hooks/deploy/recarrega_apache.sh <<'EOF'
#!/bin/sh
systemctl reload apache2
EOF
chmod +x /etc/letsencrypt/renewal-hooks/deploy/recarrega_apache.sh

# 5. Comprovacions: certificat i renovació automàtica
certbot certificates
systemctl list-timers | grep -i certbot || true

echo "Certificat de $DOMINI a /etc/letsencrypt/live/$DOMINI/"
