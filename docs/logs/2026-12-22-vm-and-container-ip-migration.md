# 2026-12-22: VM and Container IP Migration

## Overview

Moved the Kubernetes VMs and utility containers to the static address ranges in ADR 008. Updated OpenTofu address allocation and migrated cluster networking, DNS, gateway routes, and workstation access to the new addresses.

## Target Scope

* **Kubernetes VMs:** `k8s-cp-01`, `k8s-telemetry-01`, `k8s-app-01`
* **Utility Containers:** `ansible`, `pihole`, `nginx`, `storage`
* **Infrastructure & Services:** OpenTofu, k3s, Cilium, Pi-hole DNS, Nginx, Ansible inventory

## Key Changes

* Moved the control plane, telemetry worker, and app worker to `<SUBNET>.10`, `.11`, and `.12` respectively.
* Moved Ansible, Pi-hole, Nginx, and storage to `<SUBNET>.30`, `.31`, `.32`, and `.33` respectively, moving storage first to free Pi-hole's target address.
* Added configurable subnet, gateway, starting-host, and offset settings to OpenTofu for production and sandbox address allocation.
* Updated the workstation's Pi-hole DNS setting, Pi-hole's wildcard gateway record, Ansible inventory, Nginx upstreams, and the workstation kubeconfig.
* Added the new control-plane IP to the k3s API certificate, updated both worker connections and Cilium's API endpoint, and backed up the k3s SQLite datastore and server token before moving the control plane.

## Incidents & Root Cause Analysis

### 1. OpenTofu Lost Contact During the App VM Update

* **Symptom:** The app VM update reported a broken pipe while waiting for the Proxmox shutdown task. The VM was stopped, but its Proxmox cloud-init configuration already contained the new address.
* **Root Cause:** The connection failed while OpenTofu was waiting for the shutdown task; the reason for the broken pipe was not established.
* **Resolution:** Started the VM, confirmed it joined Kubernetes at `.12`, and applied the output-only update to record the address in OpenTofu state.

### 2. Cilium Retained an Old Node Address

* **Symptom:** After the telemetry VM moved to `.11`, its Kubernetes node record showed the new address while its CiliumNode record still showed `.121`. Hubble Relay could not reach cluster DNS and entered `CrashLoopBackOff`.
* **Root Cause:** Cilium's telemetry node record retained the old address after the VM's IP changed, leaving a mismatch with the Kubernetes node record.
* **Resolution:** Restarted the Cilium agent on the telemetry node. Its CiliumNode record refreshed to `.11`, and Hubble Relay recovered. The control-plane Cilium agent was also restarted after its move to refresh its node record to `.10`.

## Verification

??? note "Kubernetes nodes after the address moves (`kubectl get nodes -o wide`)"
    ```text
    NAME               STATUS   INTERNAL-IP
    k8s-cp-01          Ready    <SUBNET>.10
    k8s-telemetry-01   Ready    <SUBNET>.11
    k8s-app-01         Ready    <SUBNET>.12
    ```

??? note "Cilium and Hubble status (`cilium status`)"
    ```text
    Cilium:       OK
    Operator:     OK
    Hubble Relay: OK
    ```

??? note "OpenTofu infrastructure plan (`tofu -chdir=infra plan`)"
    ```text
    No changes. Your infrastructure matches the configuration.
    ```
