I'll write the Dockerfile so it works with your host's PostgreSQL and drops you straight into `msfconsole`.

The Dockerfile is ready, but I haven't built it here because my sandbox can't reach Rapid7's package servers. Do a test build on your side first.

**1. One-time Postgres setup on your host**

```bash
sudo -u postgres psql -c "CREATE ROLE msf LOGIN PASSWORD 'yourpass' CREATEDB;"
```

`CREATEDB` lets the container create the `msf` database itself on first run.

**2. Build**

```bash
docker build --platform linux/amd64 -t msf-amd64 .
```

Add `--build-arg INSTALL_NMAP=true` if you want `db_nmap`.

**3. Run (lands directly in msfconsole)**

```bash
docker run --rm -it --network host \
  -e MSF_DB_PASS=yourpass \
  -v msf-data:/root/.msf4 \
  msf-amd64
```

Inside, `db_status` should show it connected to PostgreSQL. The first start takes a little longer while it creates the database tables.

- **Host networking (Linux):** `--network host` lets the container reach your Postgres at `127.0.0.1:5432`. It also lets your listeners and handlers bind directly on the host.
- **Persistence:** the `msf-data` volume keeps your loot, logs and config between runs.
- **Settings:** override `MSF_DB_HOST`, `MSF_DB_PORT`, `MSF_DB_USER`, `MSF_DB_PASS` and `MSF_DB_NAME` with `-e` as needed.
- **`msfdb` and other tools:** the entrypoint does the database setup (create database, write config) instead of `msfdb init`, so Metasploit doesn't try to start its own Postgres. Other tools run the same way, for example `docker run --rm -it --network host msf-amd64 msfvenom -h`, or `bash` for a shell.
- **Without host networking:** on Docker Desktop or a bridge network, use `-e MSF_DB_HOST=host.docker.internal --add-host=host.docker.internal:host-gateway`. Your Postgres must then listen beyond localhost (`listen_addresses` in `postgresql.conf`) and allow the Docker subnet in `pg_hba.conf` with `scram-sha-256` or `md5`.
- **Size and user:** the image comes to roughly 1.5 GB, because Metasploit ships its own Ruby and gems. It runs as root so handlers can bind to ports like 80 and 443.

If Postgres can't be reached, the container still starts `msfconsole` without a database and prints a warning, so it never fails to launch.
