#!/usr/bin/env bash
# Run from the repository root using ~/.kube/k8s.
#
#   ./scripts/chaos/01-pod-loss.sh --check   Validate with a server-side dry run (default).
#   ./scripts/chaos/01-pod-loss.sh --run     Make one backend pod unavailable for two minutes.
#
# Press Ctrl+C to request cleanup during a run.

# Run once at each desired replica count under the same external load.
source "$(dirname "$0")/common.sh"
kind=PodChaos
name=lab-pod-loss
source_app=podinfo-backend
workloads=(podinfo-frontend podinfo-backend)

preflight() {
    local replicas
    replicas=$(kube -n apps get deployment podinfo-backend -o jsonpath='{.spec.replicas}')
    echo "Backend replicas: $replicas. One backend pod will be made unavailable for up to two minutes."
}

fault_spec() {
    cat <<'YAML'
  action: pod-failure
  duration: 2m
YAML
}

run_lab "$@"
