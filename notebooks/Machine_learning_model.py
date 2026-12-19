import os
from urllib.parse import quote_plus
from dotenv import load_dotenv

load_dotenv()

import pandas as pd
from sqlalchemy import create_engine

# Replace with your actual MySQL credentials and database name
db_password = quote_plus(os.getenv("MYSQL_PASSWORD", ""))
engine = create_engine(f"mysql+pymysql://root:{db_password}@localhost:3306/customer_churn?charset=utf8mb4")


df = pd.read_sql("SELECT * FROM vw_customer_churn_features", engine)

print(df.shape)        # Should be (500, ~21)
print(df['is_churned'].value_counts(normalize=True))

from sklearn.model_selection import train_test_split

# Separate features (X) and target (y)
X = df.drop(columns=['account_id', 'signup_date', 'is_churned'])
y = df['is_churned']

# Identify column types for preprocessing
cat_cols = ['industry', 'country', 'plan_tier']
num_cols = [col for col in X.columns if col not in cat_cols]

# 80% Train, 20% Test
X_train, X_test, y_train, y_test = train_test_split(
    X, y, test_size=0.20, random_state=42, stratify=y
)

from sklearn.compose import ColumnTransformer
from sklearn.pipeline import Pipeline
from sklearn.impute import SimpleImputer
from sklearn.preprocessing import StandardScaler, OneHotEncoder
from sklearn.linear_model import LogisticRegression
from xgboost import XGBClassifier

# Preprocessing rules
numeric_transformer = Pipeline(steps=[
    ('imputer', SimpleImputer(strategy='median')),
    ('scaler', StandardScaler())
])

categorical_transformer = OneHotEncoder(handle_unknown='ignore', drop='first')

preprocessor = ColumnTransformer(transformers=[
    ('num', numeric_transformer, num_cols),
    ('cat', categorical_transformer, cat_cols)
])

# Model 1: Baseline Logistic Regression
lr_model = Pipeline(steps=[
    ('preprocessor', preprocessor),
    ('classifier', LogisticRegression(class_weight='balanced', max_iter=1000, random_state=42))
])

# Model 2: XGBoost (scale_pos_weight handles the 78/22 imbalance: 390/110 ≈ 3.5)
xgb_model = Pipeline(steps=[
    ('preprocessor', preprocessor),
    ('classifier', XGBClassifier(
        n_estimators=100,
        max_depth=4,
        learning_rate=0.05,
        scale_pos_weight=3.5,
        random_state=42,
        eval_metric='logloss'
    ))
])

# Train both models
lr_model.fit(X_train, y_train)
xgb_model.fit(X_train, y_train)


from sklearn.metrics import classification_report, roc_auc_score

for name, model in [('Logistic Regression', lr_model), ('XGBoost', xgb_model)]:
    y_pred = model.predict(X_test)
    y_prob = model.predict_proba(X_test)[:, 1]
    
    print(f"=== {name} ===")
    print(f"ROC-AUC Score: {roc_auc_score(y_test, y_prob):.3f}")
    print(classification_report(y_test, y_pred))



import matplotlib.pyplot as plt

# Get feature names after One-Hot Encoding
ohe_cols = xgb_model.named_steps['preprocessor'].named_transformers_['cat'].get_feature_names_out(cat_cols)
all_feature_names = num_cols + list(ohe_cols)

# Extract importances from XGBoost
importances = xgb_model.named_steps['classifier'].feature_importances_
feat_imp = pd.Series(importances, index=all_feature_names).sort_values(ascending=False)

# Plot Top 10 Drivers
feat_imp.head(10).plot(kind='barh', figsize=(8, 5), title='Top 10 Churn Drivers')
plt.gca().invert_yaxis()
plt.tight_layout()
plt.show()



# Filter for currently active accounts only
active_df = df[df['is_churned'] == 0].copy()
X_active = active_df.drop(columns=['account_id', 'signup_date', 'is_churned'])

# Predict churn probability (0.0 to 1.0)
active_df['churn_probability'] = xgb_model.predict_proba(X_active)[:, 1].round(4)

# Assign Risk Tiers
def assign_risk_tier(prob):
    if prob >= 0.70:
        return 'High Risk'
    elif prob >= 0.40:
        return 'Medium Risk'
    else:
        return 'Low Risk'

active_df['risk_tier'] = active_df['churn_probability'].apply(assign_risk_tier)

# Sort by highest risk and highest revenue first
scored_output = active_df.sort_values(
    by=['churn_probability', 'current_mrr'], ascending=[False, False]
)

# Preview top 10 accounts to target
print(scored_output[['account_id', 'plan_tier', 'current_mrr', 'churn_probability', 'risk_tier']].head(10))

# Export to CSV (for Step 4 AI Automation & Step 5 Power BI)
scored_output.to_csv('scored_active_customers.csv', index=False)

# Optional: Write scored table directly back into MySQL
scored_output.to_sql('scored_active_customers', engine, if_exists='replace', index=False)
