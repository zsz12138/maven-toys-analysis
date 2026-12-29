import numpy as np
import pandas as pd
from sqlalchemy import create_engine
from sqlalchemy.engine import URL

url = URL.create("mysql+pymysql", username="root",
                 password="123456", host="localhost", database="maven")
engine = create_engine(url)

df = pd.read_sql("""
    SELECT v.*, p.Product_Price - p.Product_Cost AS unit_profit
    FROM v_stock v
    JOIN products p ON v.Product_ID = p.Product_ID
""", engine)

TARGET_DAYS = 14  # 假设：补到可卖 14 天

need = df[df["stock_status"] == "缺货风险"].copy()
need["reorder_qty"] = np.ceil(
    (need["daily_units"] * TARGET_DAYS - need["stock"]).round(6)).astype(int)
need["daily_profit"] = need["daily_units"] * need["unit_profit"]

# 日均利润越高，越优先补
need = need.sort_values(["daily_profit", "days_cover"],
                        ascending=[False, True])

need.to_csv("replenishment.csv", index=False, encoding="utf-8-sig")

print("需补货组合数:", len(need))
print("补货总件数:", need["reorder_qty"].sum())
print("涉及日均利润:", round(need["daily_profit"].sum(), 2))
print(need[["Store_Name", "Product_Name", "stock",
            "days_cover", "reorder_qty", "daily_profit"]].head(10))