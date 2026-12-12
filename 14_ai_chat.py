import oracledb
import requests
import json

# Connect to Oracle
connection = oracledb.connect(
    user="lecturer",
    password="AUCA2025", 
    dsn="localhost:1521/XEPDB1" 
)
cursor = connection.cursor()

def ask_ollama(prompt):
    url = "http://localhost:11434/api/generate"
    payload = {
        "model": "llama3.2:1b",  # Changed to the smaller, lighter model
        "prompt": prompt,
        "stream": False
    }
    response = requests.post(url, json=payload)
    
    # Check if the API returned an error
    if response.status_code != 200:
        return f"Error from AI: {response.text}"
        
    return response.json()['response']

# --- QUESTION 1: Data CAN answer this ---
user_question = "Which province had the most heavy rain days in 2024?"
print(f"\nUser asks: {user_question}")

sql_query = """
    SELECT province_name, SUM(heavy_rain_days) as total_days
    FROM v_heavy_rain_days
    WHERE rain_year = 2024
    GROUP BY province_name
    ORDER BY total_days DESC
    FETCH FIRST 1 ROWS ONLY
"""

cursor.execute(sql_query)
row = cursor.fetchone()

if row:
    db_context = f"According to the database, the province was {row[0]} with {row[1]} days."
else:
    db_context = "No data found."

print("Querying database...")

ai_prompt = f"""
You are a helpful assistant for the Rain Watch system. 
Use the following database result to answer the user's question. 
Do not make up information. 

User Question: {user_question}
Database Result: {db_context}

Answer:
"""

answer = ask_ollama(ai_prompt)
print("\n--- AI RESPONSE ---")
print(answer.strip())
print("-------------------")


# --- QUESTION 2: Data CANNOT answer this ---
user_question_2 = "What is the phone number of the mayor of Kigali?"
print(f"\nUser asks: {user_question_2}")

# We simulate that the database doesn't have this data
db_context_2 = "The database does not contain phone numbers."

ai_prompt_2 = f"""
You are a helpful assistant for the Rain Watch system. 
Use the following database result to answer the user's question. 
If the database result says 'The database does not contain phone numbers', you must tell the user you don't have that information.

User Question: {user_question_2}
Database Result: {db_context_2}

Answer:
"""

answer_2 = ask_ollama(ai_prompt_2)
print("\n--- AI RESPONSE ---")
print(answer_2.strip())
print("-------------------")

cursor.close()
connection.close()