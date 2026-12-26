# 2026-12-25: Nginx HTTPS Certificate Setup

## Overview

The optional Nginx gateway serves homelab dashboards over HTTPS using a certificate issued by a local mkcert CA. This log records how to set it up again and what was verified.

The three Kubernetes VMs and the Ansible controller are sufficient for the minimum cluster. Nginx and this certificate setup are optional.

## Target Scope

* A workstation with mkcert installed and SSH access to the Proxmox host.
* A running Nginx container on the Proxmox host.
* The Nginx playbook in the project folder on the Ansible controller.
* DNS that resolves `argocd.homelab.local` and the other dashboard names to the gateway.

## Key Changes

### 1. Check mkcert

On the workstation, check that mkcert is installed:

```bash
mkcert -version
```

If it is missing, install it using the instructions for your system in the [mkcert documentation](https://github.com/FiloSottile/mkcert#installation).

### 2. Create the local CA and gateway certificate

On the workstation, as your normal user:

```bash
mkcert -install
install -d -m 700 "$HOME/homelab-certs"
cd "$HOME/homelab-certs"
umask 077
mkcert -cert-file homelab.crt -key-file homelab.key '*.homelab.local'
```

The last command creates the gateway certificate and key in `~/homelab-certs`. The wildcard covers dashboard names such as `argocd.homelab.local`.

Check its names and expiry:

```bash
openssl x509 -in homelab.crt -noout -issuer -dates -ext subjectAltName
```

Find the CA directory with `mkcert -CAROOT`. It contains `rootCA.pem`, the **public** certificate clients can trust, and `rootCA-key.pem`, the **private** CA key. Protect and securely back up the CA key; never copy it to the gateway or commit it to Git.

### 3. Copy the gateway certificate to the Nginx container

From the workstation, while in `~/homelab-certs`, copy the gateway files to `pve01`:

```bash
ssh pve01 'umask 077; mkdir -p ~/homelab-cert-transfer'
scp homelab.crt homelab.key pve01:~/homelab-cert-transfer/
```

Connect to the Proxmox host:

```bash
ssh pve01
```

Replace `pve01` with the SSH hostname or address of your Proxmox host if needed.

On the Proxmox host, replace `YOUR_CONTAINER_ID` with your Nginx container’s numeric ID, then push the files into it. Omit `sudo` if logged in as root:

```bash
NGINX_CT_ID=YOUR_CONTAINER_ID
sudo pct push "$NGINX_CT_ID" ~/homelab-cert-transfer/homelab.crt /etc/ssl/certs/homelab.crt --perms 0644
sudo pct push "$NGINX_CT_ID" ~/homelab-cert-transfer/homelab.key /etc/ssl/private/homelab.key --perms 0600
sudo pct exec "$NGINX_CT_ID" -- ls -l /etc/ssl/certs/homelab.crt /etc/ssl/private/homelab.key
```

Confirm that both files are owned by root and the key has `-rw-------` permissions. Once both copies are confirmed, remove the temporary files from `pve01`:

```bash
rm ~/homelab-cert-transfer/homelab.crt ~/homelab-cert-transfer/homelab.key
```

Only the gateway certificate and its key are transferred. Keep the CA private key on the issuing machine.

### 4. Configure Nginx

On the Ansible controller, from its `ansible` directory, run:

```bash
ansible-playbook -i inventory.ini playbooks/05-setup-nginx.yml
```

The playbook expects the two files from step 3 to already exist in the Nginx container. It configures HTTPS and HTTP redirects, then checks the Nginx configuration before reloading. It does not create or copy the certificate.

### 5. Trust the CA on the workstation

If the workstation does not yet trust the CA, install only the public CA certificate. On a system using `update-ca-trust`, run:

```bash
sudo install -m 644 "$HOME/.local/share/mkcert/rootCA.pem" \
  /etc/pki/ca-trust/source/anchors/homelab-mkcert-root.pem
sudo update-ca-trust
```

The path shown is the CA directory used in this setup. If yours differs, use the path reported by `mkcert -CAROOT` on the issuing machine. Other devices need their own trust configuration. A browser may also have a separate trust store.

### 6. Verify

On the workstation:

```bash
curl -I http://argocd.homelab.local
curl -I https://argocd.homelab.local
```

The first command should return a redirect to HTTPS. The second should succeed without `-k`, which confirms curl trusts the certificate. Then open the HTTPS URL in a browser and check the login.

## Incidents & Root Cause Analysis

### Local CA trust

The workstation initially did not trust the issuing CA. Installing the public CA certificate in its trust store resolved the curl error. Firefox opened the HTTPS site; Chrome had a separate trust issue whose resolution has not been confirmed.

## Verification

* HTTP returned `301 Moved Permanently` and redirected to HTTPS.
* HTTPS returned `200 OK` after the CA was trusted, without bypassing certificate verification.
* Firefox opened the HTTPS site.
* The updated Nginx playbook passed an Ansible syntax check. Live execution of that exact repository version, persistent ArgoCD login, and the other dashboard routes have not been confirmed in this log.

## Follow-up

Before the certificate expires, issue a replacement using the same CA, securely transfer the new certificate and key to the Nginx container, validate Nginx, reload it, and repeat the verification. Keep a secure backup of the previous pair so it can be restored if validation fails. A rebuilt gateway also needs the pair restored or reissued before the playbook runs.

Nginx currently connects to ArgoCD over HTTPS with upstream certificate verification disabled. Configuring authenticated upstream TLS remains work to do. Hubble and Pi-hole currently use HTTP between Nginx and their upstreams.
