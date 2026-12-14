#!/bin/bash
set -uo pipefail

LOGFILE="${HEALTH_LOGFILE:-$HOME/health_check.log}"
ALERTFILE="${HEALTH_ALERTFILE:-$HOME/health_alerts.txt}"
DISK_THRESHOLD="${DISK_THRESHOLD:-90}"
DRY_RUN=false
SEND_ALERTS=true

PROCESSES=("systemd" "NetworkManager" "bash")
FILE_CHECKS=("/etc/passwd:644" "/etc/shadow:640")

usage() {
    echo "Kullanım: $0 [--threshold YUZDE] [--dry-run] [--no-alerts]"
    echo "  --threshold YUZDE  '/' disk kullanım alarm eşiği (varsayılan: 90)"
    echo "  --dry-run          Bildirim göndermeden sadece kontrol ve özet üretir"
    echo "  --no-alerts        Harici/masaüstü uyarı gönderimini kapatır"
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --threshold)
            DISK_THRESHOLD="${2:-}"
            if [[ ! "$DISK_THRESHOLD" =~ ^[0-9]+$ || "$DISK_THRESHOLD" -lt 1 || "$DISK_THRESHOLD" -gt 100 ]]; then
                echo "[!] Geçersiz disk eşiği: $DISK_THRESHOLD"
                exit 1
            fi
            shift 2
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --no-alerts)
            SEND_ALERTS=false
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "[!] Bilinmeyen parametre: $1"
            usage
            ;;
    esac
done

log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

record_alert() {
    local alert_type="$1"
    local message="$2"
    local line
    line="$(log_message "ALERT [$alert_type]: $message")"

    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY-RUN] Alert kaydı: $line"
        return 0
    fi

    echo "$line" >> "$ALERTFILE"
}

send_desktop_notification() {
    local title="$1"
    local message="$2"

    [[ "$SEND_ALERTS" == false || "$DRY_RUN" == true ]] && return 0

    if command -v notify-send >/dev/null 2>&1 && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
        notify-send "$title" "$message" --urgency=critical 2>/dev/null || true
    fi
}

send_slack_alert() {
    local message="$1"
    local webhook_url="${SLACK_WEBHOOK_URL:-}"

    [[ "$SEND_ALERTS" == false || "$DRY_RUN" == true ]] && return 0

    if [[ -z "$webhook_url" ]]; then
        log_message "WARNING: SLACK_WEBHOOK_URL tanımlı değil, Slack bildirimi atlandı." >&2
        return 1
    fi

    if ! command -v curl >/dev/null 2>&1; then
        log_message "WARNING: 'curl' bulunamadı, Slack bildirimi gönderilemedi." >&2
        return 1
    fi

    curl -fsS -X POST -H 'Content-type: application/json' \
        --data "{\"text\":\"🚨 Health Check Alert: $message\"}" \
        "$webhook_url" >/dev/null || log_message "WARNING: Slack webhook isteği başarısız oldu." >&2
}

FAILED_PROCESSES=()
DISK_USAGE=""
PERMISSION_ISSUES=()

check_processes() {
    local status=0
    FAILED_PROCESSES=()

    for proc in "${PROCESSES[@]}"; do
        if pgrep -x "$proc" >/dev/null 2>&1 || pgrep -f "$proc" >/dev/null 2>&1; then
            echo "[OK] Süreç çalışıyor: $proc"
        else
            echo "[FAIL] Süreç çalışmıyor: $proc"
            FAILED_PROCESSES+=("$proc")
            status=1
        fi
    done

    return "$status"
}

check_disk_space() {
    local raw_usage num

    if ! raw_usage="$(df -P / 2>/dev/null | awk 'NR==2 {print $5}')"; then
        echo "[FAIL] '/' disk kullanımı okunamadı."
        return 1
    fi

    num="${raw_usage%%%}"
    DISK_USAGE="$raw_usage"

    if [[ ! "$num" =~ ^[0-9]+$ ]]; then
        echo "[FAIL] Geçersiz disk kullanım değeri: $raw_usage"
        return 1
    fi

    if [[ "$num" -ge "$DISK_THRESHOLD" ]]; then
        echo "[FAIL] Kritik '/' disk kullanımı: $DISK_USAGE (Eşik: ${DISK_THRESHOLD}%)"
        return 1
    fi

    echo "[OK] '/' disk kullanımı normal: $DISK_USAGE (Eşik: ${DISK_THRESHOLD}%)"
    return 0
}

