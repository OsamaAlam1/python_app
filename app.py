# ============================================================
# VULNERABLE PYTHON FLASK APPLICATION
# Purpose: DevSecOps Security Testing Practice
# WARNING: This app contains INTENTIONAL vulnerabilities
#          DO NOT deploy in production
# ============================================================

from flask import Flask, request, jsonify, render_template_string, redirect
import sqlite3
import os
import subprocess
import pickle
import hashlib
import jwt
import requests
import logging

app = Flask(__name__)

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 1: Hardcoded Secrets (GitLeaks, Bandit, Semgrep)
# ─────────────────────────────────────────────────────────────
SECRET_KEY        = "super_secret_key_12345"          # hardcoded secret
JWT_SECRET        = "jwt_secret_dont_share"            # hardcoded JWT secret
AWS_ACCESS_KEY    = "AKIAIOSFODNN7EXAMPLE"             # hardcoded AWS key
AWS_SECRET_KEY    = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
DB_PASSWORD       = "admin123"                         # hardcoded DB password
API_KEY           = "sk-proj-abc123xyz789secretkey"    # hardcoded API key
GITHUB_TOKEN      = "ghp_abcdefghijklmnopqrstuvwxyz123456"

app.config['SECRET_KEY'] = SECRET_KEY
app.config['DEBUG'] = True    # VULNERABILITY 2: Debug mode ON

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 3: Insecure Logging (Bandit, SonarQube)
# ─────────────────────────────────────────────────────────────
logging.basicConfig(level=logging.DEBUG)
logger = logging.getLogger(__name__)


def get_db():
    """Get database connection"""
    # VULNERABILITY 4: Database stored in world-readable path
    conn = sqlite3.connect('/tmp/users.db')
    return conn


def init_db():
    """Initialize the database with sample data"""
    conn = get_db()
    cursor = conn.cursor()

    cursor.execute('''
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY,
            username TEXT,
            password TEXT,
            email TEXT,
            role TEXT,
            credit_card TEXT
        )
    ''')

    cursor.execute('''
        CREATE TABLE IF NOT EXISTS products (
            id INTEGER PRIMARY KEY,
            name TEXT,
            price REAL,
            description TEXT
        )
    ''')

    # Insert sample data
    # VULNERABILITY 5: Plaintext passwords stored in DB
    cursor.execute("INSERT OR IGNORE INTO users VALUES (1,'admin','admin123','admin@company.com','admin','4111111111111111')")
    cursor.execute("INSERT OR IGNORE INTO users VALUES (2,'alice','password','alice@company.com','user','4222222222222222')")
    cursor.execute("INSERT OR IGNORE INTO users VALUES (3,'bob','123456','bob@company.com','user','4333333333333333')")
    cursor.execute("INSERT OR IGNORE INTO products VALUES (1,'Laptop',999.99,'Gaming Laptop')")
    cursor.execute("INSERT OR IGNORE INTO products VALUES (2,'Phone',499.99,'Smartphone')")

    conn.commit()
    conn.close()


