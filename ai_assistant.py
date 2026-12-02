import oracledb
import ollama

# 1. Connect to Database
try:
    connection = oracledb.connect(
        user="school_admin",
        password="Password123",  # <--- CHANGE THIS TO YOUR ACTUAL PASSWORD
        dsn="192.168.56.1:1521/XEPDB1"
    )
    cursor = connection.cursor()
    print("✅ Connected to Database successfully.")
except Exception as e:
    print("❌ Database connection failed:", e)
    exit()

print("Fetching data from views...")

# 2. Get the EXACT COUNT of at-risk students
cursor.execute("SELECT COUNT(*) FROM v_dropout_risk_overview WHERE alert_status = 'Open'")
total_at_risk = cursor.fetchone()[0]

# 3. Get 5 sample students to show the AI
cursor.execute("SELECT student_name, school_name, reason FROM v_dropout_risk_overview WHERE alert_status = 'Open' FETCH FIRST 5 ROWS ONLY")
sample_students = cursor.fetchall()

# 4. Get Subject Scores
cursor.execute("SELECT subject_name, avg_score FROM v_subject_performance")
subject_scores = cursor.fetchall()

# 5. Build the text data for the AI
data_context = f"The total number of students at risk of dropping out is exactly {total_at_risk}.\n\n"
data_context += "Here are 5 examples of at-risk students:\n"
for row in sample_students:
    data_context += f"- {row[0]} at {row[1]} because: {row[2]}\n"
    
data_context += "\nAverage Scores by Subject:\n"
for row in subject_scores:
    data_context += f"- {row[0]}: {row[1]:.2f}\n"

# 6. Ask the AI
user_question = "How many students are at risk of dropping out? List a few of their names and schools. How are students performing in general?"
print(f"\nUser Question: {user_question}")

prompt = f"""
You are an AI assistant for a school database. 
You must ONLY answer using the data provided below. Do not invent any information.

DATA:
{data_context}

QUESTION:
{user_question}
"""

print("🤖 AI is thinking...\n")
response = ollama.chat(model='llama3.2:1b', messages=[
  {
    'role': 'user',
    'content': prompt
  },
])

print("--- AI ANSWER ---")
print(response['message']['content'])

cursor.close()
connection.close()