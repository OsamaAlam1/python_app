# Vulnerable Flask App — DevSecOps Practice

## WARNING
This application contains INTENTIONAL security vulnerabilities.
DO NOT deploy in production. For security testing practice only.

## Vulnerability Map

| # | Vulnerability | Location | Tool to Detect |
|---|---|---|---|
| 1 | Hardcoded AWS Keys | app.py, .env | GitLeaks, Bandit |
| 2 | Hardcoded JWT Secret | app.py, .env | GitLeaks, Semgrep |
| 3 | Flask Debug Mode ON | app.py | Bandit, ZAP, Nikto |
| 4 | SQL Injection | /api/users | ZAP, Bandit, SonarQube |
| 5 | XSS | /api/search | ZAP, SonarQube |
| 6 | Command Injection | /api/cmd | Bandit, Semgrep |
| 7 | Path Traversal | /api/file | ZAP, Bandit |
| 8 | Insecure Deserialization | /api/deserialize | Bandit |
| 9 | SSRF | /api/ssrf | ZAP, Semgrep |
| 10 | Open Redirect | /api/redirect | ZAP, Nikto |
| 11 | Broken Auth (MD5) | /api/login | Bandit, SonarQube |
| 12 | Sensitive Data Exposure | /api/products | ZAP |
| 13 | No Access Control | /api/admin | ZAP |
| 14 | XXE | /api/xml | ZAP |
| 15 | Vulnerable Dependencies | requirements.txt | Snyk, OWASP DC |
| 16 | S3 Public ACL | terraform/main.tf | Checkov, TFSec |
| 17 | RDS Not Encrypted | terraform/main.tf | Checkov, TFSec |
| 18 | Security Group 0.0.0.0 | terraform/main.tf | Checkov, TFSec |
| 19 | Docker Run as Root | Dockerfile | Trivy, Docker Bench |
| 20 | Secrets in Dockerfile | Dockerfile | GitLeaks, Trivy |

## Quick Start

```bash
# Install dependencies
pip install -r requirements.txt

# Run the app
python app.py

# App runs at: http://localhost:5000
```

## Run All Security Tools

```bash
chmod +x SECURITY-TESTING-GUIDE.sh
# Follow steps in the guide
```
