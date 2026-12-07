#!/usr/bin/env bash
# Deploy or update ProxCenter (idempotent):  scripts/deploy.sh [-e var=value ...]
. "$(dirname "$0")/lib.sh"
cd "$PROJECT_DIR/ansible"; mkdir -p "$PROJECT_DIR/logs"
LOG="$PROJECT_DIR/logs/deploy-$(date +%Y%m%d-%H%M%S).log"
info "Deploying ProxCenter (log: $LOG)"
ANSIBLE_LOG_PATH="$LOG" ansible-playbook deploy-proxcenter.yml "$@"
