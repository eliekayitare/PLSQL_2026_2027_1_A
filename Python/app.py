from flask import Flask, render_template_string, request, redirect, url_for, session, flash
import oracledb
from ai_assistant import ask_ai

app = Flask(__name__)
app.secret_key = 'rwanda_school_demo_secret'

DB_USER = "school_admin"
DB_PASS = "Password123"
DB_DSN = "localhost:1521/FREEPDB1"

def get_db_connection():
    return oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN)

SHELL = """
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Rwanda School System</title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.11.3/font/bootstrap-icons.css" rel="stylesheet">
<style>
:root{--navy:#101b35;--navy2:#172644;--teal:#20b8a6;--bg:#f4f7fb;--muted:#8792a5}
body{background:var(--bg);font-family:Inter,'Segoe UI',sans-serif;color:#24314a}
.sidebar{position:fixed;inset:0 auto 0 0;width:250px;background:var(--navy);padding:26px 17px;color:white;z-index:10}
.brand{font-size:18px;font-weight:800;padding:8px 12px 32px;display:flex;gap:12px;align-items:center}
.brand-icon{background:var(--teal);width:38px;height:38px;border-radius:12px;display:grid;place-items:center;color:#10233c}
.nav-label{font-size:10px;letter-spacing:1.7px;color:#71809d;padding:15px 13px 8px;font-weight:700}
.side-link{display:flex;align-items:center;gap:13px;padding:12px 14px;color:#b8c4d8;text-decoration:none;border-radius:10px;margin:4px 0;font-size:13px;font-weight:600}
.side-link:hover,.side-link.active{background:#243755;color:white}
.side-link.active{border-left:3px solid var(--teal)}
.side-link i{font-size:17px}
.profile{position:absolute;bottom:22px;left:18px;right:18px;border-top:1px solid #30405d;padding:18px 5px 0;display:flex;gap:10px;align-items:center}
.avatar{width:37px;height:37px;border-radius:50%;background:#d7f5ef;color:#137f72;display:grid;place-items:center;font-weight:800}
.main{margin-left:250px;padding:30px 36px}
.topbar{display:flex;justify-content:space-between;align-items:center;margin-bottom:30px}
.eyebrow{font-size:11px;color:var(--muted);letter-spacing:1.3px;font-weight:700}
h2{font-weight:800;letter-spacing:-.7px;color:#17243d}
.cardx{background:white;border:1px solid #e9edf4;border-radius:16px;padding:22px;box-shadow:0 5px 20px rgba(30,48,80,.035);height:100%}
.stat{display:flex;justify-content:space-between;align-items:center}
.stat-icon{width:45px;height:45px;border-radius:13px;display:grid;place-items:center;font-size:20px}
.stat-number{font-size:29px;font-weight:800;margin-top:12px;color:#17243d}
.stat-label{font-size:12px;color:var(--muted);font-weight:600}
.section-title{font-size:16px;font-weight:800;color:#17243d}
.subtext{font-size:12px;color:var(--muted)}
.form-control,.form-select{padding:11px 13px;border-radius:9px;border-color:#e2e8f0;font-size:13px}
.form-label{font-size:12px;font-weight:700;color:#526078}
.btn-teal{background:var(--teal);color:#062b32;border:0;font-weight:800;padding:11px 17px;border-radius:9px}
.btn-teal:hover{background:#16a794;color:#062b32}
.table{font-size:13px}
.table thead th{font-size:11px;color:#7d899e;text-transform:uppercase;letter-spacing:.6px;border-bottom:1px solid #e9edf4}
.table td{padding:14px 10px;vertical-align:middle}
.badge-soft{background:#e3f8f3;color:#148573;padding:7px 10px;border-radius:20px}
.alert-soft{background:#fff0ed;color:#c65343;padding:7px 10px;border-radius:20px}
@media(max-width:800px){.sidebar{width:70px;padding:20px 8px}.brand{font-size:0;padding:5px}.brand-icon{font-size:18px}.side-link{justify-content:center;font-size:0}.side-link i{font-size:20px}.nav-label,.profile span,.profile .avatar{display:none}.main{margin-left:70px;padding:20px 14px}}
</style>
</head>
<body>
<aside class="sidebar">
 <div class="brand"><span class="brand-icon"><i class="bi bi-mortarboard-fill"></i></span> RWANDA SCHOOL</div>
 <div class="nav-label">MAIN MENU</div>
 <a class="side-link {{ 'active' if active=='dashboard' else '' }}" href="/dashboard"><i class="bi bi-grid-1x2"></i> Dashboard</a>
 <a class="side-link {{ 'active' if active=='students' else '' }}" href="/students"><i class="bi bi-people"></i> Students</a>
 <a class="side-link" href="/dashboard#attendance"><i class="bi bi-calendar-check"></i> Attendance</a>
 <a class="side-link {{ 'active' if active=='alerts' else '' }}" href="/alerts"><i class="bi bi-exclamation-triangle"></i> Dropout Alerts</a>
 <div class="nav-label">SYSTEM</div>
 {% if role in ['Admin', 'District Education Officer'] %}
 <a class="side-link" href="/analytics"><i class="bi bi-graph-up-arrow"></i> Analytics</a>
 {% endif %}
 <a class="side-link {{ 'active' if active=='ai_assistant' else '' }}" href="/ai-assistant"><i class="bi bi-robot"></i> AI Assistant</a>
 <a class="side-link" href="/logout"><i class="bi bi-box-arrow-left"></i> Sign out</a>
 <div class="profile"><div class="avatar">{{ username[:1]|upper }}</div><div><div style="font-size:12px;font-weight:700">{{ username }}</div><div style="font-size:10px;color:#91a0b8">{{ role }}</div></div></div>
</aside>
<main class="main">
 <div class="topbar"><div><div class="eyebrow">RWANDA EDUCATION MANAGEMENT</div><div style="font-size:13px;color:#8792a5;margin-top:5px">School Performance & Early-Warning Platform</div></div><div class="text-end"><span class="badge rounded-pill text-bg-light p-2"><i class="bi bi-circle-fill text-success me-1" style="font-size:8px"></i> System Online</span></div></div>
 {% with messages=get_flashed_messages(with_categories=true) %}
 {% for category,message in messages %}<div class="alert alert-{{category}} alert-dismissible fade show">{{message}}<button class="btn-close" data-bs-dismiss="alert"></button></div>{% endfor %}
 {% endwith %}
 {{ body|safe }}
</main>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
</body></html>
"""

