# Supabase

This directory holds the local configuration for your Supabase project, along with the migrations, functions, and seed data you add over time. Commit it to version control, but leave out local CLI state such as `.temp/` and any file with secrets, like `functions/.env`.

Run `supabase --help` to see what the CLI can do, or read the [local development guide](https://supabase.com/docs/guides/local-development).

[Supabase](https://supabase.com) is an open source Postgres development platform.

## Production auth setup (project Track)

Secrets are typed into the Supabase dashboard by the project owner — never committed, never in `config.jsonc` (it only holds `env(...)` placeholders).

**Email codes from "REPSI TRACK" (Resend SMTP)**
1. Resend: domain `repsi.app` verified (DNS in Cloudflare). Create an API key with sending access.
2. Dashboard → Authentication → Emails → SMTP Settings → enable custom SMTP:
   sender `no-reply@repsi.app`, name `REPSI TRACK`, host `smtp.resend.com`, port `465`, user `resend`, password = the API key.
3. Dashboard → Authentication → Rate Limits → raise "emails sent per hour" (built-in mailer is ~2/hour).
4. Templates are generated: edit `tools/email/build_templates.py`, run `python tools/email/build_templates.py`, then `npx supabase config push` (shows a diff and asks before changing anything). The logo loads from `https://track.repsi.app/email/repsi-track-icon.png`, so deploy the web app first.

**Google sign-in**
1. Google Cloud Console → APIs & Services → OAuth consent screen: app name `REPSI TRACK`, support email, logo, authorized domain `repsi.app`; publish the app when ready (Testing mode only allows listed test users).
2. Credentials → Create OAuth client ID → *Web application*:
   - Authorized JavaScript origins: `https://track.repsi.app`, `https://repsi-track.vercel.app`
   - Authorized redirect URI: `https://youvcfemqxqogycixded.supabase.co/auth/v1/callback`
3. Dashboard → Authentication → Sign In / Providers → Google → enable, paste Client ID and Client Secret, save.
4. Nothing to rebuild: the app reads `/auth/v1/settings` and shows "Continue with Google" automatically. Mobile returns via `app.repsi.track://login-callback` (already in the redirect allow-list).

Google's consent screen will say "continue to youvcfemqxqogycixded.supabase.co" until a Supabase custom domain (paid add-on, e.g. `auth.repsi.app`) is set up.

