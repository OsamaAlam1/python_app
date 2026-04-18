# ============================================================
# COMPLETE DEVSECOPS TESTING GUIDE
# Run all security tools against the vulnerable app
# ============================================================

# ─────────────────────────────────────────────────────────────
# STEP 0 — SETUP: Clone and build the app
# ─────────────────────────────────────────────────────────────

# Initialize git repo
git init
git add .
git commit -m "Initial vulnerable app commit"

# Install Python dependencies
pip install -r requirements.txt

# Run the app
python app.py
# App runs at http://localhost:5000


# ─────────────────────────────────────────────────────────────
# STEP 1 — PRE-COMMIT HOOKS (Secret Prevention)
# ─────────────────────────────────────────────────────────────

pip install pre-commit
pre-commit install
pre-commit run --all-files

# Expected: FAIL on .env file (secrets detected)
# Expected: FAIL on app.py (hardcoded secrets)


# ─────────────────────────────────────────────────────────────
# STEP 2 — GITLEAKS (Secret Scanning)
# ─────────────────────────────────────────────────────────────

# Install
wget https://github.com/gitleaks/gitleaks/releases/download/v8.18.0/gitleaks_8.18.0_linux_x64.tar.gz
tar -xzf gitleaks_8.18.0_linux_x64.tar.gz

# Scan entire repo
./gitleaks detect --source . --report-path gitleaks-report.json --report-format json

# View report
cat gitleaks-report.json | python3 -m json.tool

# Expected findings:
# AWS Access Key in .env and app.py
# GitHub token in .env and app.py
# Stripe key in .env
# JWT secret in app.py
# Generic password in multiple files


# ─────────────────────────────────────────────────────────────
# STEP 3 — BANDIT (Python SAST)
# ─────────────────────────────────────────────────────────────

pip install bandit

# Run Bandit scan
bandit -r . -f json -o bandit-report.json
bandit -r . -f html -o bandit-report.html

# View summary
bandit -r . -ll

# Expected findings:
# B602 - subprocess with shell=True (CRITICAL)
# B301 - pickle usage (CRITICAL)
# B106 - hardcoded password (MEDIUM)
# B201 - Flask debug=True (HIGH)
# B324 - MD5 weak hash (MEDIUM)
# B310 - URL open (MEDIUM)
# B608 - SQL injection (HIGH)


# ─────────────────────────────────────────────────────────────
# STEP 4 — SEMGREP (SAST - Multi-rule)
# ─────────────────────────────────────────────────────────────

pip install semgrep

# Security audit
semgrep --config=p/security-audit . --json > semgrep-report.json

# OWASP Top 10
semgrep --config=p/owasp-top-ten . --json > semgrep-owasp.json

# Python specific
semgrep --config=p/python . --json > semgrep-python.json

# View results
cat semgrep-report.json | python3 -m json.tool

# Expected findings:
# SQL injection patterns
# Hardcoded secrets
# Command injection (subprocess shell=True)
# Insecure deserialization (pickle)
# Path traversal


# ─────────────────────────────────────────────────────────────
# STEP 5 — SONARQUBE (SAST - Comprehensive)
# ─────────────────────────────────────────────────────────────

# Start SonarQube
docker run -d \
  --name sonarqube \
  -p 9000:9000 \
  -p 9092:9092 \
  sonarqube:latest

# Wait 2 minutes for startup, then:
# Open: http://localhost:9000
# Login: admin / admin (change password)
# Create project: vulnerable-flask-app

# Generate token in SonarQube UI
# My Account → Security → Generate Token

# Install SonarScanner
wget https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/sonar-scanner-cli-5.0.1.3006-linux.zip
unzip sonar-scanner-cli-5.0.1.3006-linux.zip
export PATH=$PATH:$(pwd)/sonar-scanner-5.0.1.3006-linux/bin

# Run scan
sonar-scanner \
  -Dsonar.projectKey=vulnerable-flask-app \
  -Dsonar.sources=. \
  -Dsonar.host.url=http://localhost:9000 \
  -Dsonar.login=YOUR-SONAR-TOKEN

# View results at: http://localhost:9000/dashboard
# Expected: Multiple vulnerabilities, security hotspots


# ─────────────────────────────────────────────────────────────
# STEP 6 — SNYK (SCA - Dependency Scanning)
# ─────────────────────────────────────────────────────────────

npm install -g snyk
snyk auth    # login with snyk account

# Scan Python dependencies
snyk test --file=requirements.txt --json > snyk-report.json

# Monitor continuously
snyk monitor --file=requirements.txt

# View report
cat snyk-report.json | python3 -m json.tool

# Expected findings:
# PyJWT 1.7.1 - algorithm confusion attack
# requests 2.20.0 - SSRF vulnerability
# urllib3 1.24.1 - CRLF injection
# PyYAML 5.3.1 - arbitrary code execution
# Pillow 8.1.0 - multiple CVEs
# Flask 2.0.1 - multiple issues


