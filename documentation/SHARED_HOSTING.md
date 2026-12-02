# One shared application for you and your friends

## How it works

Everyone visits one HTTPS website. Vue talks to the backend through the same website's /api path. The single Spring Boot backend stores users/reminders in the server's MySQL database and sends mail using the owner's private Gmail SMTP configuration. Each reminder has its own recipient address. Friends do not need your App Password, Docker, MySQL, or downloaded source code.

```mermaid
flowchart LR
    A[Your browser] --> H[One public HTTPS website]
    B[Friend's browser] --> H
    H --> N[Nginx and Spring Boot]
    N --> M[(Shared MySQL)]
    N --> G[Gmail SMTP: owner's private credential]
    G --> R[Each reminder's recipient]
```

## Temporary sharing without a server or domain

An optional docker-compose.share.yml and tools/Start-SharedPreview.ps1 are prepared. They use Cloudflare's official cloudflared image to create a temporary HTTPS URL forwarding to the existing frontend. The helper preserves private Gmail/database/JWT settings and adds only the generated HTTPS origin to CORS. It requires explicit approval before execution because it publishes registration, login and authenticated API routes through Cloudflare. Anyone with the URL can reach the site and register; registered users can schedule reminders sent by the configured Gmail account. Cloudflare carries website/API traffic; the Gmail App Password remains server-side.

Automatic approval review rejected the initial startup attempt pending explicit approval of this scope. No tunnel was started and no shared URL was generated. Do not describe the prepared files as a live public deployment. After approval, run the helper in your own project folder. Keep the computer and Docker running. Stop just the preview with:

```powershell
docker compose -f docker-compose.yml -f docker-compose.share.yml stop share
```

The local application continues running when the preview stops. The generated hostname can change after restarting the tunnel. This is a testing option, not stable public hosting. Official reference: https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/

## What must be provided for permanent publication

- A server reachable from the internet with Docker Engine/Compose and enough resources to build Java/Node images and run MySQL.
- A public domain/subdomain whose DNS points to that server.
- Authorized access to administer that server. Enter passwords/keys privately; do not send them through chat.
- Inbound TCP ports 80/443 for HTTPS/certificate validation and outbound access to Gmail SMTP port 587. Check the hosting provider's SMTP restrictions.

The current local application and Gmail setup remain running. No public URL has been created yet. `localhost` is always the computer opening that address, not a shared internet server.

## Transfer source without your Gmail password

From Windows PowerShell in the project root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-DeploymentBundle.ps1
```

The archive is created in .local-data/deployment. It excludes private .env, node_modules, build output, database data, captured messages, logs, and Git metadata. Upload the source archive to your own server using its authenticated file-transfer mechanism. Extract into a new application directory. This transfers source only, not existing user accounts or reminder data. Migrating the existing MySQL database is a separate backup/restore operation.

## Configure the server privately

Create fresh database and JWT secrets on the server. If Node is installed, run:

```sh
node tools/init-env.mjs
chmod 600 .env
```

If only Docker is installed, run the bundled generator inside Node:

```sh
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/workspace" -w /workspace node:26-alpine node tools/init-env.mjs
chmod 600 .env
```

Edit .env privately on the server. Preserve generated database/JWT values. Set the actual domain and Gmail configuration:

```dotenv
APP_DOMAIN=reminder.your-domain.com
CORS_ORIGINS=https://reminder.your-domain.com
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USERNAME=your-sender@gmail.com
SMTP_PASSWORD=your-private-google-app-password
SMTP_AUTH=true
SMTP_STARTTLS=true
MAIL_FROM=your-sender@gmail.com
```

These are placeholders, not working credentials. Create a dedicated App Password for the shared deployment and enter it only on the server. Never place it in the downloadable source or the frontend. Fresh environment passwords do not change passwords in a pre-existing MySQL volume; initialize in a fresh server directory/volume or follow a deliberate database migration plan.

## Start and verify

With DNS pointing at the server and 80/443 reachable:

```sh
docker compose -f docker-compose.yml -f docker-compose.production.yml config --quiet
docker compose -f docker-compose.yml -f docker-compose.production.yml up --build -d --wait --wait-timeout 240
docker compose -f docker-compose.yml -f docker-compose.production.yml ps
```

Caddy obtains HTTPS certificates and routes to frontend:80; Nginx routes /api to backend:8080; the backend connects to db:3306. Database/backend/Mailpit host ports remain bound to loopback. Certificate and MySQL state use persistent volumes.

Visit your actual HTTPS domain. Register two test accounts, confirm users cannot access each other's reminders, then schedule one reminder to an address you control and check history and the inbox. Do not run the capture-SMTP fixture scripts against Gmail. Share the HTTPS URL with friends after the checks pass. They register on this shared site; accounts from their separate local installations are not automatically migrated.

See COMPLETE_GUIDE.md for backup, restart, SMTP outcome handling and troubleshooting. Public DNS, TLS, external reachability and shared-user sending must be tested on the actual server; local Compose validation alone does not verify those.
