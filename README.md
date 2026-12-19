# Automated Customer Churn & Retention Engine

An end-to-end **Decision Intelligence** portfolio project combining **Excel**, **MySQL**, **Python (scikit-learn & XGBoost)**, **Gemini AI automation**, and **Power BI** to move SaaS retention from reactive reporting to automated, account-level action.

---

## Business Problem

Subscription businesses lose significant recurring revenue when Customer Success teams only discover churn after an account cancels. Instead of handing leadership static historical charts, this system answers three operational questions:

1. **Where are we losing customers?** (Historical churn cohorts, segments, and revenue exposure)
2. **Which active accounts are most likely to churn next?** (Account-level risk scoring)
3. **What should Customer Success do today?** (Automated, personalized retention outreach)

---

## Architecture & Workflow

`Raw SaaS CSVs (Excel / Power Query)` → `MySQL 8.0+ (Schema, CTEs & Master Analytical View)` → `Python (scikit-learn & XGBoost Risk Scoring)` → `Gemini AI Automation (gemini-3.5-flash-lite Outreach Drafts)` → `Power BI Desktop (3-Page Decision Dashboard)`

---

## Dataset Overview

Based on the 5-table **SaaS Subscription & Churn Analytics Dataset** (covering activity from January 2023 through December 2024):

| Table | Volume | Role in Pipeline |
| :--- | :--- | :--- |
| `accounts` | 500 accounts (390 active, 110 churned) | Core customer profile, plan tier, industry, country, churn label |
| `subscriptions` | 5,000 records (4,514 active, 486 ended) | MRR/ARR, seats, upgrades, downgrades, auto-renew flags |
| `support_tickets` | 2,000 tickets (1,175 CSAT-rated, 825 unrated) | Resolution hours, response time, CSAT, escalations |
| `feature_usage` | Multi-row behavioral logs | Active days, feature counts, session duration, error counts |
| `churn_events` | Historical churn log | Churn dates, reason codes, refunds, feedback |

---

## Key Business Insights

Analysis of the relational dataset (`accounts`, `subscriptions`, `support_tickets`) uncovered several non-obvious retention patterns:

* **Baseline Churn Rate:** **22.00%** overall (110 churned vs. 390 active accounts).
* **Churn Is Almost Flat Across Pricing Tiers:** Enterprise (**22.08%**), Basic (**22.02%**), and Pro (**21.91%**) churn at nearly identical rates—indicating that retention issues are not isolated to low-tier plans.
* **Industry Risk Gap:** **DevTools** accounts churn at **30.97%** (35 of 113), nearly double **Cybersecurity** (**16.00%**, 16 of 100) and **EdTech** (**16.46%**, 13 of 79). FinTech (**22.32%**) and HealthTech (**21.88%**) sit near the portfolio average.
* **Acquisition Channel Quality Matters:** Accounts acquired through **events** churn at **30.21%** (29 of 96)—more than double **partner referrals** (**14.61%**, 13 of 89) and well above **organic** signups (**17.54%**, 20 of 114). Trial accounts also churn slightly higher than direct signups (**25.77%** vs. **21.09%**).
* **Broad Support Averages Hide Risk:** Across groups, ticket volume per account (**3.93** churned vs. **4.02** active), average resolution time (**35.49 hrs** vs. **36.45 hrs**), and average CSAT (**4.00** vs. **3.95**) appear similar. Churned accounts do show slightly higher escalations per account (**0.22** vs. **0.18**), reinforcing why broad averages are insufficient and account-level ML scoring is needed.
* **Regional Snapshot (with small-sample note):** Germany shows the highest observed churn rate (**32.00%**, 8 of 25), followed by the US (**23.37%**, 68 of 291), while Australia is lowest (**12.50%**, 4 of 32). Smaller regional cohorts (under 35 accounts) should be monitored before making market-level changes.

---

## Technical Highlights

* **Excel & Data Hygiene:** Audited missing values with Power Query (`825` blank CSAT scores preserved as `NULL` rather than `0`; `4,514` blank `end_date` values preserved for active subscriptions) and standardized boolean strings (`TRUE`/`FALSE`) to `1`/`0` for MySQL ingestion.
* **MySQL Engineering:** Built a 5-table relational schema, wrote CTE and window-function queries for monthly churn and cumulative MRR loss, and prevented join fan-out by pre-aggregating subscriptions, usage, and support tables into `vw_customer_churn_features` (1 row per `account_id`).
* **Predictive Churn Modeling (Python):** Built a leak-free `ColumnTransformer` + `Pipeline` workflow (`SimpleImputer`, `StandardScaler`, `OneHotEncoder`) with a stratified 80/20 split, comparing class-balanced Logistic Regression and `XGBClassifier` (`scale_pos_weight=3.5`). Evaluated on **ROC-AUC** [XGBoost model:ROC-AUC Score: 0.596]  and **Recall**[recall active= 0.72 and churned=0.32] rather than raw accuracy, extracted top churn drivers(Top 3 : industry_dev_tools, country_US, country_IN), and assigned active accounts to Low / Medium / High Risk tiers. 
* **AI Retention Automation:** Built `AI_automation.py` using the `google-genai` SDK (`gemini-3.5-flash-lite`) to translate account-level risk metrics into plain-English risk signals and generate structured JSON outreach (`recommended_action`, `email_subject`, `email_body`) for the **4 High-Risk accounts** without mentioning internal churn scores or AI flagging.
* **Power BI Executive Dashboard:** Designed a 3-page report backed by a star-schema model, custom `DateTable`, and dedicated `_Measures` table covering **Executive Overview**, **Churn Drivers**, and an interactive **Actionable Retention Queue** that surfaces the AI-drafted email on click.
**Total Active MRR**: 3.02M, **MRR at Risk**: 18.14K
---

## Dashboard & AI Automation Previews

### 1. Executive Overview
![Executive Overview Dashboard](assets/dashboard_overview.png)

### 2. Churn Drivers
![Churn Drivers Analysis](assets/churn_drivers.png)

### 3. Actionable Retention Queue (ML Scores + Live AI Email)
![Actionable Retention Queue](assets/dashboard_retention_queue.png)

### 4. Sample AI-Generated Retention Email
![AI Retention Outreach Preview](assets/ai_email_preview.png)

---

## Tech Stack

| Layer | Tools Used |
| :--- | :--- |
| Data Profiling & Cleaning | Excel, Power Query |
| Database & Feature Engineering | MySQL 8.0+, CTEs, Window Functions, Views |
| Machine Learning & Scoring | Python, pandas, scikit-learn, XGBoost, SQLAlchemy, PyMySQL, matplotlib |
| AI Workflow Automation | Google Gemini API (`google-genai`, `gemini-3.5-flash-lite`), structured JSON |
| Business Intelligence | Power BI Desktop, DAX |

---

## How to Run Locally

1. Clone this repository and install Python dependencies:
   ```bash
   pip install -r requirements.txt

2. Import the cleaned CSVs into MySQL 8.0+ and run the scripts inside /sql in order (01 through 03) to build vw_customer_churn_features.

3. Set your local environment variables (never hardcode keys):
    MYSQL_PASSWORD — your local MySQL password
    GEMINI_API_KEY — free key from Google AI Studio

4. Run notebooks/Machine_learning_model.py to generate scored_active_customers.csv.

5. Run python automation/AI_automation.py to generate ai_retention_outreach.csv.

6. Open powerbi/customer_churn_dashboard.pbix in Power BI Desktop and click Refresh.
