import pandas as pd
from sqlalchemy import create_engine, types
from sqlalchemy.engine import URL

folder = "Maven Toys Data/"
names = ["sales", "products", "stores", "inventory"]
data = {n: pd.read_csv(folder + n + ".csv") for n in names}

# 价格转数字
for col in ["Product_Cost", "Product_Price"]:
    data["products"][col] = (data["products"][col]
                             .str.replace(r"[$,]", "", regex=True)
                             .str.strip().astype(float))

# 日期转换
data["sales"]["Date"] = pd.to_datetime(data["sales"]["Date"])
data["stores"]["Store_Open_Date"] = pd.to_datetime(data["stores"]["Store_Open_Date"])

url = URL.create("mysql+pymysql", username="root",
                 password="123456", host="localhost", database="maven")
engine = create_engine(url)

date_types = {"sales": {"Date": types.Date()},
              "stores": {"Store_Open_Date": types.Date()}}

for n, df in data.items():
    df.to_sql(n, engine, if_exists="replace", index=False,
              chunksize=10000, dtype=date_types.get(n))
    print(n, "导入完成:", len(df))