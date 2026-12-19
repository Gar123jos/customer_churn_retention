import os
from urllib.parse import quote_plus
from dotenv import load_dotenv
from pathlib import Path
import pandas as pd
load_dotenv()  # Loads the values from your .env file

import time
import json
from google import genai
from google.genai import types

# 1. Connect to the Gemini API
# Replace with your actual key when testing locally (delete before uploading to GitHub!)
API_KEY = os.getenv("GEMINI_API_KEY")
client = genai.Client(api_key=API_KEY)

# 2. Load scored active customers from Step 3
BASE_DIR = Path(__file__).resolve().parent.parent
input_path = BASE_DIR / "data" / "processed" / "scored_active_customers.csv"
df = pd.read_csv(input_path)

# Filter for High Risk accounts; if fewer than 10 exist, just take the top 10 highest probability
high_risk = df[df["risk_tier"] == "High Risk"].copy()
if len(high_risk) == 0:
    high_risk = df.sort_values(by=["churn_probability", "current_mrr"], ascending=[False, False]).head(10)
else:
    high_risk = high_risk.sort_values(by="current_mrr", ascending=False).head(10)

print(f"Generating personalized outreach for {len(high_risk)} high-risk accounts...")

# 3. Helper function to translate numbers into plain-English risk signals
def get_risk_signals(row):
    signals = []
    if row.get("open_tickets", 0) > 0:
        signals.append(f"{int(row['open_tickets'])} unresolved support ticket(s)")
    if row.get("escalated_tickets", 0) > 0:
        signals.append(f"{int(row['escalated_tickets'])} escalated support issue(s)")
    if pd.notna(row.get("avg_csat_score")) and row["avg_csat_score"] <= 3.5:
        signals.append(f"low satisfaction score ({row['avg_csat_score']}/5)")
    if row.get("total_errors_encountered", 0) > 5:
        signals.append(f"high product error count ({int(row['total_errors_encountered'])} errors)")
    if row.get("total_active_days", 0) < 10:
        signals.append(f"low platform engagement ({int(row['total_active_days'])} active days)")
    
    return ", ".join(signals) if signals else "declining overall engagement pattern"

# 4. Automation Loop: Draft an email for each high-risk account
results = []

for _, row in high_risk.iterrows():
    signals = get_risk_signals(row)
    
    prompt = f"""
    You are a Senior Customer Success Manager at a B2B SaaS company.
    Draft a concise, empathetic retention outreach email for an at-risk customer.
    
    Customer Details:
    - Account ID: {row['account_id']}
    - Industry: {row['industry']}
    - Plan Tier: {row['plan_tier']}
    - Monthly Revenue (MRR): ${row['current_mrr']}
    - Churn Risk Score: {round(row['churn_probability'] * 100, 1)}%
    - Key Risk Signals: {signals}
    
    Rules:
    - Do NOT mention their "churn score" or that an AI flagged them.
    - Address their specific risk signals directly (e.g., offer a priority engineering call for errors/tickets, or a quick onboarding refresher for low usage).
    - Keep the email under 120 words and professional.
    
    Return ONLY a valid JSON object with exactly three keys:
    "recommended_action": (a 5-8 word summary for a Power BI dashboard, e.g., "Schedule priority support call for open tickets"),
    "email_subject": (short, natural subject line),
    "email_body": (the full email text)
    """
    
    try:
        response = client.models.generate_content(
    model="gemini-3.5-flash-lite",
    contents=prompt,
    config=types.GenerateContentConfig(
        response_mime_type="application/json"
    )
)

        
        ai_output = json.loads(response.text)
        
        results.append({
            "account_id": row["account_id"],
            "plan_tier": row["plan_tier"],
            "current_mrr": row["current_mrr"],
            "churn_probability": row["churn_probability"],
            "risk_signals": signals,
            "recommended_action": ai_output.get("recommended_action", ""),
            "email_subject": ai_output.get("email_subject", ""),
            "email_body": ai_output.get("email_body", "")
        })
        print(f"Done: {row['account_id']} | Action: {ai_output.get('recommended_action')}")
        
    except Exception as e:
        print(f"Error on {row['account_id']}: {e}")
    
    # Pause 2 seconds between calls to stay safely within free-tier rate limits
    time.sleep(2)

# 5. Save the automated output to CSV
outreach_df = pd.DataFrame(results)
output_path = BASE_DIR / "data" / "processed" / "ai_retention_outreach.csv"
outreach_df.to_csv(output_path, index=False)
print("\nSaved ai_retention_outreach.csv successfully!")



print(outreach_df.iloc[0]['email_body'])

from urllib.parse import quote_plus
from sqlalchemy import create_engine

db_user = "root"
db_password = quote_plus(quote_plus(os.getenv("MYSQL_PASSWORD", "")))  # Safely encodes special chars like @, #, :
db_host = "localhost"
db_port = 3306
db_name = "customer_churn"

if not outreach_df.empty:
    engine = create_engine(
        f"mysql+pymysql://{"root"}:{quote_plus(os.getenv("MYSQL_PASSWORD", ""))}@{"localhost"}:{3306}/{"customer_churn"}?charset=utf8mb4"
    )
    outreach_df.to_sql(
        name="ai_retention_outreach",
        con=engine,
        if_exists="replace",
        index=False,
    )
    engine.dispose()
    print(f"Loaded {len(outreach_df)} rows into MySQL table 'ai_retention_outreach'.")
else:
    print("Skipping MySQL upload: outreach_df is empty.")

import pandas as pd

df = pd.read_csv(output_path)

# Change 0 to 1, 2, or 3 to inspect your other high-risk accounts
row = df.iloc[0]

print("=" * 60)
print(f"Account ID        : {row['account_id']}")
print(f"Plan / MRR        : {row['plan_tier']} | ${float(row['current_mrr']):,.2f}")
print(f"Churn Probability : {float(row['churn_probability']) * 100:.1f}%")
print("-" * 60)
print("Risk Signals      :", row["risk_signals"])
print("Recommended Action:", row["recommended_action"])
print("-" * 60)
print("Subject           :", row["email_subject"])
print("\n" + str(row["email_body"]))
print("=" * 60)



