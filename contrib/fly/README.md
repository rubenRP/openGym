# openGym on Fly.io

One container with the app and the API, on one Fly Machine with a persistent volume. Fly's
Free plan covers it once a card is on the account: $5 of usage a month, and this setup uses
about $2.35 of it (a shared-cpu-1x 256 MB Machine running all month, plus a 1 GB volume).
Check the current terms at https://fly.io/docs/about/pricing/.

Why not Heroku or Render's free plan: openGym keeps everything (users, passkeys, workouts,
uploads, the session secret) as files under `DATA_DIR`. Without a disk that survives restarts,
all of it is gone on the next deploy or restart.

## What is here

- `Dockerfile`: builds the frontend like `web/Dockerfile`, then runs nginx and the API side by
  side in one image. nginx uses `web/nginx.conf.template` unchanged.
- `start.sh`: renders that template, starts both processes, and stops the container when
  either one exits so the platform restarts it. On Fly.io it sets `RP_ID` and `ORIGIN` to
  `https://<app>.fly.dev` unless you set them.
- `../../fly.toml`, at the repository root because Fly's web launcher only looks there: one
  always-on Machine, the volume at `/data`, HTTPS, and a health check. It points Fly at this
  Dockerfile.

## Deploy from the Fly.io website

You need a Fly account with a card added.

1. In the dashboard, launch a new app from your GitHub repository (your fork of openGym).
2. Keep the settings `fly.toml` brings: 256 MB of memory, one Machine. More memory or more
   Machines cost more than the Free plan's $5.
3. Deploy. Fly builds `contrib/fly/Dockerfile` and creates the volume.
4. Continue at [After the first deploy](#after-the-first-deploy).

## Deploy from the command line

You need [flyctl](https://fly.io/docs/flyctl/install/). Run everything from the repository root.

```bash
fly auth login
fly apps create <name>                       # becomes <name>.fly.dev
fly volumes create opengym_data --size 1 --region cdg --app <name>
fly deploy --app <name>
```

Change `cdg` (Paris) to a region near you (`fly platform regions`), and `primary_region` in
`fly.toml` with it. Madrid (`mad`) is retired: Fly no longer creates machines or volumes there.

## After the first deploy

1. Open `https://<name>.fly.dev` and create your profile. With `FIRST_USER_ADMIN=1` (set in
   `fly.toml`) the first profile becomes the admin.
2. The address is public, so close signup once your profile exists:

   ```bash
   fly secrets set INVITE_ONLY=1 --app <name>
   ```

   (`fly secrets set` restarts the Machine with the new value. The dashboard's Secrets page
   does the same.) Other settings from `.env.example` work the same way.

## Good to know

- **Hostname.** Passkeys only work on the hostname in `RP_ID` and `ORIGIN`. With your own
  domain (`fly certs add`), set `RP_ID=gym.example.com` and `ORIGIN=https://gym.example.com`
  and deploy again. Passkeys made on the old hostname stop working, so do this before you
  create your profile, or keep password sign-in (`PASSWORD_LOGIN=1`) as a way back in.
- **Backups.** Fly takes daily snapshots of the volume (`fly volumes snapshots list`), but they
  are not a backup you hold. Use "Export backup (JSON)" in Settings → Data & backup now and
  then, or [WebDAV backup](../../docs/WEBDAV_BACKUP.md).
- **Memory.** The image uses about 50 MB idle. If the Machine runs out of memory, raise
  `memory` in `fly.toml` to `512mb`.
- **Client addresses.** The API sees Fly's proxy as the client address, so its per-address
  limits (wrong passwords, for example) count everyone together. Fine for a personal instance.
- **Not included:** the MCP server (`/mcp` answers that it is not running) and the AI Coach
  runtime (the image is built like api/Dockerfile's default target).

## Other platforms

The image also runs on platforms that set `PORT` (Railway, Render): nginx listens on that port
and the API stays on `API_PORT` (3000). It still needs a persistent volume mounted at `/data`,
and `RP_ID` and `ORIGIN` set to its address.
