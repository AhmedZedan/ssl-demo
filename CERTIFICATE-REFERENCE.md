# SSL Certificate Reference

A concise reference for the local HTTPS setup in this project.  
Covers what `generate-certs.sh` does, key concepts, and notes worth keeping.

---

## Quick Start

```bash
chmod +x generate-certs.sh
./generate-certs.sh          # Step 1: generate certs
# Import certs/ca.crt into your browser (Step 2)
docker compose up --build    # Step 3: run the stack
# Open https://localhost
```

---

## Big Picture

This project mirrors how real CAs work (Let's Encrypt, DigiCert, etc.), but with a **local Root CA** you control.

```
┌─────────────────────────────────────────────────────────────────┐
│  TRUST LAYER (one-time setup)                                   │
│                                                                 │
│  You import ca.crt into browser/OS  →  browser trusts your CA    │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  RUNTIME (every HTTPS request)                                  │
│                                                                 │
│  Browser ──TLS──► nginx (server.crt + server.key) ──HTTP──► app │
└─────────────────────────────────────────────────────────────────┘
```

**Why not a plain self-signed cert?**  
A self-signed server cert forces you to trust that one cert. With a local CA, you trust `ca.crt` once and every cert it signs is accepted — same model as production PKI.

---

## Certificate Chain

```
ca.crt (Root CA, self-signed)          ← trust anchor (import into browser)
    │
    └── signs ──► server.crt           ← presented by nginx on port 443
                      ▲
                      │ paired with
                 server.key            ← private key (never sent to clients)
```

| File | Role | Keep secret? | Used at runtime? |
|------|------|--------------|------------------|
| `ca.key` | CA signing key | **Yes** | No (only when issuing certs) |
| `ca.crt` | CA public cert | No | No (import once for trust) |
| `server.key` | Server private key | **Yes** | Yes (nginx) |
| `server.csr` | Signing request | No | No (generation only) |
| `server.crt` | Server public cert | No | Yes (nginx) |
| `server.ext` | Extensions config | No | No (generation only) |
| `ca.srl` | Serial number tracker | No | Auto-created at signing |

---

## Step-by-Step: `generate-certs.sh`

### Step 1 — Root CA private key

```bash
openssl genrsa -out ./certs/ca.key 2048
```

- Generates a **2048-bit RSA private key** for the Certificate Authority.
- This key signs all certificates your CA issues.
- **Never share or commit** `ca.key`.

---

### Step 2 — Root CA certificate (self-signed)

```bash
openssl req -new -x509 \
  -days 3650 \
  -key ./certs/ca.key \
  -out ./certs/ca.crt \
  -subj "/C=EG/ST=Giza/O=LocalDev CA/CN=LocalDev Root CA"
```

| Flag | Meaning |
|------|---------|
| `req -new` | Build a certificate request |
| `-x509` | Output a certificate directly (self-signed), not a CSR |
| `-days 3650` | Valid ~10 years |
| `-key` | Sign with the CA private key |
| `-subj` | Distinguished Name (identity fields) |

**Result:** `ca.crt` is the **trust anchor**. Import this file into your browser or OS.

---

### Step 3 — Server private key

```bash
openssl genrsa -out ./certs/server.key 2048
```

- Separate key pair for the web server.
- Stays on the server (mounted into nginx). Never sent to the CA or clients.

---

### Step 4 — Certificate Signing Request (CSR)

```bash
openssl req -new \
  -key ./certs/server.key \
  -out ./certs/server.csr \
  -subj "/C=EG/ST=Giza/O=SSL Demo App/CN=localhost"
```

- Contains the server's **public key** + identity (`CN=localhost`).
- Signed with `server.key` to prove you hold the private key.
- In production, you send the CSR to a real CA. Here, your local CA signs it in Step 6.

---

### Step 5 — SAN extension file

```bash
# Written to ./certs/server.ext
```

```ini
authorityKeyIdentifier = keyid, issuer
basicConstraints       = CA:FALSE
keyUsage               = digitalSignature, nonRepudiation, keyEncipherment, dataEncipherment
subjectAltName         = @alt_names

[alt_names]
DNS.1 = localhost
IP.1  = 127.0.0.1
```

**SAN** = Subject Alternative Name — lists every hostname/IP the cert is valid for.

| Extension | Purpose |
|-----------|---------|
| `authorityKeyIdentifier` | Links cert to the issuing CA |
| `basicConstraints = CA:FALSE` | End-entity cert, not another CA |
| `keyUsage` | Allowed cryptographic uses |
| `subjectAltName` | **Required by modern browsers** |

> **Note:** `CN=localhost` alone is not enough for Chrome/Firefox/Safari. They check SAN first. Without it you may see `NET::ERR_CERT_COMMON_NAME_INVALID`.

To support more hosts, add entries:

```ini
DNS.1 = myapp.local
DNS.2 = api.myapp.local
IP.1  = 192.168.1.10
```

---

### Step 6 — CA signs the server certificate

```bash
openssl x509 -req \
  -days 365 \
  -in ./certs/server.csr \
  -CA ./certs/ca.crt \
  -CAkey ./certs/ca.key \
  -CAcreateserial \
  -out ./certs/server.crt \
  -extfile ./certs/server.ext
```

| Flag | Meaning |
|------|---------|
| `x509 -req` | Turn CSR into a signed X.509 certificate |
| `-CA` / `-CAkey` | Issuer certificate and signing key |
| `-CAcreateserial` | Maintain serial numbers in `ca.srl` |
| `-days 365` | Valid 1 year |
| `-extfile` | Attach SAN and other extensions from `server.ext` |

**Result:** `server.crt` is signed by your CA — not self-signed.

---

### Verify

```bash
openssl verify -CAfile ./certs/ca.crt ./certs/server.crt
# Expected: server.crt: OK
```

---

## Key Concepts

### X.509

**X.509** is the international standard (RFC 5280) that defines the **format** of public-key certificates.

It is not a program — it is the spec for how `.crt` / `.pem` files are structured:

| Field | In this project |
|-------|-----------------|
| Subject | `CN=localhost` |
| Issuer | `CN=LocalDev Root CA` |
| Public key | Derived from `server.key` |
| Validity | 365 days (server), 3650 days (CA) |
| Extensions | SAN, key usage, etc. |
| Signature | Proof the issuer signed this cert |

Certs are usually stored as **PEM** (text, `-----BEGIN CERTIFICATE-----`) or **DER** (binary). Same X.509 data, different encoding.

### X.509 vs TLS vs SSL

| Term | What it is |
|------|------------|
| **X.509** | Certificate **format** (the document) |
| **TLS** | Protocol that **uses** certs during the HTTPS handshake |
| **SSL** | Older name for TLS; "SSL cert" still means an X.509 cert |

### CSR vs Certificate

| | CSR (`server.csr`) | Certificate (`server.crt`) |
|--|-------------------|---------------------------|
| Contains | Public key + requested identity | Public key + identity + issuer + signature |
| Signed by | Server owner (with `server.key`) | CA (with `ca.key`) |
| Sent to | CA for signing | Clients during TLS handshake |

---

## Trust the Local CA

Import **`ca.crt` only** — not `server.crt`, not `ca.key`.

### Chrome / Chromium

1. `chrome://settings/certificates`
2. **Authorities** → **Import**
3. Select `certs/ca.crt`
4. Check **Trust for identifying websites**

### Firefox

1. `about:preferences#privacy`
2. **Certificates** → **View Certificates**
3. **Authorities** → **Import**
4. Select `certs/ca.crt`

### macOS system-wide

```bash
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain certs/ca.crt
```

### Ubuntu / Debian (curl, wget, system tools)

```bash
sudo cp certs/ca.crt /usr/local/share/ca-certificates/localdev-ca.crt
sudo update-ca-certificates
```

---

## Runtime: Docker + Nginx

```
Browser
   │  https://localhost:443
   ▼
nginx (ssl-demo-nginx)
   │  reads server.crt + server.key
   │  terminates TLS
   │  http://app:3000
   ▼
Node.js app (ssl-demo-app, internal port 3000)
```

From `docker-compose.yml`:

- `./certs` is mounted read-only to `/etc/nginx/certs`
- Ports `80` (redirect) and `443` (HTTPS) are exposed
- The app is **not** exposed directly — all traffic goes through nginx

From `nginx/nginx.conf`:

```nginx
ssl_certificate     /etc/nginx/certs/server.crt;
ssl_certificate_key /etc/nginx/certs/server.key;
```

The Node.js app only sees plain HTTP. SSL happens entirely in nginx.

---

## TLS Handshake (simplified)

```
Browser                          nginx
   │                                │
   │──── ClientHello ──────────────►│
   │◄─── ServerHello + server.crt ──│
   │                                │
   │  Browser checks:               │
   │  • SAN matches localhost?      │
   │  • Not expired?                │
   │  • Signed by trusted ca.crt?   │
   │                                │
   │──── Encrypted session ────────►│
   │◄─── Encrypted response ────────│
   │                                │
   🔒 Padlock
```

---

## Useful Commands

```bash
# Inspect certificate details
openssl x509 -in certs/server.crt -text -noout

# Inspect CA certificate
openssl x509 -in certs/ca.crt -text -noout

# Verify chain
openssl verify -CAfile certs/ca.crt certs/server.crt

# Test live HTTPS (after docker compose up)
curl -v --cacert certs/ca.crt https://localhost

# Full TLS handshake debug
openssl s_client -connect localhost:443 -CAfile certs/ca.crt

# Check expiry dates
openssl x509 -in certs/server.crt -noout -dates
openssl x509 -in certs/ca.crt -noout -dates
```

---

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| Browser warning / no padlock | `ca.crt` not imported | Re-import under Authorities |
| `NET::ERR_CERT_COMMON_NAME_INVALID` | Missing or wrong SAN | Regenerate with correct `server.ext` |
| `curl: SSL certificate problem` | System doesn't trust CA | Use `--cacert certs/ca.crt` or install CA system-wide |
| Cert expired | Past `-days` validity | Re-run `./generate-certs.sh` |
| Connection refused | Stack not running | `docker compose up --build` |
| Works in browser, not curl | Browser trusts CA, OS doesn't | Install CA system-wide |

---

## Security Notes

- **Local dev only.** Your CA is not in any public trust store.
- **Never commit** `ca.key` or `server.key` (see `.gitignore`).
- **Never distribute** `ca.key` — anyone with it can issue trusted-looking certs on machines that trust your CA.
- Regenerating certs is safe; re-import `ca.crt` only if the CA itself changed.
- For production, use a public CA (Let's Encrypt, etc.) — they handle issuance, renewal, and are already trusted globally.

---

## Regenerating / Cleanup

```bash
# Stop containers
docker compose down

# Remove all generated certs and start fresh
rm -rf certs/
./generate-certs.sh

# Re-import ca.crt if the CA key/cert pair was recreated
```

---

## Conclusion

| Phase | What happens |
|-------|--------------|
| **Generate** | Create CA key/cert, server key, CSR, SAN file, signed server cert |
| **Trust** | Import `ca.crt` once into browser or OS |
| **Run** | nginx serves `server.crt` + `server.key` on port 443 |
| **Browse** | Browser validates chain → TLS session → padlock |

The flow is identical to production PKI: a trusted root signs an end-entity certificate. The only difference is you are both the CA and the server operator, on your own machine.
