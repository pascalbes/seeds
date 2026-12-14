#!/bin/bash

# On staging: SEEDS_DOMAIN=staging.seeds.arviva.org
domains=("${SEEDS_DOMAIN:-seeds.arviva.org}")
rsa_key_size=4096
data_path="./nginx/certbot"
email="${LETSENCRYPT_EMAIL:?Set LETSENCRYPT_EMAIL to your email address first}"
staging=0 # Set to 1 if you're testing your setup to avoid hitting request limits

if [ -d "$data_path" ]; then
  read -p "Existing data found for $domains. Continue and replace existing certificate? (y/N) " decision
  if [ "$decision" != "Y" ] && [ "$decision" != "y" ]; then
    exit
  fi
fi


if [ ! -e "$data_path/conf/options-ssl-nginx.conf" ] || [ ! -e "$data_path/conf/ssl-dhparams.pem" ]; then
  echo "### Downloading recommended TLS parameters ..."
  mkdir -p "$data_path/conf"
  # Taken from a certbot release: these files move between versions of its repository.
  # --fail stops on a missing file instead of saving the error page in its place.
  certbot_files=https://raw.githubusercontent.com/certbot/certbot/v5.11.0/certbot/src/certbot
  if ! curl --fail --silent --show-error "$certbot_files/_internal/plugins/nginx/tls_configs/options-ssl-nginx.conf" > "$data_path/conf/options-ssl-nginx.conf" ||
     ! curl --fail --silent --show-error "$certbot_files/ssl-dhparams.pem" > "$data_path/conf/ssl-dhparams.pem"; then
    rm -f "$data_path/conf/options-ssl-nginx.conf" "$data_path/conf/ssl-dhparams.pem"
    echo "Could not download the TLS parameters. Nothing else was changed." >&2
    exit 1
  fi
  echo
fi

echo "### Creating dummy certificate for $domains ..."
path="/etc/letsencrypt/live/$domains"
mkdir -p "$data_path/conf/live/$domains"
docker compose run --rm --entrypoint "\
  openssl req -x509 -nodes -newkey rsa:$rsa_key_size -days 1\
    -keyout '$path/privkey.pem' \
    -out '$path/fullchain.pem' \
    -subj '/CN=localhost'" seeds_certbot
echo

echo "### Starting nginx ..."
docker compose up --force-recreate -d seeds_proxy
echo

echo "### Deleting dummy certificate for $domains ..."
docker compose run --rm --entrypoint "\
  rm -Rf /etc/letsencrypt/live/$domains && \
  rm -Rf /etc/letsencrypt/archive/$domains && \
  rm -Rf /etc/letsencrypt/renewal/$domains.conf" seeds_certbot
echo


echo "### Requesting Let's Encrypt certificate for $domains ..."
#Join $domains to -d args
domain_args=""
for domain in "${domains[@]}"; do
  domain_args="$domain_args -d $domain"
done

# Select appropriate email arg
case "$email" in
  "") email_arg="--register-unsafely-without-email" ;;
  *) email_arg="--email $email" ;;
esac

# Enable staging mode if needed
if [ $staging != "0" ]; then staging_arg="--staging"; fi

docker compose run --rm --entrypoint "\
  certbot certonly --webroot -w /var/www/certbot \
    $staging_arg \
    $email_arg \
    $domain_args \
    --rsa-key-size $rsa_key_size \
    --agree-tos \
    --force-renewal" seeds_certbot
echo

echo "### Reloading nginx ..."
docker compose exec seeds_proxy nginx -s reload
