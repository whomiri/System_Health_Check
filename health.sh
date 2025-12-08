#!/bin/bash
LOGFILE="$HOME/health_check.log"
ALERTFILE="$HOME/health_alerts.txt"

log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

send_notification() {
    local title="$1"
    local message="$2"
    notify-send "$title" "$message" --urgency=critical
}

send_alert() {
    local alert_type="$1"
    local message="$2"
    log_message "ALERT: $alert_type - $message" >> "$ALERTFILE"
}

send_slack_alert() {
    local message="$1"
    local webhook_url="${SLACK_WEBHOOK_URL}"  # Read from environment variable
    
    # Check if webhook URL is set
    if [ -z "$webhook_url" ]; then
        echo "WARNING: SLACK_WEBHOOK_URL not set, skipping Slack notification" >&2
        return 1
    fi
    
    curl -X POST -H 'Content-type: application/json' \
    --data "{\"text\":\"🚨 Health Check Alert: $message\"}" \
    "$webhook_url" 2>/dev/null
}

check_processes(){
    local status=0 
    processes=("systemd" "NetworkManager" "bash" "docker.daemon" "prometheus" "istio")

    for proc in "${processes[@]}"; do
        if pgrep "$proc" > /dev/null; then 
            echo "$proc is running" 
        else 
            echo "$proc is NOT running"
            status=1
        fi 
    done
    return $status
}

check_disk_space(){
    usage=$(df -h / |awk 'NR==2 {print $5}')
    num=${usage%\%}

    if [ "$num" -ge 90 ]; then
        echo "CRITICAL / usage: $usage"
        return 1 
    else 
        echo "OK / usage: $usage"
        return 0
    fi
}

check_permissions(){
    local status=0 
    checks=("/etc/passwd:644" "/etc/shadow:640")
    for item in "${checks[@]}"; do
        filepath="${item%%:*}"
        expected="${item##*:}"
        perms=$(stat -c '%a' "$filepath")
        
        if [ "$perms" -eq "$expected" ]; then        
            echo "Ok: $filepath has correct permissions ($expected)"
        else     
            echo "Warning: $filepath has permissions $perms, should be $expected" 
            status=1 
        fi
    done 

    return $status
}

main(){
    echo "========================================="
    echo log_message "Running health check..." 
    echo "========================================="
    
    check_processes
    proc_status=$?
    echo ""
    
    check_disk_space
    disk_status=$?
    echo ""

    check_permissions
    perm_status=$?
    echo ""
    
    # Overall status summary
    total_failures=$((proc_status + disk_status + perm_status))
    
    if [ $total_failures -eq 0 ]; then
        echo "✓ All health checks PASSED"
    else
        echo "✗ $total_failures check(s) FAILED - see details above"
    fi
    
    echo "======================================="
    echo ""
    
    # Send notifications and log alerts for failures
    if [ $proc_status -ne 0 ]; then
        send_notification "Health Check Alert" "Some critical processes are not running!"
        send_alert "PROCESS" "Critical processes down: docker.daemon, prometheus, istio"
        send_slack_alert "Critical processes are NOT running: docker.daemon, prometheus, istio"
    fi

    if [ $disk_status -ne 0 ]; then
        send_notification "Health Check Alert" "Disk usage is critical (>=90%)!"
        send_alert "DISK" "Disk usage at $usage"
        send_slack_alert "Disk usage is CRITICAL: $usage"
    fi

    if [ $perm_status -ne 0 ]; then
        send_notification "Health Check Alert" "File permissions are incorrect!"
        send_alert "PERMISSIONS" "File permission mismatch detected"
        send_slack_alert "File permissions are INCORRECT - security issue detected"
    fi
}

# Call main and pipe its output to tee
main | tee -a "$LOGFILE"