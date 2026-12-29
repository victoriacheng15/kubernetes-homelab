#!/usr/bin/env bash
# Run from the repository root using ~/.kube/k8s.
#
#   ./scripts/chaos/05-cross-host-partition.sh --check   Validate with a server-side dry run (default).
#   ./scripts/chaos/05-cross-host-partition.sh --run     Partition the selected path for two minutes and check recovery.
#
# Press Ctrl+C to request cleanup during a run.

# Limit the partition to one frontend pod and the remote collector.
source "$(dirname "$0")/common.sh"
kind=NetworkChaos
name=lab-cross-host-partition
source_app=podinfo-frontend
workloads=(podinfo-frontend)
recovery_timeout=150

preflight() {
    kube -n chaos-mesh wait --for=condition=Ready pod \
        -l 'app.kubernetes.io/component=chaos-daemon' \
        --field-selector 'spec.nodeName=k8s-telemetry-01' --timeout=10s
    kube -n telemetry rollout status deployment/otel-collector --timeout=10s
    collector=$(kube -n telemetry get pods -l app.kubernetes.io/name=otel-collector \
        --field-selector 'spec.nodeName=k8s-telemetry-01,status.phase=Running' \
        -o jsonpath='{.items[0].metadata.name}')
    kube -n telemetry wait --for=condition=Ready "pod/$collector" --timeout=10s
}

fault_spec() {
    cat <<YAML
  action: partition
  duration: 2m
  direction: to
  target:
    mode: all
    selector:
      pods:
        telemetry: [$collector]
YAML
}

run_lab "$@"