LOGIN = """
<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<style>
body{min-height:100vh;background:linear-gradient(135deg,#101b35,#203b5d);display:grid;place-items:center;font-family:'Segoe UI',sans-serif}
.login{background:white;border-radius:22px;padding:42px;width:min(420px,92vw);box-shadow:0 25px 70px #07132666}
.logo{width:55px;height:55px;background:#dff8f2;color:#119986;border-radius:16px;display:grid;place-items:center;font-size:25px;margin-bottom:25px}
.form-control{padding:13px;border-radius:10px}
.btn-login{background:#20b8a6;color:#092d35;border:0;padding:13px;font-weight:800;border-radius:10px}
</style></head><body><div class="login">
<div class="logo">🎓</div><div class="text-uppercase small text-secondary fw-bold mb-2">Rwanda Education Platform</div>
<h3 class="fw-bold mb-2">Welcome back</h3><p class="text-secondary small mb-4">Sign in to access your school dashboard.</p>
<form method="POST"><label class="form-label small fw-bold">User ID</label>
<input type="number" name="user_id" class="form-control mb-3" placeholder="Enter your user ID" required>
<button class="btn-login w-100">Sign in <span class="float-end">→</span></button></form>
{% if error %}<div class="alert alert-danger mt-3">{{error}}</div>{% endif %}
<div class="text-center text-secondary small mt-4">Secure School Management Access</div>
</div></body></html>
"""

