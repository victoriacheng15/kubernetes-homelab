# 2026-12-22: Proxmox Host IP Migration

## Overview

Reorganized the Raspberry Pi and Proxmox management addresses to match the hardware address ranges in ADR 008. Preserved the existing two-node cluster while resolving Tailscale forwarding, Corosync link, and Proxmox membership address issues.

## Target Scope

* **Physical Hosts:** `pve-01`, `pve-02`, `rpi-01`
* **Cluster Services:** Corosync, Proxmox cluster filesystem (`pmxcfs`), Chrony, QDevice
* **Infrastructure & Tooling:** Tailscale subnet routing, `infra/terraform.tfvars`

## Key Changes

* Moved `rpi-01` to `<SUBNET>.60`, `pve-02` from `.51` to `.52`, and `pve-01` from `.50` to the vacated `.51`.
* Detached the QDevice during the address changes and updated Corosync link addresses and host network configurations.
* Updated Chrony on both Proxmox hosts to use `rpi-01` at `.60`; checked that the local OpenTofu endpoint already points to `pve-01` at `.51`.
* Documented persistent IPv4 forwarding in the local Tailscale notes.

## Incidents & Root Cause Analysis

### 1. Proxmox Access Timed Out Through the Tailscale Subnet Router

* **Symptom:** The laptop could SSH to `rpi-01`, and the Pi could reach Proxmox, but the laptop's connection to the Proxmox web interface timed out after the Pi's address change.
* **Root Cause:** The laptop accepted and selected the Pi's advertised home subnet route, even while on the home LAN, but IPv4 forwarding on the Pi was disabled. Why forwarding became disabled was not established.
* **Resolution:** Enabled IPv4 forwarding on the Pi, restoring the routed connection. Documented how to make forwarding persistent for the subnet route and exit node.

### 2. Corosync Retained Old Link Addresses

* **Symptom:** After each Corosync configuration update, the running link continued to use the old address. Restarting the first node temporarily left the two-node cluster without quorum; during the first move, the other node rejected packets from the new address.
* **Root Cause:** Publishing the updated configuration did not switch the running links to the new addresses. With the QDevice detached, both nodes were required for quorum.
* **Resolution:** Temporarily assigned both old and new addresses to the moving node, restarted Corosync on each node in turn, and confirmed both nodes rejoined and quorum returned. Updated and applied the persistent bridge configuration afterward.

### 3. Proxmox Membership Retained Old Host Addresses

* **Symptom:** After `pve-02` moved, its direct web interface worked, but a shell opened through `pve-01` still attempted SSH to `.51`. `/etc/pve/.members` listed the old address; the same stale record appeared for `pve-01` after its move.
* **Root Cause:** The generated cluster membership record had not refreshed the affected node's address after its IP changed.
* **Resolution:** Confirmed each affected node's hostname resolved to its new address, then restarted `pve-cluster` on that node to refresh the record. Membership briefly dropped before the nodes rejoined and quorum recovered.

## Verification

??? note "Cluster membership after the host moves (`pvecm status`)"
    ```text
    Config Version:   6
    Nodes:            2
    Quorate:          Yes

    Membership information
        Nodeid      Votes Name
    0x00000001          1 <SUBNET>.51
    0x00000002          1 <SUBNET>.52
    ```

??? note "Chrony source on both Proxmox hosts (`chronyc sources -v`)"
    ```text
    MS Name/IP address         Stratum Poll Reach
    ^* <SUBNET>.60                   2   6    17
    ```

??? note "OpenTofu infrastructure plan (`tofu -chdir=infra plan`)"
    ```text
    No changes. Your infrastructure matches the configuration.
    ```
