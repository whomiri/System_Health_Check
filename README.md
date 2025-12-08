# System Health Monitor

![Bash](https://img.shields.io/badge/bash-%23121011.svg?style=for-the-badge&logo=gnu-bash&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-FCC624?style=for-the-badge&logo=linux&logoColor=black)
![License](https://img.shields.io/badge/license-MIT-blue.svg?style=for-the-badge)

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

Check if required commands are available:
```bash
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

### Architecture Overview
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

### Detailed Execution Flow
```mermaid
---
config:
  theme: neo-dark
  layout: elk
---
flowchart TB
    A(["Start script"]) --> B["Call main()"]
    B --> C@{ label: "Print separators and 'Running health check...'" }
    C --> D["Run check_processes"]
    D --> E["Set proc_status = $?"]
    E --> F["Run check_disk_space"]
    F --> G["Set disk_status = $?"]
    G --> H["Run check_permissions"]
    H --> I["Set perm_status = $?"]
    I --> J["total_failures = proc_status + disk_status + perm_status"]
    J --> K{"total_failures == 0?"}
    K -- Yes --> L@{ label: "Print '✓ All health checks PASSED'" }
    K -- No --> M@{ label: "Print '✗ N check(s) FAILED'" }
    L --> N["Check which alerts to send"]
    M --> N
    N --> O{"proc_status != 0?"}
    O -- Yes --> P@{ label: "Send desktop notification\\n'Processes down'" }
    P --> Q["Append PROCESS alert to\nhealth_alerts.txt"]
    Q --> R["Send Slack alert about\ncritical processes"]
    O -- No --> S["Skip process alerts"]
    R --> T{"disk_status != 0?"}
    S --> T
    T -- Yes --> U@{ label: "Send desktop notification\\n'Disk usage critical'" }
    U --> V["Append DISK alert with $usage\nto health_alerts.txt"]
    V --> W["Send Slack alert with\ncurrent disk usage"]
    T -- No --> X["Skip disk alerts"]
    W --> Y{"perm_status != 0?"}
    X --> Y
    Y -- Yes --> Z@{ label: "Send desktop notification\\n'File permissions incorrect'" }
    Z --> AA["Append PERMISSIONS alert\nto health_alerts.txt"]
    AA --> AB["Send Slack alert about\npermissions issue"]
    Y -- No --> AC["Skip permission alerts"]
    AB --> AD["main output is piped\nthrough tee -a $LOGFILE"]
    AC --> AD
    AD --> AE(["End script"])

    C@{ shape: rect}
    L@{ shape: rect}
    M@{ shape: rect}
    P@{ shape: rect}
    U@{ shape: rect}
    Z@{ shape: rect}
```

### Return Code Pattern

Each check function returns:

- `0` = All checks passed ✓
- `1` = One or more checks failed ✗

The `main()` function captures these codes and triggers alerts accordingly.

### Code Flow Example
```bash
# 1. Run check
check_processes
proc_status=$?  # Capture return code (0 or 1)

# 2. Evaluate status
if [ $proc_status -ne 0 ]; then
    # 3. Trigger multi-channel alerts
    send_notification "..." "..."
    send_alert "..." "..."
    send_slack_alert "..."
fi
```

## 🔒 Security Best Practices

### Why Environment Variables?

Secrets (like Slack webhook URLs) are stored in environment variables, not in the script.

**❌ Bad Practice:**
```bash
webhook_url="https://hooks.slack.com/services/SECRET"  # Exposed in script!
```

**✅ Good Practice:**
```bash
webhook_url="${SLACK_WEBHOOK_URL}"  # Reads from environment
```

### Benefits

- Script can be safely shared publicly
- Secrets don't end up in version control
- Easy credential rotation
- Different users can use their own webhooks

## 🐛 Troubleshooting

### Slack Notifications Not Working

**1. Check if environment variable is set:**
```bash
echo $SLACK_WEBHOOK_URL
```

**2. Test webhook manually:**
```bash
curl -X POST -H 'Content-type: application/json' \
--data '{"text":"Test"}' "$SLACK_WEBHOOK_URL"
```

**3. Check network connectivity:**
```bash
curl -I https://hooks.slack.com
```

**4. Verify Slack app is active:**

- Go to your Slack workspace settings
- Check if the webhook is still valid
- Regenerate if necessary

### Desktop Notifications Not Appearing

- Ensure `libnotify-bin` is installed: `sudo apt install libnotify-bin`
- Check if running in a desktop environment (won't work over SSH)
- Verify `DISPLAY` variable is set: `echo $DISPLAY`
- Test manually: `notify-send "Test" "Message"`

### Permission Denied Errors

- Script needs read access to monitored files
- `/etc/shadow` requires root or shadow group membership
- Consider running with appropriate permissions or adjusting monitored files

### Script Runs But No Alerts

**Check if failures are being detected:**
```bash
# Temporarily lower thresholds to trigger alerts
# In check_disk_space(), change:
if [ "$num" -ge 10 ]; then  # Was 90
```

Run script and verify alerts appear.

## 📈 Future Enhancements

- [ ] Configuration file support (`health_check.conf`)
- [ ] Multiple disk partition monitoring
- [ ] Smart alerting (suppress duplicate alerts)
- [ ] Alert aggregation (summary reports)
- [ ] Metrics export (Prometheus format)
- [ ] Web dashboard for visualization
- [ ] Email notification support
- [ ] Custom check plugins system
- [ ] Trend analysis and reporting
- [ ] Integration with monitoring platforms (Datadog, New Relic)

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

### Development Setup
```bash
git clone https://github.com/yourusername/system-health-monitor.git
cd system-health-monitor
chmod +x health.sh
./health.sh  # Test your changes
```

### Contribution Guidelines

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 👨‍💻 Author

**Ibrahim Cisse**

- Technical Support Engineer transitioning to SRE/DevOps
- Preparing for CKA (Certified Kubernetes Administrator) certification
- Building practical automation tools for real-world problems
- GitHub: [@yourusername](https://github.com/yourusername)
- LinkedIn: [Your LinkedIn](https://linkedin.com/in/yourprofile)

## 🙏 Acknowledgments

- Built as part of Linux/SRE learning journey
- Inspired by real-world production monitoring needs
- Thanks to the open-source community for tools and inspiration
- Special thanks to mentors and peers for guidance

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

## 📸 Screenshots

### Desktop Notification
![Desktop Notification](screenshots/desktop-notification.png)

### Slack Alert
![Slack Alert](screenshots/slack-alert.png)

### Log Output
![Log Output](screenshots/log-output.png)

---

## 🌟 Star History

[![Star History Chart](https://api.star-history.com/svg?repos=yourusername/system-health-monitor&type=Date)](https://star-history.com/#yourusername/system-health-monitor&Date)

---

**⭐ If you found this helpful, please star the repository!**

**💬 Questions or suggestions? Open an issue!**

**🔗 Share this project with others who might benefit from it!**
