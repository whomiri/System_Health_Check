# System Health Monitor

A production-ready Bash script for automated system health monitoring with multi-channel alerting.

## 🎯 Overview

Comprehensive health monitoring solution that checks critical system components and sends real-time alerts through multiple channels when issues are detected.

### Key Features

- 🔍 **Process Monitoring** - Tracks critical system services
- 💾 **Disk Space Monitoring** - Alerts on storage thresholds
- 🔐 **Permission Verification** - Validates security-critical file permissions
- 📊 **Multi-Channel Alerts** - Desktop notifications, Slack integration, and file logging
- 📝 **Historical Logging** - Timestamped records of all health checks
- 🔒 **Security-First** - Uses environment variables for sensitive credentials

## 📋 Prerequisites

### Required Tools
```bash
# Check if required commands are available
command -v pgrep >/dev/null 2>&1 || echo "Install procps"
command -v df >/dev/null 2>&1 || echo "Install coreutils"
command -v stat >/dev/null 2>&1 || echo "Install coreutils"
command -v curl >/dev/null 2>&1 || echo "Install curl"
command -v notify-send >/dev/null 2>&1 || echo "Install libnotify-bin"
```

### System Requirements
- Linux-based OS (Ubuntu, Debian, RHEL, CentOS)
- Bash 4.0 or higher
- Internet connectivity (for Slack notifications)

## 🚀 Quick Start

### 1. Clone the Repository
```bash
git clone https://github.com/yourusername/system-health-monitor.git
cd system-health-monitor
```

### 2. Configure Slack Webhook (Optional)
```bash
# Add to ~/.bashrc or ~/.bash_profile
export SLACK_WEBHOOK_URL="https://hooks.slack.com/services/YOUR/WEBHOOK/URL"
source ~/.bashrc
```

### 3. Make Script Executable
```bash
chmod +x health.sh
```

### 4. Run the Script
```bash
./health.sh
```

## ⚙️ Configuration

### Customizing Monitored Processes

Edit the `processes` array in the `check_processes()` function:
```bash
processes=("systemd" "NetworkManager" "bash" "nginx" "mysql" "redis")
```

### Adjusting Disk Space Threshold

Modify the threshold in `check_disk_space()` (default: 90%):
```bash
if [ "$num" -ge 90 ]; then  # Change 90 to your desired threshold
```

### Adding File Permission Checks

Update the `checks` array in `check_permissions()`:
```bash
checks=("/etc/passwd:644" "/etc/shadow:640" "/etc/ssh/sshd_config:600")
```

## 📊 Monitoring Capabilities

### Process Monitoring
Checks if critical system processes are running using `pgrep`:
- Returns success (0) if all processes are running
- Returns failure (1) if any process is down
- Alerts via all configured channels on failure

### Disk Space Monitoring
Monitors root filesystem usage:
- Threshold: 90% (configurable)
- Uses `df` command for accurate reporting
- Sends critical alerts when threshold exceeded

### Permission Verification
Validates file permissions against expected values:
- Critical files: `/etc/passwd`, `/etc/shadow`
- Detects permission changes that could indicate security issues
- Alerts on any mismatches

## 🔔 Notification Channels

### 1. Desktop Notifications
Real-time pop-up alerts using `notify-send`:
```bash
send_notification "Health Check Alert" "Message here"
```

### 2. Slack Integration
Posts alerts to configured Slack channel:
- Requires `SLACK_WEBHOOK_URL` environment variable
- Gracefully degrades if not configured
- Includes emoji indicators for visibility

### 3. Alert File Logging
Persistent record in `~/health_alerts.txt`:
```
[2024-12-08 14:30:45] ALERT: PROCESS - Critical processes down: nginx, mysql
[2024-12-08 14:35:12] ALERT: DISK - Disk usage at 92%
```

### 4. Complete Logging
Full execution logs in `~/health_check.log`:
- Timestamped entries
- Complete output of all checks
- Historical record for trend analysis

## 🔧 Advanced Usage

### Automated Monitoring with Cron

Run every 5 minutes:
```bash
# Add to crontab (crontab -e)
*/5 * * * * /path/to/health.sh
```

