# ============================================================
# VULNERABLE DOCKERFILE - For DevSecOps Practice
# Contains intentional security issues for Trivy scanning
# ============================================================

# VULNERABILITY 1: Using latest tag (unpinned version)
FROM python:3.9

# VULNERABILITY 2: Running as root (no USER directive)
# Should be: RUN useradd -r appuser && USER appuser

# VULNERABILITY 3: Hardcoded secrets in ENV
ENV SECRET_KEY="super_secret_key_12345"
ENV DB_PASSWORD="admin123"
ENV AWS_ACCESS_KEY_ID="AKIAIOSFODNN7EXAMPLE"
ENV AWS_SECRET_ACCESS_KEY="wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
ENV API_KEY="sk-proj-abc123xyz789secretkey"
ENV FLASK_ENV="development"
ENV FLASK_DEBUG="1"

WORKDIR /app

# VULNERABILITY 4: Copying everything including .git, .env files
COPY . .

# VULNERABILITY 5: Using pip without --no-cache-dir
RUN pip install -r requirements.txt

# VULNERABILITY 6: Not pinning package versions in system packages
RUN apt-get update && apt-get install -y \
    curl \
    wget \
    netcat \
    nmap \
    && rm -rf /var/lib/apt/lists/*

# VULNERABILITY 7: Exposing unnecessary port
EXPOSE 5000
EXPOSE 22
EXPOSE 3306

# VULNERABILITY 8: Running as root
# VULNERABILITY 9: No health check defined properly
HEALTHCHECK --interval=30s --timeout=3s \
    CMD curl -f http://localhost:5000/health || exit 1

# VULNERABILITY 10: Using shell form (not exec form)
CMD python app.py