DASHBOARD = """
<div class="mb-4">
<div class="eyebrow mb-2">ROLE-BASED OVERVIEW</div>
<h2>{{ title }}</h2>
<p class="subtext">{{ description }}</p>
</div>
<div class="row g-3 mb-4">
{% for label,value,icon,bg,color in stats %}
<div class="col-6 col-xl-3"><div class="cardx">
<div class="stat"><span class="stat-label">{{label}}</span>
<span class="stat-icon" style="background:{{bg}};color:{{color}}"><i class="bi {{icon}}"></i></span></div>
<div class="stat-number">{{value}}</div>
<div class="subtext">Current database records</div>
</div></div>
{% endfor %}
</div>
{% if role == 'Data Clerk' %}
<div class="row g-4"><div class="col-lg-7"><div class="cardx">
<div class="section-title mb-3">Register a student</div>
<form action="/register_student" method="POST"><div class="row g-2">
<div class="col-md-4"><input class="form-control" type="number" name="school_id" placeholder="School ID" required></div>
<div class="col-md-4"><input class="form-control" name="fname" placeholder="First name" required></div>
<div class="col-md-4"><input class="form-control" name="lname" placeholder="Last name" required></div>
<div class="col-12"><button class="btn btn-teal w-100 mt-2">Register student</button></div>
</div></form><hr>
<div class="section-title mb-2">Record attendance</div>
<form action="/record_attendance" method="POST"><div class="row g-2">
<div class="col-md-5"><input class="form-control" type="number" name="enrolment_id" placeholder="Enrolment ID" required></div>
<div class="col-md-4"><select class="form-select" name="status"><option>Present</option><option>Absent</option><option>Late</option></select></div>
<div class="col-md-3"><button class="btn btn-teal w-100">Save</button></div>
</div></form></div></div>
<div class="col-lg-5"><div class="cardx"><div class="section-title mb-3">Student records</div>
<a href="/students" class="btn btn-light w-100 p-3 mb-3">View students →</a>
<a href="/alerts" class="btn btn-light w-100 p-3">View dropout alerts →</a>
</div></div></div>
{% elif role == 'Head Teacher' %}
<div class="row g-3">
<div class="col-md-6"><div class="cardx"><div class="section-title mb-2">School performance</div>
<p class="subtext">Monitor student records, attendance and school risk indicators.</p><a href="/students" class="btn btn-teal">View students</a></div></div>
<div class="col-md-6"><div class="cardx"><div class="section-title mb-2">Promotions and dropout alerts</div>
<p class="subtext">Review student risk and promotion records.</p><a href="/alerts" class="btn btn-teal">Review alerts</a></div></div></div>
{% elif role == 'District Education Officer' %}
<div class="row g-3"><div class="col-md-6"><div class="cardx"><div class="section-title mb-2">District school comparison</div>
<p class="subtext">Monitor district coverage and school performance.</p></div></div>
<div class="col-md-6"><div class="cardx"><div class="section-title mb-2">District dropout monitoring</div>
<p class="subtext">Review open dropout alerts.</p><a href="/alerts" class="btn btn-teal">Review alerts</a></div></div></div>
{% else %}
<div class="row g-3"><div class="col-md-6"><div class="cardx"><div class="section-title mb-2">National administration</div>
<p class="subtext">Manage schools, users, subjects and system settings.</p><a href="/students" class="btn btn-teal">View student records</a></div></div>
<div class="col-md-6"><div class="cardx"><div class="section-title mb-2">National early-warning oversight</div>
<p class="subtext">Monitor system-wide dropout alerts and predictions.</p><a href="/alerts" class="btn btn-teal">Review alerts</a></div></div></div>
{% endif %}
"""
STUDENTS = """
<div class="mb-4"><div class="eyebrow">SCHOOL RECORDS</div><h2>Registered Students</h2><p class="subtext">Browse the latest student records.</p></div>
<div class="cardx"><div class="table-responsive"><table class="table table-hover">
<thead><tr><th>Student ID</th><th>First name</th><th>Last name</th><th>Status</th></tr></thead><tbody>
{% for s in students %}<tr><td>#{{s[0]}}</td><td class="fw-semibold">{{s[1]}}</td><td>{{s[2]}}</td><td><span class="{{'badge-soft' if s[3]=='Active' else 'alert-soft'}}">{{s[3]}}</span></td></tr>{% else %}<tr><td colspan="4" class="text-center text-secondary p-4">No student records found.</td></tr>{% endfor %}
</tbody></table></div></div>
"""

ALERTS = """
<div class="mb-4"><div class="eyebrow">EARLY WARNING</div><h2>Dropout Risk Alerts</h2><p class="subtext">Students requiring attendance follow-up.</p></div>
<div class="cardx"><div class="table-responsive"><table class="table table-hover">
<thead><tr><th>Student</th><th>School</th><th>Risk reason</th></tr></thead><tbody>
{% for a in alerts %}<tr><td class="fw-semibold">{{a[0]}}</td><td>{{a[1]}}</td><td><span class="alert-soft">{{a[2]}}</span></td></tr>{% else %}<tr><td colspan="3" class="text-center text-secondary p-4">No open alerts found.</td></tr>{% endfor %}
</tbody></table></div></div>
"""


