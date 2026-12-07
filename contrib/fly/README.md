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
  either one exits so the platform restarts it.
- `fly.toml`: one always-on Machine, the volume at `/data`, HTTPS, and a health check.

## Deploy

You need [flyctl](https://fly.io/docs/flyctl/install/) and a Fly account with a card added.
Run everything from the repository root.

1. Pick an app name (it becomes `<name>.fly.dev`) and create the app:

   ```bash
   fly auth login
   fly apps create <name>
   ```

2. In `contrib/fly/fly.toml`, replace the three `CHANGE-ME` with that name. Change
   `primary_region` if Madrid (`mad`) is not close to you (`fly platform regions`).

3. Create the volume, in the same region:

   ```bash
   fly volumes create opengym_data --size 1 --region mad --app <name>
   ```

4. Deploy:

   ```bash
   fly deploy . --config contrib/fly/fly.toml --dockerfile contrib/fly/Dockerfile
   ```

5. Open `https://<name>.fly.dev` and create your profile. With `FIRST_USER_ADMIN=1` (set in
   `fly.toml`) the first profile becomes the admin.

6. The address is public, so close signup once your profile exists:

   ```bash
   fly secrets set INVITE_ONLY=1 --app <name>
   ```

   (`fly secrets set` restarts the Machine with the new value. You can also add it to `[env]`
   in `fly.toml` and deploy again.) Other settings from `.env.example` work the same way.

## Good to know

- **Hostname.** Passkeys only work on the hostname in `RP_ID` and `ORIGIN`. With your own
  domain (`fly certs add`), change both and deploy again. Passkeys made on the old hostname
  stop working, so do this before you create your profile, or keep password sign-in
  (`PASSWORD_LOGIN=1`) as a way back in.
- **Backups.** Fly takes daily snapshots of the volume (`fly volumes snapshots list`), but they
  are not a backup you hold. Use "Export backup (JSON)" in Settings → Data & backup now and
  then, or
  [WebDAV backup](../../docs/WEBDAV_BACKUP.md).
- **Memory.** The image uses about 50 MB idle. If the Machine runs out of memory, raise
  `memory` in `fly.toml` to `512mb`.
- **Client addresses.** The API sees Fly's proxy as the client address, so its per-address
  limits (wrong passwords, for example) count everyone together. Fine for a personal instance.
- **Not included:** the MCP server (`/mcp` answers that it is not running) and the AI Coach
  runtime (the image is built like api/Dockerfile's default target).

## Other platforms

The image also runs on platforms that set `PORT` (Railway, Render): nginx listens on that port
and the API stays on `API_PORT` (3000). It still needs a persistent volume mounted at `/data`.
