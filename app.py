from flask import Flask, render_template_string, request, redirect, url_for, session, flash
import oracledb

app = Flask(__name__)
app.secret_key = 'super_secret_key'

# --- DATABASE CONFIG ---
DB_USER = "school_admin"
DB_PASS = "Password123"  # <--- CHANGE THIS TO YOUR ACTUAL PASSWORD
DB_DSN = "192.168.56.1:1521/XEPDB1"

def get_db_connection():
    return oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN)

# --- HTML TEMPLATES ---
BASE_HEAD = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Rwanda School System</title>
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
    <style>
        body { background-color: #f4f7f6; font-family: 'Segoe UI', sans-serif; }
        .navbar { background: linear-gradient(90deg, #1e3c72 0%, #2a5298 100%); }
        .navbar-brand { color: white !important; font-weight: bold; }
        .card { border-radius: 15px; box-shadow: 0 4px 6px rgba(0,0,0,0.1); }
        .btn-custom { background-color: #2a5298; color: white; border: none; }
        .btn-custom:hover { background-color: #1e3c72; color: white; }
    </style>
</head>
<body>
"""

NAVBAR = """
<nav class="navbar navbar-expand-lg navbar-dark mb-4">
  <div class="container">
    <a class="navbar-brand" href="/dashboard">🏫 Rwanda School System</a>
    <div class="d-flex">
      <a href="/logout" class="btn btn-outline-light btn-sm">Logout</a>
    </div>
  </div>
</nav>
"""

LOGIN_HTML = BASE_HEAD + """
<div class="container d-flex justify-content-center align-items-center" style="height: 100vh;">
    <div class="card p-5" style="width: 400px;">
        <div class="text-center mb-4">
            <h3 class="fw-bold" style="color: #1e3c72;">Dropout Early-Warning System</h3>
            <p class="text-muted">Sign in to your account</p>
        </div>
        <form method="POST">
            <div class="mb-3">
                <label class="form-label">User ID</label>
                <input type="number" name="user_id" class="form-control" required placeholder="Enter User ID">
            </div>
            <button type="submit" class="btn btn-custom w-100 py-2">Login</button>
        </form>
        {% if error %}<div class="alert alert-danger mt-3 text-center">{{ error }}</div>{% endif %}
    </div>
</div>
</body>
</html>
"""

DASHBOARD_HTML = BASE_HEAD + NAVBAR + """
<div class="container">
    <h2 class="fw-bold mb-4" style="color: #1e3c72;">System Dashboard</h2>
    
    <!-- Flash Messages -->
    {% with messages = get_flashed_messages(with_categories=true) %}
      {% if messages %}
        {% for category, message in messages %}
          <div class="alert alert-{{ category }} alert-dismissible fade show" role="alert">
            {{ message }}
            <button type="button" class="btn-close" data-bs-dismiss="alert"></button>
          </div>
        {% endfor %}
      {% endif %}
    {% endwith %}

    <div class="row g-4">
        <!-- Register Student -->
        <div class="col-md-6">
            <div class="card p-4 h-100">
                <h4 class="fw-bold text-primary">➕ Register Student</h4>
                <p class="text-muted small">This calls the PL/SQL rule to check school capacity before inserting.</p>
                <form action="/register_student" method="POST">
                    <input type="number" name="school_id" class="form-control mb-2" placeholder="School ID (e.g., 1)" required>
                    <input type="text" name="fname" class="form-control mb-2" placeholder="First Name" required>
                    <input type="text" name="lname" class="form-control mb-2" placeholder="Last Name" required>
                    <button type="submit" class="btn btn-custom w-100">Register</button>
                </form>
            </div>
        </div>

        <!-- Record Attendance -->
        <div class="col-md-6">
            <div class="card p-4 h-100">
                <h4 class="fw-bold text-warning">📝 Record Attendance</h4>
                <p class="text-muted small">This will fire the Compound Trigger to check for dropout risk.</p>
                <form action="/record_attendance" method="POST">
                    <input type="number" name="enrolment_id" class="form-control mb-2" placeholder="Enrolment ID (e.g., 1)" required>
                    <select name="status" class="form-select mb-2">
                        <option value="Present">Present</option>
                        <option value="Absent">Absent</option>
                    </select>
                    <button type="submit" class="btn btn-warning w-100 text-white">Save Attendance</button>
                </form>
            </div>
        </div>

        <!-- View Data -->
        <div class="col-md-6 mt-4">
            <div class="card p-4 h-100">
                <h4 class="fw-bold text-success">📊 View Data</h4>
                <a href="/students" class="btn btn-outline-success mb-2">View All Students</a>
                <a href="/alerts" class="btn btn-outline-danger">View Dropout Alerts</a>
            </div>
        </div>
    </div>
</div>
</body>
</html>
"""

STUDENTS_HTML = BASE_HEAD + NAVBAR + """
<div class="container">
    <div class="card p-4">
        <h3 class="fw-bold mb-4">Registered Students</h3>
        <table class="table table-hover table-bordered">
            <thead class="table-dark"><tr><th>ID</th><th>First Name</th><th>Last Name</th><th>Status</th></tr></thead>
            <tbody>
                {% for s in students %}
                <tr><td>{{ s[0] }}</td><td>{{ s[1] }}</td><td>{{ s[2] }}</td>
                    <td><span class="badge bg-{{ 'success' if s[3]=='Active' else 'danger' }}">{{ s[3] }}</span></td></tr>
                {% endfor %}
            </tbody>
        </table>
        <a href="/dashboard" class="btn btn-secondary mt-3">Back</a>
    </div>
</div></body></html>
"""

ALERTS_HTML = BASE_HEAD + NAVBAR + """
<div class="container">
    <div class="card p-4">
        <h3 class="fw-bold text-danger mb-4">Dropout Risk Alerts</h3>
        <table class="table table-striped table-bordered">
            <thead class="table-danger"><tr><th>Student Name</th><th>School</th><th>Reason</th></tr></thead>
            <tbody>
                {% for a in alerts %}
                <tr><td>{{ a[0] }}</td><td>{{ a[1] }}</td><td class="text-danger">{{ a[2] }}</td></tr>
                {% endfor %}
            </tbody>
        </table>
        <a href="/dashboard" class="btn btn-secondary mt-3">Back</a>
    </div>
</div></body></html>
"""

# --- ROUTES ---
@app.route('/', methods=['GET', 'POST'])
def login():
    error = None
    if request.method == 'POST':
        user_id = request.form['user_id']
        try:
            conn = get_db_connection()
            cursor = conn.cursor()
            cursor.execute("BEGIN pkg_auth.check_access(:1, 'Data Clerk'); END;", [user_id])
            session['user_id'] = user_id
            return redirect(url_for('dashboard'))
        except oracledb.DatabaseError as e:
            error_obj = e.args[0]
            error = "Access Denied: Incorrect role or inactive account." if error_obj.code == 20001 else f"Error: {error_obj.message}"
        finally:
            if 'conn' in locals() and conn: conn.close()
    return render_template_string(LOGIN_HTML, error=error)

@app.route('/dashboard')
def dashboard():
    if 'user_id' not in session: return redirect(url_for('login'))
    return render_template_string(DASHBOARD_HTML, user_id=session['user_id'])

# --- ACTION ROUTES (Writing to Database) ---
@app.route('/register_student', methods=['POST'])
def register_student():
    if 'user_id' not in session: return redirect(url_for('login'))
    school_id = request.form['school_id']
    fname = request.form['fname']
    lname = request.form['lname']
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        # Calling your PL/SQL package directly!
        cursor.execute("BEGIN pkg_school_management.register_student(:1, :2, :3, :4); END;", 
                       [session['user_id'], school_id, fname, lname])
        conn.commit()
        flash(f"Student {fname} {lname} registered successfully!", "success")
    except oracledb.DatabaseError as e:
        error_msg = e.args[0].message
        flash(f"Database Rule Blocked: {error_msg}", "danger")
    finally:
        if 'conn' in locals() and conn: conn.close()
    return redirect(url_for('dashboard'))

@app.route('/record_attendance', methods=['POST'])
def record_attendance():
    if 'user_id' not in session: return redirect(url_for('login'))
    enr_id = request.form['enrolment_id']
    status = request.form['status']
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        cursor.execute("INSERT INTO attendance (enrolment_id, attendance_date, status) VALUES (:1, SYSDATE, :2)", [enr_id, status])
        conn.commit()
        flash(f"Attendance recorded as {status}. Triggers fired successfully.", "success")
    except oracledb.DatabaseError as e:
        flash(f"Error saving attendance: {e.args[0].message}", "danger")
    finally:
        if 'conn' in locals() and conn: conn.close()
    return redirect(url_for('dashboard'))

@app.route('/students')
def students():
    if 'user_id' not in session: return redirect(url_for('login'))
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT student_id, first_name, last_name, status FROM students WHERE ROWNUM <= 50 ORDER BY student_id DESC")
    students = cursor.fetchall()
    conn.close()
    return render_template_string(STUDENTS_HTML, students=students)

@app.route('/alerts')
def alerts():
    if 'user_id' not in session: return redirect(url_for('login'))
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT student_name, school_name, reason FROM v_dropout_risk_overview WHERE alert_status = 'Open' AND ROWNUM <= 50")
    alerts = cursor.fetchall()
    conn.close()
    return render_template_string(ALERTS_HTML, alerts=alerts)

@app.route('/logout')
def logout():
    session.pop('user_id', None)
    return redirect(url_for('login'))

if __name__ == '__main__':
    app.run(debug=True)