ANALYTICS = """
<div class="mb-4">
    <div class="eyebrow mb-2">SYSTEM ANALYTICS</div>
    <h2>Education Performance Analytics</h2>
    <p class="subtext">Live overview of school performance and dropout risk.</p>
</div>
<div class="row g-3 mb-4">
{% for label,value,icon,bg,color in stats %}
<div class="col-6 col-xl-3">
    <div class="cardx">
        <div class="stat">
            <span class="stat-label">{{label}}</span>
            <span class="stat-icon" style="background:{{bg}};color:{{color}}">
                <i class="bi {{icon}}"></i>
            </span>
        </div>
        <div class="stat-number">{{value}}</div>
        <div class="subtext">Live database figure</div>
    </div>
</div>
{% endfor %}
</div>
<div class="cardx mb-4">
    <div class="section-title mb-2">Student Attendance Analysis</div>
    <p class="subtext">Breakdown of recorded attendance by status.</p>
    <div style="max-width:650px;margin:auto;height:300px">
        <canvas id="attendanceChart"></canvas>
    </div>
    <div class="row g-2 mt-3">
        {% for label,value in attendance_summary %}
        <div class="col-4">
            <div class="p-3 rounded bg-light text-center">
                <div class="subtext">{{label}}</div>
                <div class="section-title">{{value}}</div>
            </div>
        </div>
        {% endfor %}
    </div>
    <p class="subtext mt-3">Total attendance records: {{attendance_total}}</p>
</div>

<div class="cardx mb-4">
    <div class="section-title mb-3">Performance monitoring</div>
    <p class="subtext">Use these indicators to monitor enrolment, school coverage,
    attendance and students requiring early intervention.</p>
    <a href="/alerts" class="btn btn-teal">Review dropout alerts</a>
    <a href="/students" class="btn btn-light ms-2">View student records</a>
</div>
<script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
<script>
const attendanceCanvas = document.getElementById('attendanceChart');
if (attendanceCanvas) {
    new Chart(attendanceCanvas, {
        type: 'bar',
        data: {
            labels: {{ attendance_labels|tojson }},
            datasets: [{
                label: 'Attendance records',
                data: {{ attendance_values|tojson }},
                backgroundColor: ['#15947f', '#d45c4d', '#c58a26'],
                borderRadius: 8
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false } },
            scales: { y: { beginAtZero: true, ticks: { precision: 0 } } }
        }
    });
}
</script>
"""


AI_ASSISTANT = """
<div class="mb-4">
    <div class="eyebrow mb-2">INTELLIGENT SCHOOL SUPPORT</div>
    <h2>AI Assistant</h2>
    <p class="subtext">Ask questions about dropout risks and student performance using live database information.</p>
</div>
<div class="cardx mb-4">
    <div class="section-title mb-2"><i class="bi bi-robot me-2"></i>School Data Assistant</div>
    <p class="subtext">Powered by Llama 3 and connected to the Oracle school database.</p>
    <form method="POST" action="/ai-assistant">
        <label class="form-label">Your question</label>
        <textarea name="question" class="form-control mb-3" rows="3"
            placeholder="Example: Which students are currently at risk of dropping out, and why?"
            required>{{ question }}</textarea>
        <button class="btn btn-teal" type="submit"><i class="bi bi-send me-2"></i>Ask Assistant</button>
    </form>
</div>
{% if error %}
<div class="alert alert-danger">{{ error }}</div>
{% endif %}
{% if answer %}
<div class="cardx">
    <div class="section-title mb-3"><i class="bi bi-chat-left-text me-2"></i>AI Response</div>
    <div style="white-space:pre-wrap;line-height:1.8;font-size:14px">{{ answer }}</div>
    <div class="subtext mt-3">Response generated using the available school database information.</div>
</div>
{% endif %}
"""

def page(template, active, **kwargs):
    body = render_template_string(template, **kwargs)
    return render_template_string(SHELL, body=body, active=active,
        username=session.get('username','User'), role=session.get('role','User'))

