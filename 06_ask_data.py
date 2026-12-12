# ==========================================================
# 06_ask_data.py : Ask Questions About Olist Reports
# ==========================================================

import json
import re
from datetime import date
from getpass import getpass
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

import oracledb

MODEL = "llama3.2:1b"
OLLAMA_URL = "http://127.0.0.1:11434/api/generate"

MONTHS = (
    "january", "february", "march", "april", "may", "june",
    "july", "august", "september", "october", "november", "december",
)

MONTH_PATTERN = re.compile(
    rf"\b({'|'.join(MONTHS)})\s+(\d{{4}})\b",
    re.IGNORECASE,
)

DELIVERY_PATTERN = re.compile(
    r"\b(?:delivery|deliveries|delivered|late|on[- ]time)\b",
    re.IGNORECASE,
)

REPORTS = {
    "monthly_delivery": """
        SELECT delivered_orders, on_time_orders, late_orders, late_pct
        FROM v_market_delivery_monthly
        WHERE delivery_month = :report_month
    """,
    "seller_penalties": """
        SELECT seller_id, penalty_records, total_brl
        FROM v_seller_penalty_totals
        ORDER BY total_brl DESC, seller_id
        FETCH FIRST 5 ROWS ONLY
    """,
    "category_delays": """
        SELECT product_category_name, late_orders, avg_delay_days
        FROM v_category_delivery_delays
        ORDER BY avg_delay_days DESC, product_category_name
        FETCH FIRST 5 ROWS ONLY
    """,
}


def choose_report(question):
    month_match = MONTH_PATTERN.search(question)
    if month_match and DELIVERY_PATTERN.search(question):
        month_number = MONTHS.index(month_match.group(1).lower()) + 1
        return "monthly_delivery", {
            "report_month": date(int(month_match.group(2)), month_number, 1)
        }

    system_prompt = (
        "Classify the user's question. Return only a JSON object with a "
        'single key named "report". '
        'Use "seller_penalties" for questions about which sellers had the '
        "highest total penalties. "
        'Use "category_delays" for questions about which product categories '
        "had the longest average delivery delays. "
        'Use "unsupported" for other questions. '
        "Do not provide SQL or any report figures."
    )

    request = Request(
        OLLAMA_URL,
        data=json.dumps({
            "model": MODEL,
            "system": system_prompt,
            "prompt": question,
            "stream": False,
            "format": {
                "type": "object",
                "properties": {
                    "report": {
                        "type": "string",
                        "enum": ["seller_penalties", "category_delays", "unsupported"],
                    }
                },
                "required": ["report"],
                "additionalProperties": False,
            },
            "options": {"temperature": 0},
        }).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )

    with urlopen(request, timeout=120) as response:
        result = json.load(response)

    choice = json.loads(result["response"])
    if not isinstance(choice, dict):
        raise ValueError("Expected a JSON object from Ollama.")

    report = choice.get("report")
    if report in ("seller_penalties", "category_delays"):
        return report, {}

    return "unsupported", {}


def main():
    question = input("Ask about Olist deliveries: ").strip()
    if not question:
        return

    try:
        report, params = choose_report(question)
    except HTTPError as error:
        print(f"Ollama returned HTTP {error.code}. Check that {MODEL} is installed.")
        return
    except (URLError, TimeoutError):
        print("Could not reach Ollama. Open the Ollama app and try again.")
        return
    except (ValueError, KeyError, TypeError):
        print("Could not read the report choice. Try rephrasing the question.")
        return

    if report == "unsupported":
        print("Try one of these questions:")
        print("  How many orders were delivered late in April 2018?")
        print("  Which sellers had the highest total penalties?")
        print("  Which product categories had the longest average delays?")
        return

    try:
        with oracledb.connect(
            user="shop_user",
            password=getpass("Oracle password: "),
            dsn="localhost:1521/XEPDB1",
        ) as connection:
            with connection.cursor() as cursor:
                cursor.execute("SET TRANSACTION READ ONLY")
                cursor.execute(REPORTS[report], params)
                rows = cursor.fetchall()
    except oracledb.Error as error:
        print(f"Oracle error: {error}")
        return

    if not rows:
        print("No matching data was found.")
        return

    if report == "monthly_delivery":
        delivered, on_time, late, late_pct = rows[0]
        print(f"Delivery performance for {params['report_month']:%B %Y}")
        print(f"Delivered: {delivered:,} | On time: {on_time:,} | Late: {late:,} ({late_pct:.2f}%)")
    elif report == "seller_penalties":
        print("Top 5 sellers by total penalties:")
        for seller, count, total in rows:
            print(f"{seller}: R${total:,.2f} across {count:,} penalty records")
    else:
        print("Top 5 product categories by average late-delivery delay:")
        for category, count, average in rows:
            print(f"{category}: {average:.2f} days across {count:,} late orders")


if __name__ == "__main__":
    main()