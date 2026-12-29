#!/usr/bin/env bash
# Run from the repository root using ~/.kube/k8s.
#
#   ./scripts/chaos/04-cpu-stress.sh --check   Validate with a server-side dry run (default).
#   ./scripts/chaos/04-cpu-stress.sh --run     Inject CPU stress for two minutes and check recovery.
#
# Press Ctrl+C to request cleanup during a run.

source "$(dirname "$0")/common.sh"
kind=StressChaos
name=lab-cpu-stress
source_app=juice-shop
workloads=(juice-shop)
recovery_timeout=150

fault_spec() {
    cat <<'YAML'
  duration: 2m
  containerNames: [juice-shop]
  stressors:
    cpu:
      workers: 1
      load: 100
YAML
}

run_lab "$@"