# ─────────────────────────────────────────────────────────────
# STEP 7 — OWASP DEPENDENCY CHECK (SCA)
# ─────────────────────────────────────────────────────────────

# Download
wget https://github.com/jeremylong/DependencyCheck/releases/download/v8.4.0/dependency-check-8.4.0-release.zip
unzip dependency-check-8.4.0-release.zip

# Run scan
./dependency-check/bin/dependency-check.sh \
  --project "vulnerable-flask-app" \
  --scan . \
  --format HTML \
  --format JSON \
  --out ./reports/

# Open report
open reports/dependency-check-report.html


# ─────────────────────────────────────────────────────────────
# STEP 8 — SYFT (SBOM - Software Bill of Materials)
# ─────────────────────────────────────────────────────────────

# Install Syft
curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh

# Generate SBOM for application
syft . -o cyclonedx-json > sbom-app.json

# Generate SBOM for Docker image (after building)
docker build -t vulnerable-app:latest .
syft vulnerable-app:latest -o cyclonedx-json > sbom-image.json
syft vulnerable-app:latest -o spdx-json > sbom-spdx.json

# View SBOM
cat sbom-app.json | python3 -m json.tool


# ─────────────────────────────────────────────────────────────
# STEP 9 — TRIVY (Container Scanning)
# ─────────────────────────────────────────────────────────────

# Install Trivy
wget https://github.com/aquasecurity/trivy/releases/download/v0.48.0/trivy_0.48.0_Linux-64bit.tar.gz
tar -xzf trivy_0.48.0_Linux-64bit.tar.gz

# Build Docker image first
docker build -t vulnerable-app:latest .

# Scan Docker image
./trivy image vulnerable-app:latest
./trivy image --format json --output trivy-image-report.json vulnerable-app:latest

# Scan filesystem
./trivy fs . --format json --output trivy-fs-report.json

# Scan for secrets in image
./trivy image --scanners secret vulnerable-app:latest

# Scan IaC
./trivy config ./terraform/ --format json --output trivy-iac-report.json

# Expected findings in image:
# CRITICAL CVEs in python:3.9 base image
# HIGH vulnerabilities in dependencies
# Secrets found in Dockerfile (env vars)
# Misconfigurations in Dockerfile


# ─────────────────────────────────────────────────────────────
# STEP 10 — DOCKER BENCH SECURITY
# ─────────────────────────────────────────────────────────────

# Make sure Docker is running and container is up
docker-compose up -d

# Run Docker Bench Security
docker run --rm \
  -v /var/lib:/var/lib:ro \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  -v /usr/lib/systemd:/usr/lib/systemd:ro \
  -v /etc:/etc:ro \
  --label docker_bench_security \
  docker/docker-bench-security 2>&1 | tee docker-bench-report.txt

# View report
cat docker-bench-report.txt

# Expected WARNINGS:
# Running as root
# No USER specified
# Privileged container
# Docker socket mounted
# Hardcoded secrets in environment


# ─────────────────────────────────────────────────────────────
# STEP 11 — OWASP ZAP (DAST)
# ─────────────────────────────────────────────────────────────

# Make sure app is running at http://localhost:5000

# Baseline scan (passive)
docker run -t zaproxy/zap-stable \
  zap-baseline.py \
  -t http://host.docker.internal:5000 \
  -r zap-baseline-report.html \
  -J zap-baseline-report.json

# Full active scan
docker run -t zaproxy/zap-stable \
  zap-full-scan.py \
  -t http://host.docker.internal:5000 \
  -r zap-full-report.html \
  -J zap-full-report.json

# API scan (using the app's endpoints)
docker run -t zaproxy/zap-stable \
  zap-api-scan.py \
  -t http://host.docker.internal:5000 \
  -f openapi \
  -r zap-api-report.html

# Open report
open zap-full-report.html

# Expected findings:
# SQL Injection on /api/users
# XSS on /api/search
# Path Traversal on /api/file
# Command Injection on /api/cmd
# Open Redirect on /api/redirect
# Missing security headers
# Information disclosure


# ─────────────────────────────────────────────────────────────
# STEP 12 — NIKTO (Web Server Scanner)
# ─────────────────────────────────────────────────────────────

# Install Nikto
apt-get install nikto     # or: brew install nikto

# Run scan
nikto -h http://localhost:5000 -o nikto-report.html -Format htm
nikto -h http://localhost:5000 -o nikto-report.txt

# View report
cat nikto-report.txt

# Expected findings:
# Missing X-Frame-Options header
# Missing X-XSS-Protection header
# Missing Content-Security-Policy
# Debug mode enabled
# Interesting files/directories
# Server version disclosure


