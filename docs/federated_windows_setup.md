# Windows LAN coordinator setup

This setup keeps EduGuard's backend on `127.0.0.1:8000`. The packaged Caddy reverse proxy listens on HTTPS port 443 and forwards to that loopback backend. Caddy is bundled with the Windows package; the Caddy binary is version 2.11.9 and its downloaded archive is checked against the pinned official release checksum manifest during packaging. Its Apache-2.0 license is in `proxy/CADDY-LICENSE.txt`.

The TLS template is `deploy/federated/Caddyfile.example`. Do not put `FL_REGISTRATION_KEY`, certificate private keys, or Caddy's CA private key in the distributed app package.

## 1. Prepare the coordinator package

For an access-code-free classroom demonstration, leave demo mode on. The built-in Teacher demo session can use coordinator controls, while client registration still requires the invitation key. Treat the shared demo teacher identity as suitable only for a private demonstration network; do not expose this mode to the public internet.

For a coordinator that will be exposed to other computers beyond a supervised private demo, build with `build_exe.bat --secure-coordinator`, or convert the existing package with `update_dist.bat --secure-coordinator`. This compiles the frontend with demo mode off and sets `EDUGUARD_DEMO_MODE=false` in the package `.env`, so coordinator actions require the real local teacher session and access-code setup.

Start `EduGuard.exe`. In demo mode, choose **Teacher** from the workspace selector; no local access-code setup is required. The teacher demo session authorizes coordinator controls. The invitation key is only for client registration; it does not authorize coordinator teacher actions.

Configure the coordinator invitation using `scripts/configure_federation_key.ps1` from the packaged `scripts` folder. It prompts without echoing the value, stores it as a per-user Windows environment variable, and starts EduGuard so the backend inherits it. The key is not written into the package or `.env`. Windows does not encrypt environment values from processes running as the same user; protect the coordinator account accordingly. Do not paste the key into command lines, screenshots, chat logs, or source control.

## 2. Choose and resolve a LAN hostname

Choose a DNS hostname controlled by the school network administrator, such as a name in the reserved private namespace `home.arpa`. Do not use a changing LAN IP as the URL. Caddy issues a certificate for the hostname in the Caddyfile site address, so the address entered by clients must match that certificate DNS Subject Alternative Name (SAN).

Configure the school DNS server to resolve the chosen name to the coordinator laptop's current LAN address. If no local DNS service is available, add a line mapping that hostname to the coordinator's LAN address in each computer's Windows hosts file at `%SystemRoot%\System32\drivers\etc\hosts` (editing it requires administrator rights). Obtain the coordinator address from `ipconfig`; do not use `127.0.0.1` on a client computer.

Check name resolution from both computers with `Resolve-DnsName <hostname>` or `ping <hostname>`. The result must be the coordinator's LAN address on both.

## 3. Start the HTTPS proxy

On the coordinator computer, with EduGuard running, open PowerShell as the same Windows user that configured the key and run:

```powershell
cd <EduGuard package folder>
.\scripts\start_federated_proxy.ps1 -CoordinatorHost <hostname>
```

The script validates the packaged Caddyfile and starts Caddy. The `tls internal` directive creates a leaf certificate whose DNS SAN is the configured hostname. Caddy stores its CA and certificates under the current user's `%AppData%\Caddy` data directory. The private CA material stays on the coordinator. Keep the Caddy process running during federation rounds.

## 4. Allow HTTPS only on the private LAN

In an elevated PowerShell window on the coordinator, run:

```powershell
.\scripts\add_federated_firewall_rule.ps1
```

This adds an inbound TCP 443 rule limited to Windows' **Private** network profile and the local subnet. Mark the school Wi-Fi as Private only if that network is trusted. Do not add a public-profile rule. The backend remains loopback-only on port 8000; do not open that port to the LAN.

To remove the rule later, run `scripts/remove_federated_firewall_rule.ps1` from an elevated PowerShell window.

## 5. Trust the Caddy root on both computers

Caddy may try to install its root CA into the coordinator's local trust store, but the setup must verify trust explicitly. On the coordinator, run:

```powershell
.\scripts\export_caddy_root.ps1 -Destination .\EduGuard-Caddy-Root.crt
```

Give the public root certificate file and its displayed SHA-256 fingerprint to each client operator through a separate trusted channel (for example, in person or a phone call). Never transfer Caddy's private root key or the rest of its CA data directory.

On each client computer, save the certificate to disk and run:

```powershell
.\scripts\trust_caddy_root.ps1 -CertificatePath .\EduGuard-Caddy-Root.crt -ExpectedSha256 <fingerprint-verified-separately>
```

The script compares the fingerprint, asks the operator to confirm it, and imports only into the current Windows user's Trusted Root Certification Authorities store. If a browser uses its own certificate store, import the root there as well. Caddy's documentation notes that internal-CA roots must also be trusted by remote devices; relying only on the coordinator's trust store is insufficient.

## 6. Verify hostname SAN and trust on each client

Before registering clients, run:

```powershell
.\scripts\verify_federation_tls.ps1 -CoordinatorHost <hostname>
```

The check fails unless the TLS chain is trusted by that Windows user and the served certificate has a DNS SAN matching the requested hostname. Do not proceed if it reports a chain or name error. Also confirm the EduGuard page can reach the coordinator without a browser certificate warning.

## 7. Register clients in EduGuard

Open the client installation's Teacher workspace and expand **Federated Bloom training**. Use `https://<hostname>` as the base coordinator URL, enter the same invitation key, provide a display name, and click **Register Client**. Do not append `/federated/v1`; EduGuard adds that route itself. Registration does not grant teacher access to coordinator controls. With demo mode off, coordinator actions require the real teacher session configured in step 1.

The proxy configuration is LAN-scoped by the firewall rule. Do not port-forward it from a router to the public internet. Federated updates are integrity-checked but are not differentially private or securely aggregated.

## Caddy references

- [Official Caddy Windows installation options](https://caddyserver.com/docs/install)
- [Caddy `tls internal` behavior and trust requirements](https://caddyserver.com/docs/caddyfile/directives/tls)
- [Caddy data directory and certificate locations](https://caddyserver.com/docs/conventions#file-locations)
- [Caddy guidance for keeping the server running and trusting its root](https://caddyserver.com/docs/running)
