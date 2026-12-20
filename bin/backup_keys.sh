#!/usr/bin/env bash
set -euo pipefail

# 1. List available secret keys
echo "Available GPG secret keys:"
gpg --list-secret-keys --keyid-format LONG
echo "----------------------------------------"

# 2. Prompt for multiple Key IDs or 'all'
read -rp "Enter Key IDs/emails separated by spaces (or type 'all' for all secret keys): " INPUT

if [ -z "$INPUT" ]; then
    echo "Error: Input cannot be empty."
    exit 1
fi

# Resolve key list
KEYS=()
if [[ "${INPUT,,}" == "all" ]]; then
    mapfile -t KEYS < <(gpg --list-secret-keys --with-colons | awk -F: '/^sec:/ {getline; if ($1=="fpr") print $10}')
    if [ ${#KEYS[@]} -eq 0 ]; then
        echo "Error: No secret keys found."
        exit 1
    fi
else
    read -ra KEYS <<< "$INPUT"
    for KEY_ID in "${KEYS[@]}"; do
        if ! gpg --list-secret-keys "$KEY_ID" > /dev/null 2>&1; then
            echo "Error: Secret key '$KEY_ID' not found."
            exit 1
        fi
    done
fi

# 3. Create a secure, timestamped export folder
EXPORT_DIR="gpg-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$EXPORT_DIR"
chmod 700 "$EXPORT_DIR"

# 4. Export each key + print Git signing commands
echo "Exporting ${#KEYS[@]} key(s) to ./$EXPORT_DIR ..."

for KEY_ID in "${KEYS[@]}"; do
    # Resolve full fingerprint and first UID
    FPR=$(gpg --list-secret-keys --with-colons "$KEY_ID" | awk -F: '/^sec:/ {getline; if ($1=="fpr") {print $10; exit}}')
    UID_NAME=$(gpg --list-secret-keys --with-colons "$KEY_ID" | awk -F: '/^uid:/ {print $10; exit}')
    SHORT_ID="${FPR: -16}"

    echo ""
    echo " -> Exporting $SHORT_ID ($UID_NAME)..."
    gpg --armor --export-secret-keys "$FPR" > "$EXPORT_DIR/secret-${SHORT_ID}.asc"
    gpg --armor --export "$FPR" > "$EXPORT_DIR/public-${SHORT_ID}.asc"

    echo "    Git signing commands for $SHORT_ID:"
    echo "      git config --global user.signingkey $SHORT_ID"
    echo "      git config --global commit.gpgsign true"
done

gpg --export-ownertrust > "$EXPORT_DIR/ownertrust.txt"

# Lock down file permissions
chmod 600 "$EXPORT_DIR"/*

echo ""
echo "----------------------------------------"
echo "Done! Files saved in ./$EXPORT_DIR:"
ls -lh "$EXPORT_DIR"
echo ""
echo "Reminder: Move this folder via an encrypted USB drive and securely delete it once imported."

