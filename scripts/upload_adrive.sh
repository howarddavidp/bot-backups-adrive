#!/usr/bin/env bash
# Upload staged backups to ADrive over SSH: rsync first, SFTP fallback.  MIT License.
# Credit: Bot Backups workflow by David Howard (Dave'O).
#
# Required environment:
#   ADRIVE_USER   your ADrive account name
#   ADRIVE_KEY    path to the dedicated private key whose public half you added in
#                 ADrive -> Manage Public Keys (keep it in your password manager)
# Optional:
#   ADRIVE_HOST   default sftp.adrive.com   (set to a resolved IP if DNS misbehaves)
#   REMOTE_DIR    default BotBackups
#   BOT_BACKUPS_OUT_DIR  default ~/bot-backups-staging
# Usage: scripts/upload_adrive.sh [--dry-run]
set -euo pipefail
: "${ADRIVE_USER:?set ADRIVE_USER}"
: "${ADRIVE_KEY:?set ADRIVE_KEY (path to private key)}"
HOST="${ADRIVE_HOST:-sftp.adrive.com}"
REMOTE_DIR="${REMOTE_DIR:-BotBackups}"
SRC="${BOT_BACKUPS_OUT_DIR:-$HOME/bot-backups-staging}/upload"
DRY=0; [[ "${1:-}" == "--dry-run" ]] && DRY=1
[[ -d "$SRC" ]] || { echo "nothing staged at $SRC (run build_zips.py first)" >&2; exit 2; }
[[ -r "$ADRIVE_KEY" ]] || { echo "cannot read ADRIVE_KEY" >&2; exit 2; }
if (( DRY )); then
  echo "[dry-run] would upload to ${ADRIVE_USER}@${HOST}:${REMOTE_DIR}/ (no connection made):"
  (cd "$SRC" && find . -type f | sort)
  exit 0
fi

# ADrive often only offers the legacy ssh-rsa algorithm.
SSH_OPTS=(-i "$ADRIVE_KEY" -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new
          -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa)

try_rsync() {
  command -v rsync >/dev/null || return 1
  local flags=(-rt --partial --checksum)
  rsync "${flags[@]}" -e "ssh ${SSH_OPTS[*]}" "$SRC"/ "${ADRIVE_USER}@${HOST}:${REMOTE_DIR}/"
}

try_sftp() {
  local batch; batch="$(mktemp)"; trap 'rm -f "$batch"' RETURN
  echo "-mkdir ${REMOTE_DIR}" > "$batch"
  while IFS= read -r -d '' dir; do
    bot="$(basename "$dir")"
    echo "-mkdir \"${REMOTE_DIR}/${bot}\"" >> "$batch"
    while IFS= read -r -d '' f; do
      echo "put \"${f}\" \"${REMOTE_DIR}/${bot}/$(basename "$f")\"" >> "$batch"
    done < <(find "$dir" -maxdepth 1 -type f -print0)
  done < <(find "$SRC" -mindepth 1 -maxdepth 1 -type d -print0)
  sftp "${SSH_OPTS[@]}" -b "$batch" "${ADRIVE_USER}@${HOST}"
}

if try_rsync; then echo "rsync upload ok"; else echo "rsync failed or unavailable; trying SFTP" >&2; try_sftp; echo "sftp upload ok"; fi
echo "Verify: list ${REMOTE_DIR}/ on ADrive and compare names/sizes with $SRC"