@app.route('/', methods=['GET','POST'])
def login():
    error = None
    if request.method == 'POST':
        conn = None
        try:
            conn = get_db_connection()
            cur = conn.cursor()
            cur.execute("""
                SELECT u.user_id,u.username,r.role_name
                FROM users u JOIN roles r ON r.role_id=u.role_id
                WHERE u.user_id=:1 AND u.is_active='Y'
            """, [request.form['user_id']])
            user = cur.fetchone()
            if user:
                session['user_id'] = user[0]
                session['username'] = user[1]
                session['role'] = user[2]
                return redirect(url_for('dashboard'))
            error = "User not found or account is inactive."
        except oracledb.DatabaseError as e:
            error = str(e)
        finally:
            if conn: conn.close()
    return render_template_string(LOGIN, error=error)

@app.route('/dashboard')
def dashboard():
    if 'user_id' not in session:
        return redirect(url_for('login'))

    role = session.get('role', '')
    dashboards = {
        'Admin': ('National Administration',
            'National overview of schools, students and early-warning activity.',
            [
                ('Total students','SELECT COUNT(*) FROM students','bi-people','#e9f0ff','#4169b2'),
                ('Schools','SELECT COUNT(*) FROM schools','bi-buildings','#e3f8f3','#15947f'),
                ('Districts','SELECT COUNT(*) FROM districts','bi-geo-alt','#fff3df','#c58a26'),
                ('Open risk alerts',"SELECT COUNT(*) FROM dropout_risk_alerts WHERE alert_status='Open'",'bi-exclamation-triangle','#ffebe8','#d45c4d')]),
        'Head Teacher': ('Head Teacher Dashboard',
            'Monitor student performance, attendance, promotions and dropout risks.',
            [
                ('Total students','SELECT COUNT(*) FROM students','bi-people','#e9f0ff','#4169b2'),
                ('Attendance records','SELECT COUNT(*) FROM attendance','bi-calendar-check','#e3f8f3','#15947f'),
                ('Assessments','SELECT COUNT(*) FROM assessments','bi-journal-check','#fff3df','#c58a26'),
                ('Promotions','SELECT COUNT(*) FROM promotions','bi-mortarboard','#ffebe8','#d45c4d')]),
        'Data Clerk': ('Data Entry Dashboard',
            'Register students and maintain attendance records.',
            [
                ('Total students','SELECT COUNT(*) FROM students','bi-people','#e9f0ff','#4169b2'),
                ('Attendance records','SELECT COUNT(*) FROM attendance','bi-calendar-check','#e3f8f3','#15947f'),
                ('Assessments','SELECT COUNT(*) FROM assessments','bi-journal-check','#fff3df','#c58a26'),
                ('Open risk alerts',"SELECT COUNT(*) FROM dropout_risk_alerts WHERE alert_status='Open'",'bi-exclamation-triangle','#ffebe8','#d45c4d')]),
        'District Education Officer': ('District Education Dashboard',
            'Monitor district coverage, school performance and dropout risks.',
            [
                ('Districts','SELECT COUNT(*) FROM districts','bi-geo-alt','#e9f0ff','#4169b2'),
                ('Schools','SELECT COUNT(*) FROM schools','bi-buildings','#e3f8f3','#15947f'),
                ('Students','SELECT COUNT(*) FROM students','bi-people','#fff3df','#c58a26'),
                ('Open risk alerts',"SELECT COUNT(*) FROM dropout_risk_alerts WHERE alert_status='Open'",'bi-exclamation-triangle','#ffebe8','#d45c4d')])
    }

    title, description, cards = dashboards.get(role, dashboards['Admin'])
    conn = get_db_connection()
    try:
        cur = conn.cursor()
        stats = []
        for label, sql, icon, bg, color in cards:
            cur.execute(sql)
            stats.append((label, cur.fetchone()[0], icon, bg, color))
    finally:
        conn.close()

    return page(DASHBOARD, 'dashboard', stats=stats,
                title=title, description=description, role=role)





@app.route('/ai-assistant', methods=['GET', 'POST'])
def ai_assistant():
    if 'user_id' not in session:
        return redirect(url_for('login'))

    question = ""
    answer = None
    error = None

    if request.method == 'POST':
        question = request.form.get('question', '').strip()
        if question:
            try:
                answer = ask_ai(question)
            except Exception as e:
                app.logger.exception("AI Assistant error")
                error = "The AI Assistant could not complete the request. Check that Oracle and Ollama are running."

    return page(
        AI_ASSISTANT,
        'ai_assistant',
        question=question,
        answer=answer,
        error=error
    )

