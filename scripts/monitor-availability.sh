
#!/usr/bin/env bash

# QuickTill production availability monitor
# Repeatedly checks the frontend and backend during deployment.

set -u

FRONTEND_URL="https://app-quicktill-web-ioprww.azurewebsites.net/"
BACKEND_URL="https://app-quicktill-ioprww.azurewebsites.net/health"

INTERVAL=2
LOG_FILE="deployment-monitor.log"

total=0
successful=0
failed=0

echo "QuickTill Availability Monitor"
echo "Started: $(date)"
echo "Frontend: $FRONTEND_URL"
echo "Backend:  $BACKEND_URL"
echo "Interval: ${INTERVAL}s"
echo "-----------------------------------"

echo "timestamp,service,http_status,result" > "$LOG_FILE"

monitor() {
    local service="$1"
    local url="$2"
    local status

    status=$(curl -sS -o /dev/null \
        --max-time 5 \
        -w "%{http_code}" "$url" 2>/dev/null) || status="000"

    total=$((total + 1))

    if [[ "$status" == "200" ]]; then
        successful=$((successful + 1))
        result="SUCCESS"
    else
        failed=$((failed + 1))
        result="FAILED"
    fi

    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    echo "$timestamp | $service | HTTP $status | $result"
    echo "$timestamp,$service,$status,$result" >> "$LOG_FILE"
}

cleanup() {
    echo
    echo "-----------------------------------"
    echo "Monitoring stopped."
    echo "Total requests: $total"
    echo "Successful:     $successful"
    echo "Failed:         $failed"

    if (( total > 0 )); then
        percentage=$((successful * 100 / total))
        echo "Success rate:   ${percentage}%"
    fi

    echo "Evidence log: $LOG_FILE"
    exit 0
}

trap cleanup INT TERM

while true; do
    monitor "Frontend" "$FRONTEND_URL"
    monitor "Backend" "$BACKEND_URL"
    sleep "$INTERVAL"
done
