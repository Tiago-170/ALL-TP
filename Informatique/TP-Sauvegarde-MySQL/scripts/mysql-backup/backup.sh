#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

export PATH='/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin'

SCRIPT_PATH="$(readlink -f -- "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname -- "$SCRIPT_PATH")"
CONFIG_FILE="$SCRIPT_DIR/config.env"
DB_NAME='MetalStorm'
BACKUP_DIR='/home/sio/mysql-backups/backups'
LOG_DIR="$SCRIPT_DIR/logs"
LOG_FILE="$LOG_DIR/backup.log"
CRON_LOG="$LOG_DIR/cron.log"
LOCK_FILE="$LOG_DIR/backup.lock"
STATE_FILE="$LOG_DIR/last_success_epoch"
CRON_MARKER='# METALSTORM_MYSQL_BACKUP_CRON'

MYSQL_CNF=''
DUMP_TMP=''
DUMP_ERROR=''
STATE_TMP=''
DISCORD_CONFIG=''
DISCORD_PAYLOAD=''

cleanup() {
    [[ -z "$MYSQL_CNF" || ! -e "$MYSQL_CNF" ]] || rm -f -- "$MYSQL_CNF"
    [[ -z "$DUMP_TMP" || ! -e "$DUMP_TMP" ]] || rm -f -- "$DUMP_TMP"
    [[ -z "$DUMP_ERROR" || ! -e "$DUMP_ERROR" ]] || rm -f -- "$DUMP_ERROR"
    [[ -z "$STATE_TMP" || ! -e "$STATE_TMP" ]] || rm -f -- "$STATE_TMP"
    [[ -z "$DISCORD_CONFIG" || ! -e "$DISCORD_CONFIG" ]] || rm -f -- "$DISCORD_CONFIG"
    [[ -z "$DISCORD_PAYLOAD" || ! -e "$DISCORD_PAYLOAD" ]] || rm -f -- "$DISCORD_PAYLOAD"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

usage() {
    cat <<'EOF'
Usage: backup.sh {backup|run|install-cron|uninstall-cron|status}

  backup          Exécute immédiatement une sauvegarde.
  run             Exécute une sauvegarde si l'intervalle est écoulé (Cron).
  install-cron    Installe/remplace la tâche Cron de l'utilisateur courant.
  uninstall-cron  Supprime cette tâche Cron.
  status          Affiche l'état de la tâche Cron.
EOF
}

log() {
    local message=$*
    local line
    line="[$(date '+%Y-%m-%d %H:%M:%S%z')] $message"
    printf '%s\n' "$line" | tee -a "$LOG_FILE"
}

die() {
    printf 'ERREUR: %s\n' "$*" >&2
    exit 1
}

require_sio() {
    [[ "$(id -un)" == 'sio' ]] || die "Cette opération doit être exécutée par l'utilisateur Linux sio."
}

get_user_crontab() {
    local output
    if output="$(crontab -l 2>&1)"; then
        printf '%s\n' "$output"
    elif [[ "$output" == *'no crontab for '* ]]; then
        return 0
    else
        printf 'Impossible de lire la crontab: %s\n' "$output" >&2
        return 1
    fi
}

remove_cron_entry() {
    require_sio
    command -v crontab >/dev/null 2>&1 || die "crontab est introuvable. Installez le paquet cron."

    local current filtered
    current="$(get_user_crontab)" || return 1
    filtered="$(mktemp /tmp/metalstorm-crontab-filtered.XXXXXX)"
    chmod 600 "$filtered"
    printf '%s\n' "$current" | awk -v marker="$CRON_MARKER" 'index($0, marker) == 0' > "$filtered"

    if [[ "$current" == *"$CRON_MARKER"* ]]; then
        if ! crontab "$filtered"; then
            rm -f -- "$filtered"
            die "Échec de la mise à jour de la crontab."
        fi
        printf 'Tâche Cron MetalStorm supprimée pour %s.\n' "$(id -un)"
    else
        printf 'Aucune tâche Cron MetalStorm n’est installée pour %s.\n' "$(id -un)"
    fi
    rm -f -- "$filtered"
}

prepare_private_dir() {
    local path=$1 owner
    [[ ! -L "$path" ]] || die "Le répertoire ne doit pas être un lien symbolique: $path"
    mkdir -p -- "$path"
    [[ -d "$path" ]] || die "Ce chemin n'est pas un répertoire: $path"
    owner="$(stat -c '%u' -- "$path")"
    [[ "$owner" == "$EUID" ]] || die "Le répertoire doit appartenir à l'utilisateur courant: $path"
    chmod 700 -- "$path"
}

prepare_private_file() {
    local path=$1 owner
    [[ ! -L "$path" ]] || die "Le fichier ne doit pas être un lien symbolique: $path"
    if [[ ! -e "$path" ]]; then
        : > "$path"
    fi
    [[ -f "$path" ]] || die "Ce chemin n'est pas un fichier ordinaire: $path"
    owner="$(stat -c '%u' -- "$path")"
    [[ "$owner" == "$EUID" ]] || die "Le fichier doit appartenir à l'utilisateur courant: $path"
    chmod 600 -- "$path"
}

prepare_runtime() {
    prepare_private_dir "$BACKUP_DIR"
    prepare_private_dir "$LOG_DIR"
    prepare_private_file "$LOG_FILE"
    prepare_private_file "$CRON_LOG"
    prepare_private_file "$LOCK_FILE"
}

load_config() {
    [[ -f "$CONFIG_FILE" && ! -L "$CONFIG_FILE" ]] ||
        die "Fichier de configuration manquant ou invalide: $CONFIG_FILE"
    [[ "$(stat -c '%u' -- "$CONFIG_FILE")" == "$EUID" ]] ||
        die "config.env doit appartenir à l'utilisateur courant."
    [[ "$(stat -c '%a' -- "$CONFIG_FILE")" == '600' ]] ||
        die "Les permissions de config.env doivent être exactement 600 (chmod 600 config.env)."

    local had_user=${MYSQL_USER+x} env_user=${MYSQL_USER-}
    local had_password=${MYSQL_PASSWORD+x} env_password=${MYSQL_PASSWORD-}
    local had_interval=${BACKUP_INTERVAL_MINUTES+x} env_interval=${BACKUP_INTERVAL_MINUTES-}
    local had_webhook=${DISCORD_WEBHOOK_URL+x} env_webhook=${DISCORD_WEBHOOK_URL-}

    # config.env est un fichier shell privé, créé et modifiable par sio.
    # shellcheck disable=SC1090
    source "$CONFIG_FILE"

    [[ "$had_user" != x ]] || MYSQL_USER=$env_user
    [[ "$had_password" != x ]] || MYSQL_PASSWORD=$env_password
    [[ "$had_interval" != x ]] || BACKUP_INTERVAL_MINUTES=$env_interval
    [[ "$had_webhook" != x ]] || DISCORD_WEBHOOK_URL=$env_webhook

    MYSQL_USER=${MYSQL_USER:-admin}
    MYSQL_PASSWORD=${MYSQL_PASSWORD:-}
    BACKUP_INTERVAL_MINUTES=${BACKUP_INTERVAL_MINUTES:-1}
    DISCORD_WEBHOOK_URL=${DISCORD_WEBHOOK_URL:-}

    [[ -n "$MYSQL_USER" ]] || die "MYSQL_USER ne peut pas être vide."
    [[ -n "$MYSQL_PASSWORD" ]] || die "MYSQL_PASSWORD doit être défini dans config.env ou l'environnement."
    [[ "$MYSQL_USER" != *$'\n'* && "$MYSQL_USER" != *$'\r'* ]] ||
        die "MYSQL_USER ne peut pas contenir de saut de ligne."
    [[ "$MYSQL_PASSWORD" != *$'\n'* && "$MYSQL_PASSWORD" != *$'\r'* ]] ||
        die "MYSQL_PASSWORD ne peut pas contenir de saut de ligne."
    if [[ -n "$DISCORD_WEBHOOK_URL" ]]; then
        [[ "$DISCORD_WEBHOOK_URL" =~ ^https://discord\.com/api/webhooks/[0-9]+/[A-Za-z0-9_.-]+$ ]] ||
            die "DISCORD_WEBHOOK_URL doit être une URL de webhook Discord valide."
    fi
    [[ "$BACKUP_INTERVAL_MINUTES" =~ ^[0-9]{1,6}$ ]] ||
        die "BACKUP_INTERVAL_MINUTES doit être un entier positif en minutes."

    BACKUP_INTERVAL_MINUTES=$((10#$BACKUP_INTERVAL_MINUTES))
    (( BACKUP_INTERVAL_MINUTES >= 1 && BACKUP_INTERVAL_MINUTES <= 525600 )) ||
        die "BACKUP_INTERVAL_MINUTES doit être compris entre 1 et 525600."

    export -n MYSQL_PASSWORD DISCORD_WEBHOOK_URL
}

create_mysql_defaults_file() {
    local escaped_user escaped_password
    escaped_user=${MYSQL_USER//\\/\\\\}
    escaped_user=${escaped_user//\"/\\\"}
    escaped_password=${MYSQL_PASSWORD//\\/\\\\}
    escaped_password=${escaped_password//\"/\\\"}

    MYSQL_CNF="$(mktemp /tmp/metalstorm-mysql-client.XXXXXX)"
    chmod 600 "$MYSQL_CNF"
    printf '[client]\nuser="%s"\npassword="%s"\nhost="localhost"\n' \
        "$escaped_user" "$escaped_password" > "$MYSQL_CNF"
}

write_success_state() {
    local epoch=$1
    STATE_TMP="$(mktemp "$LOG_DIR/.last-success.XXXXXX")"
    chmod 600 "$STATE_TMP"
    printf '%s\n' "$epoch" > "$STATE_TMP"
    mv -f -- "$STATE_TMP" "$STATE_FILE"
    STATE_TMP=''
}

notify_discord() {
    local message=$1

    [[ -n "$DISCORD_WEBHOOK_URL" ]] || return 0
    if ! command -v curl >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1; then
        log "AVERTISSEMENT: notification Discord ignorée (curl et python3 sont requis)."
        return 1
    fi

    DISCORD_CONFIG="$(mktemp /tmp/metalstorm-discord-curl.XXXXXX)"
    DISCORD_PAYLOAD="$(mktemp /tmp/metalstorm-discord-message.XXXXXX)"
    chmod 600 "$DISCORD_CONFIG" "$DISCORD_PAYLOAD"
    printf 'url = "%s"\n' "$DISCORD_WEBHOOK_URL" > "$DISCORD_CONFIG"
    if ! python3 -c \
        'import json,sys; print(json.dumps({"content":sys.argv[1],"allowed_mentions":{"parse":[]}}))' \
        "$message" > "$DISCORD_PAYLOAD"; then
        log "AVERTISSEMENT: impossible de préparer la notification Discord."
        return 1
    fi

    if ! curl --config "$DISCORD_CONFIG" \
        --silent --show-error --fail --max-time 10 \
        --header 'Content-Type: application/json' \
        --data-binary "@$DISCORD_PAYLOAD" \
        --output /dev/null >/dev/null 2>&1; then
        log "AVERTISSEMENT: envoi de la notification Discord échoué."
        return 1
    fi

    rm -f -- "$DISCORD_CONFIG" "$DISCORD_PAYLOAD"
    DISCORD_CONFIG=''
    DISCORD_PAYLOAD=''
}

prune_backups() {
    local listing name failed=0
    local -a backups=()

    if ! listing="$(find "$BACKUP_DIR" -maxdepth 1 -type f \
        -name "${DB_NAME}_*.sql" -printf '%f\n' | LC_ALL=C sort -r)"; then
        log "AVERTISSEMENT: impossible de lister les sauvegardes pour appliquer la rétention."
        return 1
    fi
    if [[ -n "$listing" ]]; then
        mapfile -t backups <<< "$listing"
    fi

    for name in "${backups[@]:5}"; do
        [[ "$name" =~ ^MetalStorm_[0-9]{8}_[0-9]{6}_[A-Za-z0-9]{6}\.sql$ ]] || {
            log "AVERTISSEMENT: nom de sauvegarde inattendu, suppression ignorée: $name"
            failed=1
            continue
        }
        if rm -f -- "$BACKUP_DIR/$name"; then
            log "Rétention: ancienne sauvegarde supprimée: $name"
        else
            log "AVERTISSEMENT: impossible de supprimer l'ancienne sauvegarde: $name"
            failed=1
        fi
    done
    return "$failed"
}

run_backup() {
    local force=$1 now last_success elapsed stamp dump_base final_path

    command -v flock >/dev/null 2>&1 || die "flock est introuvable."
    [[ -x /usr/bin/mysqldump ]] || die "/usr/bin/mysqldump est introuvable ou non exécutable."
    prepare_runtime

    exec 9>"$LOCK_FILE"
    if ! flock -n 9; then
        log "Sauvegarde ignorée: une autre sauvegarde est déjà en cours."
        return 0
    fi

    now="$(date +%s)"
    if [[ "$force" != 'yes' && -f "$STATE_FILE" ]]; then
        [[ ! -L "$STATE_FILE" ]] || die "Le fichier d'état ne doit pas être un lien symbolique."
        last_success="$(<"$STATE_FILE")"
        [[ "$last_success" =~ ^[0-9]+$ ]] || die "Le fichier d'état de sauvegarde est invalide."
        elapsed=$((now - last_success))
        if (( elapsed < BACKUP_INTERVAL_MINUTES * 60 )); then
            log "Sauvegarde ignorée: intervalle de ${BACKUP_INTERVAL_MINUTES} minute(s) pas encore écoulé."
            return 0
        fi
    fi

    create_mysql_defaults_file
    stamp="$(date '+%Y%m%d_%H%M%S')"
    DUMP_TMP="$(mktemp "$BACKUP_DIR/.${DB_NAME}_${stamp}_XXXXXX.part")"
    DUMP_ERROR="$(mktemp /tmp/metalstorm-mysqldump-error.XXXXXX)"
    chmod 600 "$DUMP_TMP" "$DUMP_ERROR"
    dump_base="${DUMP_TMP##*/}"
    dump_base="${dump_base#.}"
    dump_base="${dump_base%.part}.sql"
    final_path="$BACKUP_DIR/$dump_base"

    log "Démarrage de la sauvegarde de la base ${DB_NAME}."
    if ! /usr/bin/mysqldump \
        --defaults-extra-file="$MYSQL_CNF" \
        --default-character-set=utf8mb4 \
        --single-transaction \
        --quick \
        --routines \
        --events \
        --triggers \
        --hex-blob \
        --databases "$DB_NAME" > "$DUMP_TMP" 2> "$DUMP_ERROR"; then
        while IFS= read -r line; do
            log "mysqldump: $line"
        done < "$DUMP_ERROR"
        log "ÉCHEC: mysqldump a retourné un code d'erreur; le fichier temporaire sera supprimé."
        notify_discord "ECHEC sauvegarde ${DB_NAME} ($(date '+%Y-%m-%d %H:%M:%S%z')). Détails disponibles dans le journal local." || true
        return 1
    fi

    while IFS= read -r line; do
        log "mysqldump: $line"
    done < "$DUMP_ERROR"

    if [[ ! -s "$DUMP_TMP" ]] || ! tail -n 5 -- "$DUMP_TMP" | grep -Eq '^-- Dump completed on '; then
        log "ÉCHEC: dump vide ou marqueur de fin mysqldump absent; fichier temporaire supprimé."
        notify_discord "ECHEC sauvegarde ${DB_NAME} ($(date '+%Y-%m-%d %H:%M:%S%z')). Dump vide ou incomplet; détails dans le journal local." || true
        return 1
    fi

    chmod 600 -- "$DUMP_TMP"
    if ! ln -- "$DUMP_TMP" "$final_path"; then
        log "ÉCHEC: impossible de publier la sauvegarde sans écraser un fichier existant."
        return 1
    fi
    rm -f -- "$DUMP_TMP"
    DUMP_TMP=''

    if ! write_success_state "$(date +%s)"; then
        log "ÉCHEC: sauvegarde créée ($final_path), mais l'état de planification n'a pas pu être actualisé."
        return 1
    fi
    if prune_backups; then
        log "SUCCÈS: sauvegarde complète créée: $final_path (rétention: 5 fichiers maximum)."
        notify_discord "SUCCES sauvegarde ${DB_NAME}: ${dump_base} (5 sauvegardes maximum conservees)." || true
    else
        log "AVERTISSEMENT: sauvegarde créée, mais la rétention des anciennes sauvegardes n'a pas été appliquée complètement."
        notify_discord "SUCCES sauvegarde ${DB_NAME}: ${dump_base}. AVERTISSEMENT: echec partiel de la retention; consulter le journal local." || true
    fi
}

install_cron() {
    require_sio
    command -v crontab >/dev/null 2>&1 || die "crontab est introuvable. Installez et démarrez le paquet cron."
    prepare_runtime

    local current tmp quoted_script quoted_log
    current="$(get_user_crontab)" || return 1
    tmp="$(mktemp /tmp/metalstorm-crontab.XXXXXX)"
    chmod 600 "$tmp"
    printf '%s\n' "$current" | awk -v marker="$CRON_MARKER" 'index($0, marker) == 0' > "$tmp"
    printf -v quoted_script '%q' "$SCRIPT_PATH"
    printf -v quoted_log '%q' "$CRON_LOG"
    printf '* * * * * /bin/bash %s run >> %s 2>&1 %s\n' \
        "$quoted_script" "$quoted_log" "$CRON_MARKER" >> "$tmp"

    if ! crontab "$tmp"; then
        rm -f -- "$tmp"
        die "Échec de l'installation de la tâche Cron."
    fi
    rm -f -- "$tmp"
    printf 'Tâche Cron installée pour %s: vérification chaque minute; intervalle effectif=%s minute(s).\n' \
        "$(id -un)" "$BACKUP_INTERVAL_MINUTES"
}

show_status() {
    require_sio
    command -v crontab >/dev/null 2>&1 || die "crontab est introuvable."
    local current
    current="$(get_user_crontab)" || return 1
    if [[ "$current" == *"$CRON_MARKER"* ]]; then
        printf 'Tâche Cron MetalStorm présente pour %s:\n' "$(id -un)"
        printf '%s\n' "$current" | grep -F -- "$CRON_MARKER"
    else
        printf 'Aucune tâche Cron MetalStorm trouvée pour %s.\n' "$(id -un)"
    fi
}

main() {
    [[ $# -eq 1 ]] || { usage >&2; exit 2; }

    case "$1" in
        uninstall-cron)
            remove_cron_entry
            ;;
        status)
            show_status
            ;;
        backup|run|install-cron)
            load_config
            if [[ "$1" == 'install-cron' ]]; then
                install_cron
                return
            fi
            run_backup "$([[ "$1" == 'backup' ]] && printf yes || printf no)"
            ;;
        -h|--help|help)
            usage
            ;;
        *)
            usage >&2
            exit 2
            ;;
    esac
}

main "$@"
