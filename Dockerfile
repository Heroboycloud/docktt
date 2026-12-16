# syntax=docker/dockerfile:1
# Metasploit Framework (amd64) -> connects to PostgreSQL running on the HOST.
#
# Build:  docker build --platform linux/amd64 -t msf-amd64 .
# Run:    docker run --rm -it --network host -e MSF_DB_PASS=yourpass \
#             -v msf-data:/root/.msf4 msf-amd64

FROM --platform=linux/amd64 debian:bookworm-slim

ARG INSTALL_NMAP=false

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    MSF_DATABASE_CONFIG=/root/.msf4/database.yml \
    MSF_DB_HOST=127.0.0.1 \
    MSF_DB_PORT=5432 \
    MSF_DB_USER=msf \
    MSF_DB_PASS=msf \
    MSF_DB_NAME=msf

# Install Metasploit from Rapid7's official apt repo (bundles its own Ruby),
# plus only the minimal tools needed to talk to PostgreSQL.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        ca-certificates curl gnupg postgresql-client \
 && curl -fsSL https://apt.metasploit.com/metasploit-framework.gpg.key \
        | gpg --dearmor -o /usr/share/keyrings/metasploit-framework.gpg \
 && echo "deb [signed-by=/usr/share/keyrings/metasploit-framework.gpg] https://downloads.metasploit.com/data/releases/metasploit-framework/apt lucid main" \
        > /etc/apt/sources.list.d/metasploit-framework.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends metasploit-framework \
 && if [ "$INSTALL_NMAP" = "true" ]; then apt-get install -y --no-install-recommends nmap; fi \
 && apt-get purge -y --auto-remove gnupg \
 && rm -rf /var/lib/apt/lists/* /var/cache/apt/* /tmp/*

# Entrypoint: wait for host Postgres, create the DB if missing,
# write database.yml, then launch the command (msfconsole by default).
COPY --chmod=755 <<'EOF' /usr/local/bin/entrypoint.sh
#!/bin/bash
H="${MSF_DB_HOST}"; P="${MSF_DB_PORT}"; U="${MSF_DB_USER}"; D="${MSF_DB_NAME}"
export PGPASSWORD="${MSF_DB_PASS}"
mkdir -p /root/.msf4

echo "[*] Checking PostgreSQL at ${H}:${P} ..."
ready=0
for i in $(seq 1 15); do
  if pg_isready -q -h "$H" -p "$P"; then ready=1; break; fi
  sleep 1
done

if [ "$ready" -eq 1 ]; then
  exists=$(psql -h "$H" -p "$P" -U "$U" -d postgres -tAc \
           "SELECT 1 FROM pg_database WHERE datname='${D}'" 2>/dev/null)
  if [ "$exists" != "1" ]; then
    echo "[*] Database '${D}' not found, creating it ..."
    createdb -h "$H" -p "$P" -U "$U" "$D" \
      || echo "[!] Could not create '${D}'. Give role '${U}' CREATEDB or create it manually."
  fi

  PW="${MSF_DB_PASS//\'/\'\'}"
  cat > "$MSF_DATABASE_CONFIG" <<YML
production:
  adapter: postgresql
  database: '${D}'
  username: '${U}'
  password: '${PW}'
  host: '${H}'
  port: ${P}
  pool: 200
  timeout: 5
YML
  echo "[+] Database config written. msfconsole will connect automatically."
else
  echo "[!] PostgreSQL not reachable at ${H}:${P}. Starting WITHOUT a database."
  echo "    See the notes about pg_hba.conf / listen_addresses."
fi

exec "$@"
EOF

WORKDIR /root
VOLUME ["/root/.msf4"]
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["msfconsole", "-q"]
