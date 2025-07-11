# GIVE GITLAB A HOSTNAME

## Pre-requisite

- [Install Docker](../0-Introduction-and-Setup/Installing-GitLab-Server.md)

- Cloud Server with 2 vCPU / 4 MB RAM, Ubuntu 22.04


## Get a FREE domain name

- [NO-IP](https://www.noip.com)

- In the “IPv4 Address” field, enter your instance public IP address.
- Leave other fields as default 
- Click the **“Create Hostname”** button to save the subdomain.

wait until DNS propogates, then test the domain:
```bash
ping mygitlabserver999.sytes.net

# or
nslookup mygitlabserver999.sytes.net

# or 
dig mygitlabserver999.sytes.net
```

> NOTE: This doc is written for those who already have gitlab installed, and those who are installing it fresh

> If you are installing fresh, skip down to "add SSL/TLS" section

## Renew Certificate

```bash
# If you have any docker containers running, free up port 80
docker compose stop gitlab

# generate certs
# `certonly` Tells Certbot to only generate the certificate, without trying to install it
# `--standalone` runs a temporary web server on port 80 to complete the HTTP-01 challenge (used to validate domain ownership).
# `-d` for domain used to issue the cert
sudo certbot certonly --standalone -d mygitlabserver999.sytes.net -d gitlabregistry999.sytes.net

# Saving debug log to /var/log/letsencrypt/letsencrypt.log
# Requesting a certificate for mygitlabserver999.sytes.net and gitlabregistry999.sytes.net

# Successfully received certificate.
# Certificate is saved at: /etc/letsencrypt/live/mygitlabserver999.sytes.net/fullchain.pem
# Key is saved at:         /etc/letsencrypt/live/mygitlabserver999.sytes.net/privkey.pem
# This certificate expires on 2025-02-21.
# These files will be updated when the certificate renews.
# Certbot has set up a scheduled task to automatically renew this certificate in the background.


# stops and removes containers, networks, and optionally volumes, effectively cleaning up the environment
docker compose down

docker compose up -d
```


## add SSL/TLS

```bash

# install certbot
sudo apt-get update && sudo apt-get install -y certbot

# to free up port 80
docker compose stop gitlab

# generate certs
sudo certbot certonly --standalone -d mygitlabserver999.sytes.net


IMPORTANT NOTES:
 - Congratulations! Your certificate and chain have been saved at:
   /etc/letsencrypt/live/mygitlabserver.ddns.net/fullchain.pem
   Your key file has been saved at:
   /etc/letsencrypt/live/mygitlabserver.ddns.net/privkey.pem
   Your cert will expire on 2024-11-23. To obtain a new or tweaked
   version of this certificate in the future, simply run certbot
   again. To non-interactively renew *all* of your certificates, run
   "certbot renew"
 - Your account credentials have been saved in your Certbot
   configuration directory at /etc/letsencrypt. You should make a
   secure backup of this folder now. This configuration directory will
   also contain certificates and private keys obtained by Certbot so
   making regular backups of this folder is ideal.
 - If you like Certbot, please consider supporting our work by:

# from the host check if the files are symbolic links:
ls -l /etc/letsencrypt/live/mygitlabserver999.sytes.net/

# if so, check permissions on the actual files
ls -l /etc/letsencrypt/archive/mygitlabserver999.sytes.net/

# the output should look like this
-rw-r--r-- 1 root root 1801 Aug 23 20:21 cert1.pem
-rw-r--r-- 1 root root 1801 Aug 23 20:21 chain1.pem
-rw-r--r-- 1 root root 3602 Aug 23 20:21 fullchain1.pem
-rw-r--r-- 1 root root 1708 Aug 23 20:21 privkey1.pem

# if they are not 644, change mod

chmod 644 /etc/letsencrypt/archive/mygitlabserver.ddns.net/fullchain1.pem


sudo cp /etc/letsencrypt/archive/mygitlabserver.ddns.net/privkey1.pem /etc/letsencrypt/live/mygitlabserver.ddns.net/privkey1.pem

sudo cp /etc/letsencrypt/archive/mygitlabserver.ddns.net/fullchain1.pem /etc/letsencrypt/live/mygitlabserver.ddns.net/fullchain1.pem

sudo rm /etc/letsencrypt/live/mygitlabserver.ddns.net/fullchain.pem
sudo rm /etc/letsencrypt/live/mygitlabserver.ddns.net/privkey.pem

sudo mv /etc/letsencrypt/live/mygitlabserver.ddns.net/fullchain1.pem /etc/letsencrypt/live/mygitlabserver.ddns.net/fullchain.pem
sudo mv /etc/letsencrypt/live/mygitlabserver.ddns.net/privkey1.pem /etc/letsencrypt/live/mygitlabserver.ddns.net/privkey.pem


sudo chmod 644 /etc/letsencrypt/live/mygitlabserver.ddns.net/privkey.pem

# Ensure that the /etc/letsencrypt/archive/ and /etc/letsencrypt/live/ directories are readable:
sudo chmod 755 /etc/letsencrypt/live/
```

## Script to automate the copy and paste from archive to live

```bash
#!/bin/bash

# break-certbot-symlinks.sh
set -euo pipefail

# Replace with your domain
DOMAIN="mygitlabserver999.sytes.net"

LIVE_DIR="/etc/letsencrypt/live/$DOMAIN"
ARCHIVE_DIR="/etc/letsencrypt/archive/$DOMAIN"

echo "Processing certificate for: $DOMAIN"

# Detect the latest version number (e.g., 1, 2, 3...)
latest_ver=$(ls "$ARCHIVE_DIR/fullchain"*.pem 2>/dev/null | sed -E 's/.*fullchain([0-9]+)\.pem/\1/' | sort -n | tail -1)

if [ -z "$latest_ver" ]; then
    echo "Could not find fullchain*.pem in $ARCHIVE_DIR"
    exit 1
fi

echo "Latest version: $latest_ver"

# Map archive -> live names
declare -A FILE_MAP=(
    ["fullchain${latest_ver}.pem"]="fullchain.pem"
    ["privkey${latest_ver}.pem"]="privkey.pem"
)

for archive_file in "${!FILE_MAP[@]}"; do
    live_file="$LIVE_DIR/${FILE_MAP[$archive_file]}"
    full_archive_path="$ARCHIVE_DIR/$archive_file"

    if [ -L "$live_file" ]; then
        echo "Removing symlink: $live_file"
        rm -f "$live_file"
    fi

    if [ -f "$full_archive_path" ]; then
        echo "Copying $full_archive_path to $live_file"
        cp "$full_archive_path" "$live_file"
    else
        echo "Error: $full_archive_path not found"
        exit 1
    fi
done

echo "Done. Replaced symlinks with actual certificate files."
```

## run the script

```bash
chmod +x break-certbot-symlinks.sh

sudo ./break-certbot-symlinks.sh
```


## Update the docker-compose.yaml
```yaml
# docker-compose.yaml
services:
  gitlab:
    image: 'gitlab/gitlab-ce:16.11.2-ce.0'
    restart: always
    hostname: 'mygitlabserver999.sytes.net'
    environment:
      GITLAB_OMNIBUS_CONFIG: |
        external_url 'https://mygitlabserver999.sytes.net'
        nginx['ssl_certificate'] = "/etc/letsencrypt/live/mygitlabserver.ddns.net/fullchain.pem"
        nginx['ssl_certificate_key'] = "/etc/letsencrypt/live/mygitlabserver.ddns.net/privkey.pem"
        gitlab_rails['store_initial_root_password'] = true
    ports:
      - '443:443'
      - '80:80'
    volumes:
      - '/srv/gitlab/config:/etc/gitlab'
      - '/srv/gitlab/logs:/var/log/gitlab'
      - '/srv/gitlab/data:/var/opt/gitlab'
      - '/etc/letsencrypt/live/mygitlabserver999.sytes.net:/etc/letsencrypt/live/mygitlabserver.ddns.net'

```




## Start or restart docker container

```bash

docker compose restart gitlab

# stops container but keeps all associated resources intact
docker compose stop gitlab

# start again
docker compose start gitlab

# stops and removes containers, networks, and optionally volumes, effectively cleaning up the environment
docker compose down

# start up based on compose
docker compose up -d


# access gitlab root password
docker exec root-gitlab-1 cat /etc/gitlab/initial_root_password


# in a browser, go to http://<your-gitlab-server-dns-name>




###################################
######   OPTIONAL    ##############
###################################
# get a shell to the contianer
docker exec -it root-gitlab-1 bash

# cat out the gitlab.rb file to see if the certificates are mounted
cat /etc/gitlab/gitlab.rb | grep ssl_certificate

# output should look like this
nginx['ssl_certificate'] = "/etc/letsencrypt/live/mygitlabserver999.sytes.net/fullchain.pem"
nginx['ssl_certificate_key'] = "/etc/letsencrypt/live/mygitlabserver999.sytes.net/privkey.pem"

docker exec -it root-gitlab-1 update-permissions

docker restart root-gitlab-1
```