#!/bin/bash
# Patch ovn-ctl to add run_sb_relay_ovsdb and --db-sb-relay-config-file support.
# These features exist in Ubuntu cloud archive OVN 24.03.2 but are missing from
# upstream OVN 24.03.x sources used for our custom build.

OVN_CTL="${OVN_CTL:-/usr/share/ovn/scripts/ovn-ctl}"

set -euo pipefail

# 1. Add 'local config_file' after 'local logfile' in start_ovsdb__
sed -i '/^    local logfile$/a\    local config_file' "$OVN_CTL"

# 2. Add 'eval config_file=...' after 'eval schema=...'
LINE=$(grep -n 'eval schema=' "$OVN_CTL" | grep 'DB_${DB}_SCHEMA' | head -1 | cut -d: -f1)
sed -i "${LINE}a\    eval config_file=\\\\\$DB_\${DB}_CONFIG_FILE" "$OVN_CTL"

# 3. Replace '--remote=punix:$sock --pidfile=$db_pid_file' with config-file logic
sed -i '/^    set "\$@" --remote=punix:\$sock --pidfile=\$db_pid_file$/c\    set "$@" --pidfile=$db_pid_file\n    if test X"$config_file" = X; then\n        set "$@" --remote=punix:$sock\n    else\n        set "$@" --config-file=$config_file\n    fi' "$OVN_CTL"

# 4. Add '&& test X"$config_file" = X' to use_remote_in_db check
sed -i '/^    if test X"\$use_remote_in_db" != Xno; then$/c\    if test X"$use_remote_in_db" != Xno \&\& test X"$config_file" = X; then' "$OVN_CTL"

# 5. Add run_sb_relay_ovsdb() after run_sb_ovsdb() — use line-number insert
LINE=$(grep -n '^run_sb_ovsdb() {$' "$OVN_CTL" | head -1 | cut -d: -f1)
CLOSURE=$((LINE + 3))  # closing brace of run_sb_ovsdb
sed -i "${CLOSURE}a\\
run_sb_relay_ovsdb() {\\
    DB_SB_RELAY_DETACH=no\\
    start_sb_relay_ovsdb\\
}" "$OVN_CTL"

# 6. Add DB_SB_RELAY_CONFIG_FILE= after DB_SB_RELAY_USE_REMOTE_IN_DB
sed -i '/^    DB_SB_RELAY_USE_REMOTE_IN_DB="yes"$/a\    DB_SB_RELAY_CONFIG_FILE=' "$OVN_CTL"

# 7. Add --db-sb-relay-config-file help text after --db-sb-relay-ctrl-sock
sed -i '/^  --db-sb-relay-ctrl-sock=SOCKET/a\  --db-sb-relay-config-file=FILE OVN_Southbound relay ovsdb-server configuration file.' "$OVN_CTL"

# 8. Add case entry for run_sb_relay_ovsdb after run_sb_ovsdb)
LINE=$(grep -n '^    run_sb_ovsdb)$' "$OVN_CTL" | head -1 | cut -d: -f1)
CLOSE_CASE=$((LINE + 2))  # closing ;; of run_sb_ovsdb case
sed -i "${CLOSE_CASE}a\\    run_sb_relay_ovsdb)\\n        run_sb_relay_ovsdb\\n        ;;" "$OVN_CTL"

# 9. Make $file conditional on config_file (like Ubuntu does)
#    ovsdb-relay mode has no database file — $file is empty — passing it
#    confuses ovsdb-server ("Databases should be specified in a config file")
LINE=$(grep -n 'run_ovsdb_in_bg="no"' "$OVN_CTL" | head -1 | cut -d: -f1)
# Insert conditional $file append BEFORE the detach check (LINE+2 is 'if test X$detach...')
FILE_LINE=$((LINE + 2))
sed -i "${FILE_LINE}i\\    if test X\"\\\$config_file\" = X; then\\
        set \"\\\$@\" \"\\\$file\"\\
    fi" "$OVN_CTL"
# Now remove $file from the two start lines (it's in $@ now)
sed -i 's|"\$@" \$file &|"$@" \&|' "$OVN_CTL"
sed -i 's|start_wrapped_daemon "\$wrapper" ovsdb-\$db "" "\$@" "\$file"|start_wrapped_daemon "$wrapper" ovsdb-$db "" "$@"|' "$OVN_CTL"

echo "ovn-ctl patched successfully"
