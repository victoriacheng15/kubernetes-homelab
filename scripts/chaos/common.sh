# Each lab sources this helper. Run the numbered scripts directly.
# Shared lifecycle for the five homelab experiments.
set -euo pipefail

kube() {
    kubectl --kubeconfig="$HOME/.kube/k8s" --request-timeout=15s "$@"
}

check_workloads() {
    local workload
    for workload in "${workloads[@]}"; do
        kube -n apps rollout status "deployment/$workload" --timeout=90s --request-timeout=100s
    done
}

cleanup() {
    local result=$?
    trap - EXIT
    trap '' INT TERM
    echo "Removing $resource from apps"
    if ! kube -n apps delete "$resource" --ignore-not-found --timeout=60s --request-timeout=70s; then
        echo "Cleanup failed. Check $resource in apps before running another lab." >&2
        exit 1
    fi
    check_workloads
    exit "$result"
}

run_lab() {
    case "${1:---check}" in
        --check|--run) ;;
        *) echo "Usage: $0 [--check|--run]" >&2; return 2 ;;
    esac
    if (( $# > 1 )); then return 2; fi
    kube -n chaos-mesh rollout status deployment/chaos-controller-manager --timeout=10s
    kube -n chaos-mesh rollout status daemonset/chaos-daemon --timeout=10s
    check_workloads
    local pod
    pod=$(kube -n apps get pods -l "app.kubernetes.io/name=$source_app" \
        --field-selector 'spec.nodeName=k8s-app-01,status.phase=Running' \
        -o jsonpath='{.items[0].metadata.name}')
    kube -n apps wait --for=condition=Ready "pod/$pod" --timeout=10s
    preflight
    local manifest
    manifest=$(cat <<YAML
apiVersion: chaos-mesh.org/v1alpha1
kind: $kind
metadata:
  name: $name
  namespace: apps
spec:
  mode: one
  selector:
    pods:
      apps: [$pod]
$(fault_spec)
YAML
)
    echo "Target: apps/$pod"
    kube -n apps create --dry-run=server -f - <<< "$manifest"
    if [[ ${1:---check} == --check ]]; then
        echo "Validation only. Use --run to inject the fault."
        return
    fi

    observe_lab before "$pod"
    resource="${kind,,}.chaos-mesh.org/$name"
    # Only clean up an object this invocation successfully created.
    kube -n apps create -f - <<< "$manifest"
    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    kube -n apps wait --for=condition=AllInjected "$resource" --timeout=25s --request-timeout=35s
    echo "Fault injected."
    observe_lab during "$pod"
    if [[ $kind == PodChaos ]]; then
        kube -n apps wait --for=condition=Ready=false "pod/$pod" --timeout=45s --request-timeout=55s
        echo "Backend pod is unready. Waiting for recovery."
        kube -n apps wait --for=condition=AllRecovered "$resource" --timeout=150s --request-timeout=160s
    else
        local timeout=${recovery_timeout:-90}
        kube -n apps wait --for=condition=AllRecovered "$resource" --timeout="${timeout}s" --request-timeout="$((timeout + 10))s"
    fi
    observe_lab after "$pod"
}

observe_lab() {
    if [[ -z ${echo_probe_seconds:-} ]]; then
        return
    fi
    local phase=$1 pod_name=$2 sample=0 response failed=0 deadline=0
    local endpoint="/api/v1/namespaces/apps/pods/http:$pod_name:9898/proxy/echo"

    if [[ $phase == during ]]; then
        deadline=$((SECONDS + echo_probe_seconds))
    fi
    echo "Echo requests ($phase):"
    while (( deadline ? SECONDS < deadline : sample < 3 )); do
        sample=$((sample + 1))
        local TIMEFORMAT="  Request $sample: %3Rs"
        if time response=$(printf %s chaos-probe | kube --request-timeout=5s create --raw "$endpoint" -f -); then
            if [[ $response =~ ^[[:space:]]*\[ && $response == *'"chaos-probe'* ]]; then
                sleep 1
                continue
            fi
        fi
        echo "  Request $sample failed or did not return the backend echo." >&2
        failed=1
        sleep 1
    done
    [[ $phase == during || $failed == 0 ]]
}

preflight() { :; }
