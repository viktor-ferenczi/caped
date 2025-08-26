#!/bin/bash
set -euo pipefail

echo "---"
date -Is
echo "---"

. "$HOME/bin/env.sh"

# Produce today's archive
cd "$CAPED_BACKUP_DIR"
TODAY=$(date -I)
FILENAME="Programs.${TODAY}.tar.gz"
tar -czf "$FILENAME" "$CAPED_DATA_DIR"

# FIXME: The rest of the script would copy to Google Drive or other cloud storage, disable those for now
exit 0

# Backup today's archive
rclone copy "${FILENAME}" "${CAPED_BACKUP_REMOTE_NAME}:${CAPED_BACKUP_REMOTE_DIR}/"
rm "${FILENAME}"

# Remove old backups only once a new backup is succeeded (otherwise this script has failed already)
# It is normal for this step to fail until we have enough past backups to have something to delete.
#REMOVE_DATE=$(date -I --date="yesterday")
REMOVE_DATE=$(date -I --date="a week ago")
REMOVE_FILENAME="Programs.${REMOVE_DATE}.tar.gz"
rclone delete "${CAPED_BACKUP_REMOTE_NAME}:${CAPED_BACKUP_REMOTE_DIR}/${REMOVE_FILENAME}"