### Automated Monitoring with Systemd Timer

Create `/etc/systemd/system/health-check.service`:
```ini
[Unit]
Description=System Health Check
After=network.target

[Service]
Type=oneshot
ExecStart=/path/to/health.sh
User=yourusername

[Install]
WantedBy=multi-user.target
```

Create `/etc/systemd/system/health-check.timer`:
```ini
[Unit]
Description=Run health check every 5 minutes

[Timer]
OnBootSec=5min
OnUnitActiveSec=5min

[Install]
WantedBy=timers.target
```

Enable and start:
```bash
sudo systemctl daemon-reload
sudo systemctl enable --now health-check.timer
```

## 📖 How It Works

### Architecture
```
┌─────────────────┐
│   main()        │
│  Entry Point    │
└────────┬────────┘
         │
    ┌────┴────┬────────┬──────────┐
    │         │        │          │
┌───▼───┐ ┌──▼───┐ ┌──▼─────┐ ┌──▼────────┐
│Process│ │ Disk │ │  File  │ │  Alerting │
│ Check │ │ Check│ │  Perms │ │  System   │
└───┬───┘ └──┬───┘ └──┬─────┘ └──┬────────┘
    │        │        │           │
    └────────┴────────┴───────────┘
                  │
         ┌────────┴─────────┐
         │                  │
    ┌────▼─────┐      ┌────▼─────┐
    │  Logging │      │  Alerts  │
    │   File   │      │ (Slack,  │
    │          │      │ Desktop) │
    └──────────┘      └──────────┘
```

### Return Code Pattern

Each check function returns:
- `0` = All checks passed ✓
- `1` = One or more checks failed ✗

The `main()` function captures these codes and triggers alerts accordingly.

## 🔒 Security Best Practices

### Why Environment Variables?

Secrets (like Slack webhook URLs) are stored in environment variables, not in the script:

**❌ Bad:**
```bash
webhook_url="https://hooks.slack.com/services/SECRET"  # Exposed in script!
```

**✅ Good:**
```bash
webhook_url="${SLACK_WEBHOOK_URL}"  # Reads from environment
```

### Benefits:
- Script can be safely shared publicly
- Secrets don't end up in version control
- Easy credential rotation
- Different users can use their own webhooks

## 🐛 Troubleshooting

### Slack Notifications Not Working

1. **Check if environment variable is set:**
```bash
   echo $SLACK_WEBHOOK_URL
```

2. **Test webhook manually:**
```bash
   curl -X POST -H 'Content-type: application/json' \
   --data '{"text":"Test"}' "$SLACK_WEBHOOK_URL"
```

3. **Check network connectivity:**
```bash
   curl -I https://hooks.slack.com
```

### Desktop Notifications Not Appearing

- Ensure `libnotify-bin` is installed
- Check if running in a desktop environment (won't work over SSH)
- Verify `DISPLAY` variable is set: `echo $DISPLAY`

### Permission Denied Errors

- Script needs read access to monitored files
- `/etc/shadow` requires root or shadow group membership
- Consider running with appropriate permissions

## 📈 Future Enhancements

- [ ] Configuration file support (`health_check.conf`)
- [ ] Multiple disk partition monitoring
- [ ] Smart alerting (suppress duplicate alerts)
- [ ] Metrics export (Prometheus format)
- [ ] Web dashboard for visualization
- [ ] Email notification support
- [ ] Custom check plugins system
- [ ] Trend analysis and reporting

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

### Development Setup
```bash
git clone https://github.com/yourusername/system-health-monitor.git
cd system-health-monitor
./health.sh  # Test your changes
```

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

## 📊 Example Output
```bash
$ ./health.sh
=========================================
[2024-12-08 14:30:45] Running health check...
=========================================
systemd is running
NetworkManager is running
bash is running
docker.daemon is NOT running
prometheus is NOT running
istio is NOT running

OK / usage: 12%

Ok: /etc/passwd has correct permissions (644)
Ok: /etc/shadow has correct permissions (640)

✗ 1 check(s) FAILED - see details above
=======================================
```

---

**⭐ If you found this helpful, please star the repository!**
