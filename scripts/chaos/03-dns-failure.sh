#!/usr/bin/env bash
# Run from the repository root using ~/.kube/k8s.
#
#   ./scripts/chaos/03-dns-failure.sh --check   Validate with a server-side dry run (default).
#   ./scripts/chaos/03-dns-failure.sh --run     Inject two minutes of DNS failures and check recovery.
#
# --run prints echo probe results before, during, and after the DNS fault.
#
# Press Ctrl+C to request cleanup during a run.

source "$(dirname "$0")/common.sh"
kind=DNSChaos
name=lab-dns-failure
source_app=podinfo-frontend
workloads=(podinfo-frontend podinfo-backend)
echo_probe_seconds=120

preflight() {
    kube -n chaos-mesh rollout status deployment/chaos-dns-server --timeout=10s
}

fault_spec() {
    cat <<YAML
  action: error
  duration: ${echo_probe_seconds}s
  patterns:
    - podinfo-backend.apps.svc.cluster.local
YAML
}

run_lab "$@"
