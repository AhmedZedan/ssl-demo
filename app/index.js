const http = require('http');

const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0"/>
  <title>SSL Demo App</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }

    body {
      font-family: 'Segoe UI', system-ui, sans-serif;
      background: #0f172a;
      color: #e2e8f0;
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 24px;
    }

    .card {
      background: #1e293b;
      border-radius: 16px;
      padding: 40px;
      max-width: 680px;
      width: 100%;
      border: 1px solid #334155;
    }

    .badge {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      background: #166534;
      color: #bbf7d0;
      font-size: 13px;
      font-weight: 600;
      padding: 6px 14px;
      border-radius: 20px;
      border: 1px solid #16a34a;
      margin-bottom: 24px;
    }

    h1 {
      font-size: 28px;
      font-weight: 700;
      color: #f8fafc;
      margin-bottom: 8px;
    }

    .subtitle {
      color: #94a3b8;
      font-size: 15px;
      margin-bottom: 32px;
    }

    .divider {
      border: none;
      border-top: 1px solid #334155;
      margin: 28px 0;
    }

    h2 {
      font-size: 14px;
      font-weight: 600;
      color: #0d9488;
      text-transform: uppercase;
      letter-spacing: 0.08em;
      margin-bottom: 16px;
    }

    .steps {
      list-style: none;
      display: flex;
      flex-direction: column;
      gap: 12px;
    }

    .step {
      display: flex;
      align-items: flex-start;
      gap: 14px;
    }

    .step-num {
      background: #0d9488;
      color: white;
      font-size: 12px;
      font-weight: 700;
      width: 24px;
      height: 24px;
      border-radius: 50%;
      display: flex;
      align-items: center;
      justify-content: center;
      flex-shrink: 0;
      margin-top: 1px;
    }

    .step-text strong {
      color: #f1f5f9;
      font-size: 14px;
    }

    .step-text p {
      color: #94a3b8;
      font-size: 13px;
      margin-top: 2px;
    }

    .info-grid {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 12px;
    }

    .info-box {
      background: #0f172a;
      border: 1px solid #334155;
      border-radius: 10px;
      padding: 14px 16px;
    }

    .info-label {
      font-size: 11px;
      font-weight: 600;
      color: #64748b;
      text-transform: uppercase;
      letter-spacing: 0.06em;
      margin-bottom: 4px;
    }

    .info-value {
      font-size: 14px;
      font-weight: 600;
      color: #e2e8f0;
      font-family: 'Courier New', monospace;
    }

    .info-value.green { color: #4ade80; }
    .info-value.teal  { color: #2dd4bf; }
    .info-value.blue  { color: #60a5fa; }
  </style>
</head>
<body>
  <div class="card">

    <div class="badge">🔒 Connection is Encrypted</div>

    <h1>SSL Demo App</h1>
    <p class="subtitle">
      You reached this page over HTTPS. Every byte between your browser
      and this server is encrypted and verified.
    </p>

    <hr class="divider" />

    <h2>What happened behind the scenes</h2>
    <ul class="steps">
      <li class="step">
        <div class="step-num">1</div>
        <div class="step-text">
          <strong>TCP Handshake</strong>
          <p>Browser and Nginx established a TCP connection on port 443.</p>
        </div>
      </li>
      <li class="step">
        <div class="step-num">2</div>
        <div class="step-text">
          <strong>TLS Handshake — Browser Hello</strong>
          <p>Browser sent supported TLS versions and cipher suites.</p>
        </div>
      </li>
      <li class="step">
        <div class="step-num">3</div>
        <div class="step-text">
          <strong>Nginx sent the SSL Certificate</strong>
          <p>The cert you generated with OpenSSL, signed by your local CA.</p>
        </div>
      </li>
      <li class="step">
        <div class="step-num">4</div>
        <div class="step-text">
          <strong>Browser verified the certificate</strong>
          <p>Chain: server.crt → your local CA (trusted because you imported ca.crt).</p>
        </div>
      </li>
      <li class="step">
        <div class="step-num">5</div>
        <div class="step-text">
          <strong>ECDHE Key Exchange</strong>
          <p>Both sides derived the same session key without transmitting it.</p>
        </div>
      </li>
      <li class="step">
        <div class="step-num">6</div>
        <div class="step-text">
          <strong>This page delivered over AES-256-GCM</strong>
          <p>Nginx decrypted the request and proxied it to this Node.js app on port 3000.</p>
        </div>
      </li>
    </ul>

    <hr class="divider" />

    <h2>Connection Details</h2>
    <div class="info-grid">
      <div class="info-box">
        <div class="info-label">Protocol</div>
        <div class="info-value green">HTTPS / TLS 1.3</div>
      </div>
      <div class="info-box">
        <div class="info-label">Cipher</div>
        <div class="info-value teal">AES-256-GCM</div>
      </div>
      <div class="info-box">
        <div class="info-label">Certificate</div>
        <div class="info-value blue">server.crt</div>
      </div>
      <div class="info-box">
        <div class="info-label">Signed by</div>
        <div class="info-value blue">LocalDev Root CA</div>
      </div>
    </div>

  </div>
</body>
</html>`;

const server = http.createServer((req, res) => {
  res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
  res.end(html);
});

server.listen(3000, () => {
  console.log('App running on port 3000 (internal)');
});