# ─────────────────────────────────────────────────────────────
# MAIN PAGE
# ─────────────────────────────────────────────────────────────
@app.route('/')
def index():
    html = """
    <!DOCTYPE html>
    <html>
    <head>
        <title>Vulnerable App - DevSecOps Practice</title>
        <style>
            body { font-family: Arial; background: #1a1a2e; color: white;
                   display: flex; align-items: center; justify-content: center;
                   min-height: 100vh; margin: 0; }
            .card { background: #16213e; border-radius: 12px; padding: 40px;
                    max-width: 700px; width: 90%; }
            h1 { color: #e94560; }
            .vuln { background: #0f3460; border-radius: 8px; padding: 12px;
                    margin: 8px 0; border-left: 4px solid #e94560; }
            .endpoint { color: #4ecca3; font-family: monospace; }
            a { color: #4ecca3; }
        </style>
    </head>
    <body>
        <div class="card">
            <h1>🔓 Vulnerable Flask App</h1>
            <p>DevSecOps Security Testing Practice Application</p>
            <h3>Available Endpoints:</h3>
            <div class="vuln">
                <span class="endpoint">GET /api/users?id=1</span>
                — SQL Injection vulnerable
            </div>
            <div class="vuln">
                <span class="endpoint">POST /api/login</span>
                — Weak authentication
            </div>
            <div class="vuln">
                <span class="endpoint">GET /api/search?q=test</span>
                — XSS vulnerable
            </div>
            <div class="vuln">
                <span class="endpoint">POST /api/cmd</span>
                — Command injection
            </div>
            <div class="vuln">
                <span class="endpoint">GET /api/file?path=/etc/passwd</span>
                — Path traversal
            </div>
            <div class="vuln">
                <span class="endpoint">POST /api/deserialize</span>
                — Insecure deserialization
            </div>
            <div class="vuln">
                <span class="endpoint">GET /api/redirect?url=http://evil.com</span>
                — Open redirect
            </div>
            <div class="vuln">
                <span class="endpoint">GET /api/products</span>
                — No auth, data exposure
            </div>
            <div class="vuln">
                <span class="endpoint">GET /api/ssrf?url=http://target.com</span>
                — SSRF vulnerable
            </div>
            <div class="vuln">
                <span class="endpoint">GET /health</span>
                — Health check
            </div>
        </div>
    </body>
    </html>
    """
    return html


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 6: SQL Injection (Bandit, SonarQube, ZAP)
# ─────────────────────────────────────────────────────────────
@app.route('/api/users', methods=['GET'])
def get_user():
    """
    SQL INJECTION VULNERABLE ENDPOINT
    Test: /api/users?id=1 OR 1=1--
    """
    user_id = request.args.get('id', '1')

    conn = get_db()
    cursor = conn.cursor()

    # VULNERABLE: Direct string concatenation in SQL query
    query = "SELECT id, username, email, role, credit_card FROM users WHERE id = " + user_id
    logger.debug(f"Executing query: {query}")  # logs the raw query

    try:
        cursor.execute(query)   # NO parameterization!
        result = cursor.fetchall()
        conn.close()

        users = []
        for row in result:
            users.append({
                'id': row[0],
                'username': row[1],
                'email': row[2],
                'role': row[3],
                'credit_card': row[4]  # VULNERABILITY: Exposing credit card
            })

        return jsonify({'users': users, 'query': query})  # exposes SQL query

    except Exception as e:
        return jsonify({'error': str(e), 'query': query}), 500  # exposes error details


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 7: Weak Authentication (Bandit, SonarQube)
# ─────────────────────────────────────────────────────────────
@app.route('/api/login', methods=['POST'])
def login():
    """
    WEAK AUTHENTICATION ENDPOINT
    - MD5 password hashing
    - No rate limiting
    - JWT with weak secret
    - No input validation
    """
    data = request.json or {}
    username = data.get('username', '')
    password = data.get('password', '')

    # VULNERABILITY: MD5 for password hashing (broken hash)
    hashed = hashlib.md5(password.encode()).hexdigest()

    # Log sensitive data (bad practice)
    logger.info(f"Login attempt: username={username} password={password}")

    conn = get_db()
    cursor = conn.cursor()

    # VULNERABILITY: SQL injection possible here too
    cursor.execute(f"SELECT * FROM users WHERE username='{username}'")
    user = cursor.fetchone()
    conn.close()

    if user:
        # VULNERABILITY: Comparing plaintext password
        if user[2] == password:
            # VULNERABILITY: Weak JWT - algorithm none possible
            token = jwt.encode(
                {'user_id': user[0], 'role': user[4], 'username': user[1]},
                JWT_SECRET,
                algorithm='HS256'
            )
            return jsonify({
                'token': token,
                'user': {
                    'id': user[0],
                    'username': user[1],
                    'email': user[2],         # exposes password
                    'credit_card': user[5]    # exposes CC number
                }
            })

    return jsonify({'error': 'Invalid credentials'}), 401


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 8: XSS - Cross Site Scripting (ZAP, Nikto)
# ─────────────────────────────────────────────────────────────
@app.route('/api/search', methods=['GET'])
def search():
    """
    XSS VULNERABLE ENDPOINT
    Test: /api/search?q=<script>alert('XSS')</script>
    """
    query = request.args.get('q', '')

    # VULNERABILITY: User input directly rendered without sanitization
    html = f"""
    <html>
    <body>
        <h1>Search Results for: {query}</h1>
        <p>You searched for: {query}</p>
    </body>
    </html>
    """
    # render_template_string with user input = XSS
    return render_template_string(html)


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 9: Command Injection (Bandit, Semgrep)
# ─────────────────────────────────────────────────────────────
@app.route('/api/cmd', methods=['POST'])
def execute_command():
    """
    COMMAND INJECTION VULNERABLE ENDPOINT
    Test: {"cmd": "ls; cat /etc/passwd"}
    """
    data = request.json or {}
    cmd = data.get('cmd', 'ls')

    # VULNERABILITY: shell=True with user input
    result = subprocess.run(
        cmd,
        shell=True,          # VERY DANGEROUS
        capture_output=True,
        text=True,
        timeout=10
    )

    # VULNERABILITY: Returning full command output
    return jsonify({
        'command': cmd,
        'stdout': result.stdout,
        'stderr': result.stderr,
        'returncode': result.returncode
    })


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 10: Path Traversal (Bandit, ZAP)
# ─────────────────────────────────────────────────────────────
@app.route('/api/file', methods=['GET'])
def read_file():
    """
    PATH TRAVERSAL VULNERABLE ENDPOINT
    Test: /api/file?path=../../etc/passwd
    Test: /api/file?path=/etc/shadow
    """
    file_path = request.args.get('path', 'readme.txt')

    # VULNERABILITY: No path sanitization
    try:
        with open(file_path, 'r') as f:    # reads ANY file on server
            content = f.read()
        return jsonify({'path': file_path, 'content': content})
    except Exception as e:
        return jsonify({'error': str(e), 'path': file_path}), 404


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 11: Insecure Deserialization (Bandit)
# ─────────────────────────────────────────────────────────────
@app.route('/api/deserialize', methods=['POST'])
def deserialize():
    """
    INSECURE DESERIALIZATION ENDPOINT
    Can lead to Remote Code Execution (RCE)
    """
    import base64
    data = request.json or {}
    serialized = data.get('data', '')

    try:
        # VULNERABILITY: pickle.loads on user input = RCE
        decoded = base64.b64decode(serialized)
        obj = pickle.loads(decoded)    # EXTREMELY DANGEROUS
        return jsonify({'result': str(obj)})
    except Exception as e:
        return jsonify({'error': str(e)}), 400


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 12: Open Redirect (ZAP, Nikto)
# ─────────────────────────────────────────────────────────────
@app.route('/api/redirect', methods=['GET'])
def open_redirect():
    """
    OPEN REDIRECT ENDPOINT
    Test: /api/redirect?url=http://evil.com/phishing
    """
    url = request.args.get('url', '/')

    # VULNERABILITY: No URL validation - redirects anywhere
    return redirect(url)


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 13: SSRF (Bandit, ZAP)
# ─────────────────────────────────────────────────────────────
@app.route('/api/ssrf', methods=['GET'])
def ssrf():
    """
    SSRF - SERVER SIDE REQUEST FORGERY
    Test: /api/ssrf?url=http://169.254.169.254/latest/meta-data/
    (fetches AWS metadata from within the server)
    """
    target_url = request.args.get('url', 'http://example.com')

    # VULNERABILITY: Makes HTTP requests to any URL including internal
    try:
        response = requests.get(
            target_url,
            timeout=5,
            verify=False    # VULNERABILITY: SSL verification disabled
        )
        return jsonify({
            'url': target_url,
            'status': response.status_code,
            'content': response.text[:1000]
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 14: Broken Access Control (No Auth Check)
# ─────────────────────────────────────────────────────────────
@app.route('/api/products', methods=['GET'])
def get_products():
    """
    NO AUTHENTICATION REQUIRED
    Returns all products with no auth check
    """
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM products")
    products = cursor.fetchall()
    conn.close()

    return jsonify({
        'products': products,
        'server_info': {
            'os': os.name,
            'cwd': os.getcwd(),       # VULNERABILITY: Exposes server path
            'env': dict(os.environ)   # VULNERABILITY: Exposes ALL env vars
        }
    })


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 15: Information Disclosure (Bandit)
# ─────────────────────────────────────────────────────────────
@app.route('/api/admin', methods=['GET'])
def admin_panel():
    """
    ADMIN ENDPOINT WITH NO AUTHENTICATION
    """
    token = request.headers.get('Authorization', '')

    # VULNERABILITY: Weak token check
    if token == 'Bearer ' + SECRET_KEY:
        conn = get_db()
        cursor = conn.cursor()
        cursor.execute("SELECT * FROM users")    # dumps ALL user data
        users = cursor.fetchall()
        conn.close()
        return jsonify({'all_users': users, 'aws_key': AWS_ACCESS_KEY})

    # VULNERABILITY: Reveals that admin endpoint exists
    return jsonify({'error': 'Unauthorized', 'hint': 'Try using the SECRET_KEY'}), 401


# ─────────────────────────────────────────────────────────────
# HEALTH CHECK
# ─────────────────────────────────────────────────────────────
@app.route('/health', methods=['GET'])
def health():
    return jsonify({
        'status': 'healthy',
        'debug': app.config['DEBUG'],        # exposes debug mode
        'secret_key': SECRET_KEY[:5] + '...' # partially exposes secret
    })


# ─────────────────────────────────────────────────────────────
# VULNERABILITY 16: XXE - XML External Entity
# ─────────────────────────────────────────────────────────────
@app.route('/api/xml', methods=['POST'])
def parse_xml():
    """
    XXE VULNERABLE ENDPOINT
    """
    import xml.etree.ElementTree as ET
    data = request.data

    try:
        # VULNERABILITY: Parses XML without disabling external entities
        tree = ET.fromstring(data)
        return jsonify({'result': ET.tostring(tree).decode()})
    except Exception as e:
        return jsonify({'error': str(e)}), 400


if __name__ == '__main__':
    init_db()
    # VULNERABILITY: Running on all interfaces with debug mode
    app.run(
        host='0.0.0.0',     # listens on all interfaces
        port=5000,
        debug=True,          # debug mode exposes stack traces
        threaded=True
    )
