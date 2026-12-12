import oracledb
import ollama

DB_USER = "school_admin"
DB_PASS = "Password123"
DB_DSN = "localhost:1521/FREEPDB1"


def ask_ai(user_question):
    connection = None

    try:
        connection = oracledb.connect(
            user=DB_USER,
            password=DB_PASS,
            dsn=DB_DSN
        )

        cursor = connection.cursor()

        cursor.execute("""
            SELECT COUNT(*)
            FROM v_dropout_risk_overview
            WHERE alert_status = 'Open'
        """)
        total_at_risk = cursor.fetchone()[0]

        cursor.execute("""
            SELECT student_name, school_name, reason
            FROM v_dropout_risk_overview
            WHERE alert_status = 'Open'
            FETCH FIRST 10 ROWS ONLY
        """)
        sample_students = cursor.fetchall()

        cursor.execute("""
            SELECT subject_name, avg_score
            FROM v_subject_performance
        """)
        subject_scores = cursor.fetchall()

        data_context = (
            f"Total students currently at risk: {total_at_risk}\n\n"
            "At-risk student examples:\n"
        )

        for student, school, reason in sample_students:
            data_context += (
                f"- {student} at {school}. Reason: {reason}\n"
            )

        data_context += "\nAverage subject scores:\n"

        for subject, score in subject_scores:
            data_context += f"- {subject}: {score:.2f}\n"

        cursor.close()

        prompt = f"""
You are the AI assistant for the Rwanda School Performance
and Dropout Early-Warning System.

Answer clearly and professionally using ONLY the database
information provided below.

Do not invent student names, statistics, or school information.
If the information is unavailable, say so.

DATABASE INFORMATION:
{data_context}

USER QUESTION:
{user_question}
"""

        response = ollama.chat(
            model="llama3:8b",
            messages=[
                {"role": "user", "content": prompt}
            ]
        )

        return response["message"]["content"]

    finally:
        if connection:
            connection.close()