# ─────────────────────────────────────────────────────────────
# STEP 13 — OWASP API SECURITY TESTING
# ─────────────────────────────────────────────────────────────

# Install Newman (Postman CLI)
npm install -g newman

# Test each OWASP API Top 10 vulnerability manually:

# API1 - Broken Object Level Authorization
curl "http://localhost:5000/api/users?id=1"
curl "http://localhost:5000/api/users?id=2"     # Access another user's data

# API2 - Broken Authentication
curl -X POST http://localhost:5000/api/login \
  -H "Content-Type: application/json" \
  -d '{"username": "admin", "password": "admin123"}'

# API3 - Excessive Data Exposure
curl "http://localhost:5000/api/products"       # Returns server env vars!

# API5 - Broken Function Level Authorization
curl "http://localhost:5000/api/admin"          # Admin with no auth

# API6 - Mass Assignment
curl -X POST http://localhost:5000/api/login \
  -H "Content-Type: application/json" \
  -d '{"username": "admin", "password": "admin123", "role": "admin"}'

# API7 - Security Misconfiguration
curl "http://localhost:5000/health"             # Exposes debug info

# API8 - Injection
curl "http://localhost:5000/api/users?id=1 OR 1=1--"     # SQL injection
curl "http://localhost:5000/api/search?q=<script>alert(1)</script>"  # XSS

# API9 - Improper Inventory Management
curl "http://localhost:5000/api/cmd" \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"cmd": "ls -la"}'                        # Command injection

# Log all findings


# ─────────────────────────────────────────────────────────────
# STEP 14 — CHECKOV (IaC Security)
# ─────────────────────────────────────────────────────────────

pip install checkov

# Scan Terraform files
checkov -d ./terraform --output cli --output json --output-file-path ./reports/

# Scan Docker files
checkov -f Dockerfile --output cli

# Scan Docker Compose
checkov -f docker-compose.yml --output cli

# Scan all at once
checkov -d . --output cli --output json --output-file-path ./reports/checkov/

# View report
cat reports/checkov/results_json.json | python3 -m json.tool

# Expected findings:
# CKV_AWS_20  - S3 bucket public ACL
# CKV_AWS_17  - RDS not encrypted
# CKV_AWS_24  - Security group SSH open to world
# CKV_AWS_8   - EBS volume not encrypted
# CKV_AWS_126 - EC2 monitoring disabled
# CKV_AWS_40  - IAM admin policy attached
# CKV2_AWS_12 - VPC flow logs not enabled
# CKV_AWS_36  - CloudTrail log validation disabled
# CKV_AWS_67  - CloudTrail not multi-region
# CKV_DOCKER_2 - No USER in Dockerfile
# CKV_DOCKER_7 - Latest tag used in FROM


# ─────────────────────────────────────────────────────────────
# STEP 15 — TFSEC (Terraform Security)
# ─────────────────────────────────────────────────────────────

# Install TFSec
wget https://github.com/aquasecurity/tfsec/releases/download/v1.28.1/tfsec-linux-amd64
chmod +x tfsec-linux-amd64
sudo mv tfsec-linux-amd64 /usr/local/bin/tfsec

# Scan Terraform
tfsec ./terraform

# With JSON output
tfsec ./terraform --format json > tfsec-report.json

# Show only HIGH and CRITICAL
tfsec ./terraform --minimum-severity HIGH

# View report
cat tfsec-report.json | python3 -m json.tool

# Expected findings:
# aws-s3-enable-bucket-encryption
# aws-s3-enable-bucket-logging
# aws-ec2-no-public-ingress-sgr
# aws-ec2-require-vpc-flow-logs
# aws-rds-enable-performance-insights
# aws-iam-no-policy-wildcards
# aws-cloudtrail-enable-all-regions


# ─────────────────────────────────────────────────────────────
# GENERATE FINAL SECURITY REPORT
# ─────────────────────────────────────────────────────────────

mkdir -p security-reports

echo "=== SECURITY SCAN SUMMARY ===" > security-reports/summary.txt
echo "Date: $(date)" >> security-reports/summary.txt
echo "" >> security-reports/summary.txt

echo "1. GitLeaks - Secret Scanning" >> security-reports/summary.txt
cat gitleaks-report.json | python3 -c "import json,sys; d=json.load(sys.stdin); print(f'   Secrets Found: {len(d)}')" >> security-reports/summary.txt

echo "2. Bandit - Python SAST" >> security-reports/summary.txt
cat bandit-report.json | python3 -c "import json,sys; d=json.load(sys.stdin); r=d['results']; print(f'   Issues Found: {len(r)}')" >> security-reports/summary.txt

echo "3. All reports saved in: security-reports/" >> security-reports/summary.txt
cat security-reports/summary.txt
