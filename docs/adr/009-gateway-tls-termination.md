# ADR 009: Gateway TLS Termination

- **Status:** Accepted
- **Date:** 2026-11-26
- **Author:** Victoria Cheng

## Context and Problem Statement

Currently, the external Nginx reverse proxy LXC (ADR 005) serves all `*.homelab.local` dashboards over plain HTTP (port `80`). This creates two issues:

- **Broken `Secure` Cookie Authentication:** Modern web applications such as ArgoCD and Grafana set session cookies with the `Secure` flag. Browsers reject `Secure` cookies over plain HTTP (RFC 6265bis), causing login failures and infinite redirect loops.
- **Unencrypted Browser Traffic:** Browsers flag plain HTTP dashboards as "Not Secure", and configuring individual TLS certificates on every backend service is redundant while leaving HTTP-only backends (such as Hubble UI and Pi-hole) uncovered.

## Decision Outcome

This decision upgrades the external Nginx reverse proxy LXC (`nginx`) to terminate TLS for all `*.homelab.local` virtual hosts:

1. **Wildcard TLS Certificate (`*.homelab.local`):** Issue a wildcard TLS certificate from the local mkcert CA and install it on the `nginx` container before running `ansible/playbooks/05-setup-nginx.yml`.
2. **HTTPS Listeners & HTTP Redirects:** Update Nginx virtual host configurations to listen on port `443` with TLS enabled and redirect all plain HTTP (port `80`) traffic to HTTPS.
3. **Internal Upstream Proxying:** Terminate client TLS at Nginx and proxy requests internally to each backend endpoint (for example, ArgoCD on `30443` HTTPS, Hubble UI on `31235` HTTP, and Pi-hole Admin on `80` HTTP).

## Consequences

### Positive

- **Fixes `Secure` Cookie Logins:** Applications such as ArgoCD and Grafana operate over HTTPS, preventing browser cookie rejections and login redirect loops.
- **Centralized TLS Termination:** One wildcard certificate on `nginx` covers all `*.homelab.local` subdomains, including services that only listen on HTTP internally.
- **Encrypted Workstation-to-Gateway Traffic:** Dashboard sessions between client workstations and the reverse proxy are encrypted.

### Negative

- **Client Trust:** Import the local mkcert root CA into the client trust store to avoid browser certificate warnings.
- **Certificate Rotation:** Renew and install the gateway certificate before it expires.

## Verification

- [x] **Nginx Syntax:** Run `nginx -t` on the `nginx` container after deploying updated virtual host configs.
- [x] **HTTP Redirect:** Verify `http://argocd.homelab.local` redirects to `https://argocd.homelab.local`.
- [x] **Dashboard Authentication:** Verify ArgoCD and Grafana logins complete over HTTPS without cookie redirect loops.
