#!/usr/bin/env bash
# Shared helpers for deploy.sh / destroy.sh
# Cluster access goes through SSM Run Command on the control plane (API server is private).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT/terraform"

log() { echo -e "\n>>> $*"; }

tf_out() { terraform -chdir="$TF_DIR" output -raw "$1" 2>/dev/null || true; }

# ssm_run <instance-id> <bash script>  -> prints remote stdout, returns non-zero on failure
ssm_run() {
  local instance="$1" script="$2" b64 cmd_id status i
  # base64 avoids any quoting issues inside the SSM JSON parameters
  b64="$(printf 'export HOME=/root PATH=$PATH:/snap/bin\nset -euo pipefail\n%s\n' "$script" | base64 | tr -d '\n')"

  if ! cmd_id="$(aws ssm send-command \
      --instance-ids "$instance" \
      --document-name AWS-RunShellScript \
      --timeout-seconds 600 \
      --parameters "commands=[\"echo $b64 | base64 -d | bash\"]" \
      --query Command.CommandId --output text 2>&1)" || [ -z "$cmd_id" ] || [[ "$cmd_id" == *rror* ]]; then
    echo "ERROR: aws ssm send-command failed: $cmd_id" >&2
    return 2
  fi

  # poll up to ~20 min
  for i in $(seq 1 240); do
    sleep 5
    if ! status="$(aws ssm get-command-invocation --command-id "$cmd_id" --instance-id "$instance" \
        --query Status --output text 2>&1)"; then
      # right after send-command the invocation may not exist yet
      [[ "$status" == *InvocationDoesNotExist* ]] && continue
      echo "ERROR: aws ssm get-command-invocation failed: $status" >&2
      return 2
    fi
    case "$status" in
      Pending|InProgress|Delayed) continue ;;
      *) break ;;
    esac
  done

  aws ssm get-command-invocation --command-id "$cmd_id" --instance-id "$instance" \
    --query StandardOutputContent --output text
  if [ "$status" != "Success" ]; then
    echo "Remote command status: $status" >&2
    aws ssm get-command-invocation --command-id "$cmd_id" --instance-id "$instance" \
      --query StandardErrorContent --output text >&2
    return 1
  fi
}

# Is the instance registered and online in SSM?
ssm_online() {
  local state
  state="$(aws ssm describe-instance-information \
    --filters "Key=InstanceIds,Values=$1" \
    --query "InstanceInformationList[0].PingStatus" --output text 2>/dev/null || true)"
  [ "$state" = "Online" ]
}
