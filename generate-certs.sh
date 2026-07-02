#!/bin/bash
# ═══════════════════════════════════════════════════════════════════
# generate-certs.sh
#
# Creates a full local certificate chain:
#   1. Local Root CA  (ca.key + ca.crt)
#   2. Server cert    (server.key + server.csr + server.crt)
#
# The CA is what makes this different from a plain self-signed cert.
# You import ca.crt into your browser once → all certs it signs are trusted.
# This is exactly how real CAs work (Let's Encrypt, DigiCert, etc.)
# ═══════════════════════════════════════════════════════════════════

set -e  # stop immediately on any error

CERTS_DIR="./certs"
mkdir -p "$CERTS_DIR"

GREEN='\033[0;32m'
TEAL='\033[0;36m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
RESET='\033[0m'

echo ""
echo -e "${BOLD}════════════════════════════════════════════${RESET}"
echo -e "${BOLD}   SSL Certificate Generator — Local Dev    ${RESET}"
echo -e "${BOLD}════════════════════════════════════════════${RESET}"
echo ""

# ── STEP 1: Create the Root CA private key ───────────────────────
echo -e "${TEAL}[Step 1/6]${RESET} Generating Root CA private key..."
echo -e "           (This is the CA's most secret key — never share this)"
echo ""

openssl genrsa -out "$CERTS_DIR/ca.key" 2048

echo -e "${GREEN}           ✓ ca.key created${RESET}"
echo ""

# ── STEP 2: Create the Root CA certificate (self-signed) ─────────
echo -e "${TEAL}[Step 2/6]${RESET} Creating Root CA certificate..."
echo -e "           (Self-signed — this is the trust anchor, like DigiCert's root)"
echo ""

openssl req -new -x509 \
  -days 3650 \
  -key "$CERTS_DIR/ca.key" \
  -out "$CERTS_DIR/ca.crt" \
  -subj "/C=EG/ST=Giza/O=LocalDev CA/CN=LocalDev Root CA"

echo -e "${GREEN}           ✓ ca.crt created (valid 10 years)${RESET}"
echo ""

# ── STEP 3: Create the server private key ────────────────────────
echo -e "${TEAL}[Step 3/6]${RESET} Generating server private key..."
echo -e "           (This stays on the server — equivalent to 'openssl genrsa')"
echo ""

openssl genrsa -out "$CERTS_DIR/server.key" 2048

echo -e "${GREEN}           ✓ server.key created${RESET}"
echo ""

# ── STEP 4: Create the CSR ───────────────────────────────────────
echo -e "${TEAL}[Step 4/6]${RESET} Creating Certificate Signing Request (CSR)..."
echo -e "           (Contains: public key + domain + identity)"
echo -e "           (Signed with server.key to prove ownership)"
echo ""

openssl req -new \
  -key "$CERTS_DIR/server.key" \
  -out "$CERTS_DIR/server.csr" \
  -subj "/C=EG/ST=Giza/O=SSL Demo App/CN=localhost"

echo -e "${GREEN}           ✓ server.csr created${RESET}"
echo ""

# ── STEP 5: Create the SAN extension file ────────────────────────
# SAN (Subject Alternative Names) is required by modern browsers.
# Without it, Chrome will reject the cert even if CN=localhost matches.
echo -e "${TEAL}[Step 5/6]${RESET} Creating SAN extension file..."
echo -e "           (Modern browsers require SAN — just CN is not enough)"
echo ""

cat > "$CERTS_DIR/server.ext" << EOF
authorityKeyIdentifier = keyid, issuer
basicConstraints       = CA:FALSE
keyUsage               = digitalSignature, nonRepudiation, keyEncipherment, dataEncipherment
subjectAltName         = @alt_names

[alt_names]
DNS.1 = localhost
IP.1  = 127.0.0.1
EOF

echo -e "${GREEN}           ✓ server.ext created (SAN: localhost + 127.0.0.1)${RESET}"
echo ""

# ── STEP 6: CA signs the server certificate ──────────────────────
echo -e "${TEAL}[Step 6/6]${RESET} CA signing the server certificate..."
echo -e "           (Our local CA reads the CSR and signs it with ca.key)"
echo -e "           (This is exactly what Let's Encrypt does)"
echo ""

openssl x509 -req \
  -days 365 \
  -in "$CERTS_DIR/server.csr" \
  -CA "$CERTS_DIR/ca.crt" \
  -CAkey "$CERTS_DIR/ca.key" \
  -CAcreateserial \
  -out "$CERTS_DIR/server.crt" \
  -extfile "$CERTS_DIR/server.ext"

echo -e "${GREEN}           ✓ server.crt created (valid 1 year, signed by LocalDev Root CA)${RESET}"
echo ""

# ── VERIFY the chain ─────────────────────────────────────────────
echo -e "${TEAL}[Verify]${RESET}   Verifying certificate chain..."
echo ""

openssl verify -CAfile "$CERTS_DIR/ca.crt" "$CERTS_DIR/server.crt"

# ── SHOW SUMMARY ─────────────────────────────────────────────────
echo ""
echo -e "${BOLD}════════════════════════════════════════════${RESET}"
echo -e "${BOLD}   Files Created in ./certs/                ${RESET}"
echo -e "${BOLD}════════════════════════════════════════════${RESET}"
echo ""
echo -e "  ${YELLOW}ca.key${RESET}      → Root CA private key  (keep secret)"
echo -e "  ${GREEN}ca.crt${RESET}      → Root CA certificate  (import this into your browser)"
echo -e "  ${YELLOW}server.key${RESET}  → Server private key   (used by nginx)"
echo -e "  ${RESET}server.csr${RESET}  → Certificate signing request"
echo -e "  ${GREEN}server.crt${RESET}  → Server certificate   (used by nginx)"
echo -e "  ${RESET}server.ext${RESET}  → SAN extensions file"
echo ""
echo -e "${BOLD}════════════════════════════════════════════${RESET}"
echo -e "${BOLD}   Next Step: Trust your local CA           ${RESET}"
echo -e "${BOLD}════════════════════════════════════════════${RESET}"
echo ""
echo -e "  ${TEAL}Chrome / Chromium:${RESET}"
echo -e "  1. Open chrome://settings/certificates"
echo -e "  2. Authorities tab → Import"
echo -e "  3. Select  certs/ca.crt"
echo -e "  4. Check 'Trust for identifying websites'"
echo ""
echo -e "  ${TEAL}Firefox:${RESET}"
echo -e "  1. Open about:preferences#privacy"
echo -e "  2. Scroll down → Certificates → View Certificates"
echo -e "  3. Authorities tab → Import"
echo -e "  4. Select  certs/ca.crt"
echo ""
echo -e "  ${TEAL}Ubuntu system-wide (affects curl, wget, etc.):${RESET}"
echo -e "  sudo cp certs/ca.crt /usr/local/share/ca-certificates/localdev-ca.crt"
echo -e "  sudo update-ca-certificates"
echo ""
echo -e "  Then run:  ${BOLD}docker compose up --build${RESET}"
echo -e "  Open:      ${BOLD}https://localhost${RESET}"
echo ""
