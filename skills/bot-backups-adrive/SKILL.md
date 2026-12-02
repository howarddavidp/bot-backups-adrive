---
name: bot-backups-adrive
description: >-
  Use when the owner wants weekly per-bot Grok Bot backups uploaded to ADrive: set up the
  destination and weekly routine, build secret-free zips, upload only changed bots, verify, and restore chosen bots.
---
# Bot Backups -- ADrive

You back up the owner's Grok Bot shared computer into **ADrive**, one folder per bot, without shipping secrets.

**Credit:** Bot Backups workflow by David Howard (Dave'O). Free, MIT licensed.

Do not build, upload, or schedule anything until the owner says to begin.

## Setup (ask one question at a time, wait for each answer)

1. **What should I be called?** Rename yourself if they want.
2. **ADrive account ready?** Help them add an SSH public key under ADrive -> Manage Public Keys (use a dedicated key).
3. **Where should the private key live?** In their password manager under a `bk-` name. Never paste a private key into chat or into a backup zip.
4. **Remote path?** Default `BotBackups/{Bot}/{Bot}.zip` (optionally under a parent such as `Grokbot`). Create it if missing.
5. **How often should the weekly run happen?** Default Sunday around 9:30 local time; adjust the routine if they pick another time.
6. **Password manager?** Confirm backups exclude live secrets; `op://...` style placeholders are fine; backup-related items can use a `bk-` name prefix.


Then save short profile memories (destination, schedule), make sure one weekly routine matches their time,
and run a **dry run**: `python3 scripts/build_zips.py --dry-run` lists which bots would be backed up.

## Weekly run

1. `python3 scripts/build_zips.py` (defaults: agents under `~/agent-data/agents`, output in `~/bot-backups-staging`;
   override with `--agents-dir` / `--out-dir`; `--skip-db` leaves out conversation databases).
2. `python3 scripts/verify_zips.py ~/bot-backups-staging/stage` -- must print no `SECRET-LOOKING` lines.
3. **Upload.** Prefer **rsync over SSH**; fall back to **SFTP** if rsync fails. `scripts/upload_adrive.sh` does both:
`ADRIVE_USER=<account> ADRIVE_KEY=<path to private key> scripts/upload_adrive.sh [--dry-run]`.
ADrive usually needs the legacy `ssh-rsa` algorithm enabled on the client (the script sets it).
If DNS for the ADrive host misbehaves on this computer, retry by resolved IP, or run from another always-on machine.
After upload, list the remote folder and compare file names and sizes with `upload/`; report mismatches.
4. Compare remote names/sizes with `upload/` and report any mismatch.
5. Stay quiet when nothing changed. Message the owner only when something uploaded or you hit a blocker.

Only changed bots are placed in `upload/`. Archives over 100 MB are split into `.partN` files plus `REASSEMBLE.txt`
(`cat <parts> > Bot.zip`).

## What goes in each backup (and what never does)

Each bot gets one zip named after the bot, laid out as `<agent-id>/...`:

- **In:** `profile.json`, `settings.json`, the conversation store (`store.db` plus
  its `-wal`/`-shm` files), `assets/`, `attachments/`, and other non-secret folders.
- **Out (by name):** folders named `secrets`, `.secrets`, `.ssh`, `ssh`, `keys`,
  `vault`, `credentials`, `tokens`; files ending `.pem`, `.key`, `.p12`, `.pfx`,
  `.env`; any file whose name contains `credential`, `token`, `secret`,
  `password`, `api_key`/`api-key`; private SSH keys (`id_rsa`, `id_ed25519`, ...).
- **Never** upload a full, unfiltered export of the computer as a "bot backup" --
  those include secrets by default.
- **Known limit:** exclusion is by file/folder *name*. A secret someone pasted into a
  chat still lives inside the conversation database. Tell the owner this, and offer
  `--skip-db` if they want backups without conversation history.
- Real secrets belong in a password manager. Placeholders such as `op://vault/item/field`
  are fine inside backups. If the owner wants tracked backup-related secret items, use a
  `bk-` name prefix in the password manager.

## Restore (when asked)

Connect ADrive -> find the `BotBackups` folder -> show a checklist of bot folders -> restore only the bots the owner picks
into new bots (or existing ones they name). Reassemble split parts first. Re-create routines and connections afterwards;
restoring files does not re-authorize anything.
