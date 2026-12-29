# Kubernetes Homelab Documentation

I built this homelab to practice running Kubernetes on my own hardware, from automating setup to monitoring services and testing recovery.

I built and operate this homelab across two Proxmox hosts. I automated infrastructure provisioning with OpenTofu, a fork of Terraform, and configured the machines with Ansible. I organized deployments into three Argo CD sync waves and verified that all three tiers reconciled on the live cluster. Read the [GitOps design decision](docs/adr/010-gitops-sync-wave-tiering.md) or browse the [engineering logs](docs/logs/README.md).

For the narrative story behind the architectural choices and operational lessons, read [The Platform Journey](docs/journey.md).

---

## Why This Exists

This homelab grew out of [observability-hub](https://github.com/victoriacheng15/observability-hub), where I experimented on a single machine. Moving to two physical hosts gave me room to explore what changes when services run across multiple machines.

- **Run across two Proxmox nodes.** If one node goes offline, the other node and the Raspberry Pi still have the two votes needed to manage the cluster.
- **Make rebuilds repeatable.** OpenTofu creates the VMs, Ansible configures them, and Argo CD deploys software from Git.
- **Protect the control plane.** Applications run on worker nodes so the control-plane node can focus on managing the Kubernetes cluster.
- **Give devices predictable IPs.** VMs, containers, Proxmox hosts, and the Raspberry Pi use fixed IPs from dedicated ranges.
- **Connect pods across hosts.** Cilium connects Kubernetes pods across hosts. Pods use a different IP range from devices on the home network.
- **Apply changes from Git.** Argo CD deploys changes in three waves.

---

## Platform Architecture Layers

![Platform Architecture Layers](docs/assets/platform-layers.png)

The core deployment uses three Kubernetes VMs and one Ansible controller container. The [cluster bootstrap instructions](docs/provisioning.md#cluster-bootstrap-pipeline-bootstrapyml) cover this setup.

---

## Hardware

![Physical Topology](docs/assets/physical-topology.png)

| | Device | Node Name | Arch | RAM | Role |
| :---: | :--- | :--- | :--- | :--- | :--- |
| <img src="docs/assets/logos/proxmox.svg" alt="Proxmox" width="32"> | Mini PC | `pve-01` | x86_64 | 32 GB | Proxmox host (`k8s-cp-01`, `k8s-telemetry-01`) |
| <img src="docs/assets/logos/proxmox.svg" alt="Proxmox" width="32"> | Laptop | `pve-02` | x86_64 | 8 GB | Proxmox host (`k8s-app-01` worker) |
| <img src="docs/assets/logos/raspberrypi.svg" alt="Raspberry Pi" width="32"> | Raspberry Pi 3B | `rpi-01` | ARM64 | 1 GB | Corosync QDevice, Chrony NTP, and SSH Jumpbox |

---

## K8s Architecture Topology

![Kubernetes Homelab Architecture](docs/assets/architecture.png)

---

## Tech Stack

### Infrastructure & Gateway

| | Name | Description |
| :---: | :--- | :--- |
| <img src="docs/assets/logos/opentofu.svg" alt="OpenTofu" width="32"> | [OpenTofu](https://opentofu.org/) | Declarative virtual machine and LXC infrastructure provisioning via Proxmox API |
| <img src="docs/assets/logos/ansible.svg" alt="Ansible" width="32"> | [Ansible](https://www.ansible.com/) | Agentless OS baseline hardening, kernel tuning, and utility container automation |
| <img src="docs/assets/logos/nginx.svg" alt="Nginx" width="32"> | [Nginx](https://nginx.org/) | Optional HTTPS reverse proxy for homelab dashboards |
| <img src="docs/assets/logos/pihole.svg" alt="Pi-hole" width="32"> | [Pi-hole](https://pi-hole.net/) | Optional DNS sinkhole and wildcard resolver for `*.homelab.local` |

### Cluster Core & Networking

| | Name | Description |
| :---: | :--- | :--- |
| <img src="docs/assets/logos/kubernetes.svg" alt="Kubernetes" width="32"> | [Kubernetes (k3s)](https://k3s.io/) | Lightweight Kubernetes distribution with embedded etcd |
| <img src="docs/assets/logos/cilium.svg" alt="Cilium" width="32"> | [Cilium](https://cilium.io/) | eBPF-based CNI, isolated VXLAN overlay, kube-proxy replacement, Hubble |
| <img src="docs/assets/logos/argo.svg" alt="Argo CD" width="32"> | [Argo CD](https://argoproj.github.io/cd/) | GitOps continuous delivery engine syncing manifests directly from Git |
| <img src="docs/assets/logos/cert-manager.svg" alt="cert-manager" width="32"> | [cert-manager](https://cert-manager.io/) | Automated TLS certificate management and local CA issuance |

### Observability & Telemetry

| | Name | Description |
| :---: | :--- | :--- |
| <img src="docs/assets/logos/prometheus.svg" alt="Prometheus" width="32"> | [Prometheus](https://prometheus.io/) | Time-series metrics collection and monitoring |
| <img src="docs/assets/logos/grafana.svg" alt="Grafana" width="32"> | [Grafana](https://grafana.com/) | Visualization dashboards for metrics, traces, and Hubble flows |
| <img src="docs/assets/logos/opentelemetry.svg" alt="OpenTelemetry" width="32"> | [OpenTelemetry](https://opentelemetry.io/) | Distributed tracing and OTLP telemetry collection |
| <img src="docs/assets/logos/go.svg" alt="Podinfo" width="32"> | [Podinfo](https://github.com/stefanprodan/podinfo) | Cloud-native microservice for GitOps validation, metrics, and traffic shifting |

### Security & Chaos Engineering

| | Name | Description |
| :---: | :--- | :--- |
| <img src="docs/assets/logos/falco.svg" alt="Falco" width="32"> | [Falco](https://falco.org/) | Kernel runtime security daemon detecting unauthorized syscalls |
| <img src="docs/assets/logos/kyverno.svg" alt="Kyverno" width="32"> | [Kyverno](https://kyverno.io/) | Kubernetes-native admission controller and policy enforcement |
| <img src="docs/assets/logos/chaos-mesh.svg" alt="Chaos Mesh" width="32"> | [Chaos Mesh](https://chaos-mesh.org/) | Chaos engineering platform for controlled fault injection |
| <img src="docs/assets/logos/owasp.svg" alt="OWASP Juice Shop" width="32"> | [OWASP Juice Shop](https://owasp.org/www-project-juice-shop/) | Vulnerable web application for runtime security drills and policy hardening |
