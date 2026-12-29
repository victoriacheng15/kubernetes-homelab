#!/usr/bin/env bash
# Run from the repository root using ~/.kube/k8s.
#
#   ./scripts/chaos/02-downstream-latency.sh --check   Validate with a server-side dry run (default).
#   ./scripts/chaos/02-downstream-latency.sh --run     Inject two minutes of latency and check recovery.
#
# --run prints echo request timings before and after the delay, with continuous probes during it.
#
# Press Ctrl+C to request cleanup during a run.

source "$(dirname "$0")/common.sh"
kind=NetworkChaos
name=lab-downstream-latency
source_app=podinfo-frontend
workloads=(podinfo-frontend podinfo-backend)
echo_probe_seconds=120

fault_spec() {
    cat <<YAML
  action: delay
  duration: ${echo_probe_seconds}s
  delay:
    latency: 500ms
  direction: to
  target:
    mode: all
    selector:
      namespaces: [apps]
      labelSelectors:
        app.kubernetes.io/name: podinfo-backend
YAML
}

run_lab "$@"
