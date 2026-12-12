# Deploying on a small VM (AWS Lightsail)

Runs the server as a non-root, read-only container behind Caddy, which gets the TLS
certificate. Sized for Lightsail's $5/month plan (512 MB, static IPv4 included).

## 1. The VM

1. Create a Lightsail instance: Linux, Ubuntu LTS, the $5 plan with a public IPv4.
2. Attach a static IP, and add a DNS `A` record for your host name pointing at it.
3. Networking → IPv4 firewall:

   | Port | Source | Why |
   |---|---|---|
   | 80 | Any | Let's Encrypt issues and renews the certificate here |
   | 443 | `160.79.104.0/21`, `153.61.208.0/20`, and your own IP during set-up | Claude's servers, and your browser for the two sign-ins |
   | 22 | Lightsail browser SSH only | Administration |

   The two ranges are Anthropic's published outbound addresses
   (<https://platform.claude.com/docs/en/api/ip-addresses>); check that page for changes.
   They are shared by every Anthropic customer, so the password is still what protects you.
   Remove your own IP once step 3 is done. Add it back whenever you need to sign in again.

4. On the VM, add swap (the build needs more than 512 MB) and install Docker:

   ```bash
   sudo fallocate -l 1G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile
   echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
   curl -fsSL https://get.docker.com | sudo sh
   ```

## 2. The server

```bash
git clone https://github.com/<you>/whoop-mcp-server.git && cd whoop-mcp-server/deploy
cp .env.example .env && chmod 600 .env
# fill in .env (see the comments in it)
sudo docker compose up -d --build
sudo docker compose logs -f whoop
```

`https://<DOMAIN>/health` should answer `{"status":"ok"}`.

## 3. Connect

1. In the WHOOP developer dashboard, set the app's redirect URL to `https://<DOMAIN>/callback`.
2. In Claude: Customize → Connectors → Add custom connector, URL `https://<DOMAIN>/mcp`.
   Sign in with `MCP_AUTH_PASSWORD`.
3. Ask Claude to connect WHOOP; it gives you a link (`get_auth_url`). Open it and approve.
4. Remove your own IP from the port 443 rule.

## Updating

```bash
git pull && cd deploy && sudo docker compose up -d --build
```

The `whoop-data` volume keeps the sign-ins and the encrypted WHOOP tokens across rebuilds.
Back it up only somewhere you trust: with `.env` it is enough to read your WHOOP data.
