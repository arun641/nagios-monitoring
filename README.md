# nagios-monitoring

A **hybrid Nagios Core monitoring setup**: the Nagios server runs on an AWS
EC2 instance, while on-prem LAN nodes report in using **NRDP passive checks**.
This avoids opening inbound ports on the on-prem network — nodes push results
out to the cloud collector over HTTPS.

## Architecture

```
        on-prem LAN                         AWS (public)
   ┌───────────────────┐               ┌────────────────────┐
   │  node1  send_nrdp ─┼──HTTPS 443──▶ │  EC2: Nagios Core   │
   │  node2  send_nrdp ─┼──────────────▶│  + NRDP agent (PHP) │
   │  node3  send_nrdp ─┼──────────────▶│  Apache + web UI    │
   └───────────────────┘               └────────────────────┘
     (cron pushes results)               (passive checks only)
```

- **Passive checks**: the server never connects to on-prem nodes. Each node
  runs `client/send_nrdp.sh` on a cron schedule and POSTs its status.
- **Freshness**: services are configured with `check_freshness` so a node that
  stops reporting is flagged stale/critical automatically.

## Layout

```
server/
  conf/
    hosts.cfg        # host definitions for on-prem nodes
    services.cfg     # passive services with freshness thresholds
    commands.cfg     # check commands (incl. stale-freshness command)
  install_nagios_ec2.sh   # install Nagios Core + NRDP on Ubuntu EC2
client/
  send_nrdp.sh       # collect local metrics and POST via NRDP
  nrdp-node.cron     # example crontab entry for a node
```

## Setup summary

1. **Server (EC2):** run `server/install_nagios_ec2.sh`, then drop the files in
   `server/conf/` into `/usr/local/nagios/etc/objects/` and reference them from
   `nagios.cfg`. Open only 443 inbound in the security group.
2. **Each node:** copy `client/send_nrdp.sh`, set `NRDP_URL` and `NRDP_TOKEN`,
   and install the cron entry from `client/nrdp-node.cron`.

## License

MIT