@app.route('/analytics')
def analytics():
    if 'user_id' not in session:
        return redirect(url_for('login'))

    if session.get('role') not in ['Admin', 'District Education Officer']:
        flash("Access denied. You are not authorised to view Analytics.", "danger")
        return redirect(url_for('dashboard'))

    conn = get_db_connection()
    try:
        cur = conn.cursor()
        queries = [
            ('Registered students', 'SELECT COUNT(*) FROM students',
             'bi-people', '#e9f0ff', '#4169b2'),
            ('Schools', 'SELECT COUNT(*) FROM schools',
             'bi-buildings', '#e3f8f3', '#15947f'),
            ('Districts', 'SELECT COUNT(*) FROM districts',
             'bi-geo-alt', '#fff3df', '#c58a26'),
            ('Open dropout alerts', "SELECT COUNT(*) FROM dropout_risk_alerts WHERE alert_status='Open'",
             'bi-exclamation-triangle', '#ffebe8', '#d45c4d'),
            ('Absent attendance records', "SELECT COUNT(*) FROM attendance WHERE status='Absent'",
             'bi-calendar-x', '#f0eaff', '#7652a8')
        ]

        stats = []
        for label, sql, icon, bg, color in queries:
            cur.execute(sql)
            stats.append((label, cur.fetchone()[0], icon, bg, color))

        cur.execute("""
            SELECT UPPER(status), COUNT(*)
            FROM attendance
            GROUP BY UPPER(status)
        """)
        attendance_counts = dict(cur.fetchall())

        attendance_labels = ['Present', 'Absent', 'Late']
        attendance_values = [
            attendance_counts.get('PRESENT', 0),
            attendance_counts.get('ABSENT', 0),
            attendance_counts.get('LATE', 0)
        ]
        attendance_summary = list(zip(attendance_labels, attendance_values))
        attendance_total = sum(attendance_values)

    finally:
        conn.close()

    return page(
        ANALYTICS, 'analytics',
        stats=stats,
        attendance_labels=attendance_labels,
        attendance_values=attendance_values,
        attendance_summary=attendance_summary,
        attendance_total=attendance_total
    )

@app.route('/register_student', methods=['POST'])
def register_student():
    if 'user_id' not in session: return redirect(url_for('login'))
    conn = None
    try:
        conn = get_db_connection()
        cur = conn.cursor()
        cur.execute("BEGIN pkg_school_management.register_student(:1,:2,:3,:4); END;",
                    [session['user_id'],request.form['school_id'],request.form['fname'],request.form['lname']])
        conn.commit()
        flash("Student registered successfully!","success")
    except oracledb.DatabaseError as e:
        flash("Registration blocked: "+e.args[0].message,"danger")
    finally:
        if conn: conn.close()
    return redirect(url_for('dashboard'))

@app.route('/record_attendance', methods=['POST'])
def record_attendance():
    if 'user_id' not in session: return redirect(url_for('login'))
    conn = None
    try:
        conn = get_db_connection()
        cur = conn.cursor()
        cur.execute("INSERT INTO attendance (enrolment_id,attendance_date,status) VALUES (:1,SYSDATE,:2)",
                    [request.form['enrolment_id'],request.form['status']])
        conn.commit()
        flash("Attendance saved. Database triggers executed.","success")
    except oracledb.DatabaseError as e:
        flash("Attendance error: "+e.args[0].message,"danger")
    finally:
        if conn: conn.close()
    return redirect(url_for('dashboard'))

@app.route('/students')
def students():
    if 'user_id' not in session: return redirect(url_for('login'))
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("""SELECT student_id,first_name,last_name,status
                   FROM (SELECT student_id,first_name,last_name,status FROM students ORDER BY student_id DESC)
                   WHERE ROWNUM <= 100""")
    rows = cur.fetchall()
    conn.close()
    return page(STUDENTS,'students',students=rows)

@app.route('/alerts')
def alerts():
    if 'user_id' not in session: return redirect(url_for('login'))
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("""SELECT student_name,school_name,reason
                   FROM v_dropout_risk_overview
                   WHERE alert_status='Open' AND ROWNUM <= 100""")
    rows = cur.fetchall()
    conn.close()
    return page(ALERTS,'alerts',alerts=rows)

@app.route('/logout')
def logout():
    session.clear()
    return redirect(url_for('login'))

if __name__ == '__main__':
    app.run(debug=True)