check_permissions() {
    local status=0
    local filepath expected actual
    PERMISSION_ISSUES=()

    for item in "${FILE_CHECKS[@]}"; do
        filepath="${item%%:*}"
        expected="${item##*:}"

        if [[ ! -e "$filepath" ]]; then
            echo "[WARN] Dosya bulunamadı: $filepath"
            continue
        fi

        actual="$(stat -c '%a' "$filepath" 2>/dev/null || echo "")"
        if [[ "$actual" == "$expected" ]]; then
            echo "[OK] İzin doğru ($expected): $filepath"
        else
            echo "[FAIL] İzin uyuşmazlığı ($filepath): mevcut=${actual:-bilinmiyor}, beklenen=${expected}"
            PERMISSION_ISSUES+=("${filepath} (mevcut:${actual:-?}, beklenen:${expected})")
            status=1
        fi
    done

    return "$status"
}

check_memory_and_load() {
    local load1 load5 load15 mem_total mem_avail mem_used_pct

    read -r load1 load5 load15 _ < /proc/loadavg
    echo "[INFO] Load average (1m / 5m / 15m): $load1 / $load5 / $load15"

    if command -v free >/dev/null 2>&1; then
        read -r mem_total mem_avail < <(free -m | awk '/^Mem:/ {print $2, $7}')
        if [[ -n "${mem_total:-}" && "$mem_total" -gt 0 && -n "${mem_avail:-}" ]]; then
            mem_used_pct=$(( (mem_total - mem_avail) * 100 / mem_total ))
            echo "[INFO] Bellek kullanımı (kullanılabilir bazlı): %${mem_used_pct} (${mem_avail}MB / ${mem_total}MB boşta)"
        fi
    fi
}

main() {
    local proc_status=0 disk_status=0 perm_status=0 failures=0
    local proc_list perm_list

    echo "========================================="
    log_message "Sistem sağlık kontrolü başlatıldı..."
    echo "========================================="

    check_processes || proc_status=$?
    echo ""

    check_disk_space || disk_status=$?
    echo ""

    check_permissions || perm_status=$?
    echo ""

    check_memory_and_load
    echo ""

    for st in "$proc_status" "$disk_status" "$perm_status"; do
        [[ "$st" -ne 0 ]] && failures=$((failures + 1))
    done

    if [[ "$failures" -eq 0 ]]; then
        echo "✓ Tüm temel sağlık kontrolleri başarılı."
    else
        echo "✗ $failures kontrol alanında hata/uyarı tespit edildi."
    fi
    echo "========================================="
    echo ""

    if [[ "$proc_status" -ne 0 ]]; then
        proc_list="$(IFS=', '; echo "${FAILED_PROCESSES[*]}")"
        send_desktop_notification "Health Check Alert" "Çalışmayan süreçler: $proc_list"
        record_alert "PROCESS" "Çalışmayan süreçler: $proc_list"
        send_slack_alert "Çalışmayan süreçler tespit edildi: $proc_list"
    fi

    if [[ "$disk_status" -ne 0 ]]; then
        send_desktop_notification "Health Check Alert" "'/' disk kullanımı kritik: $DISK_USAGE"
        record_alert "DISK" "'/' disk kullanımı kritik seviyede: $DISK_USAGE (Eşik: ${DISK_THRESHOLD}%)"
        send_slack_alert "'/' disk kullanımı kritik seviyede: $DISK_USAGE (Eşik: ${DISK_THRESHOLD}%)"
    fi

    if [[ "$perm_status" -ne 0 ]]; then
        perm_list="$(IFS='; '; echo "${PERMISSION_ISSUES[*]}")"
        send_desktop_notification "Health Check Alert" "Dosya izin hatası: $perm_list"
        record_alert "PERMISSIONS" "Dosya izin uyuşmazlığı: $perm_list"
        send_slack_alert "Dosya izin uyuşmazlığı tespit edildi: $perm_list"
    fi
}

if [[ "$DRY_RUN" == true ]]; then
    main
else
    main | tee -a "$LOGFILE"
fi
