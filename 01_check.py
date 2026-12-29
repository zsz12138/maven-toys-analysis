import pandas as pd

folder = "Maven Toys Data/"

sales = pd.read_csv(folder + "sales.csv")
products = pd.read_csv(folder + "products.csv")
stores = pd.read_csv(folder + "stores.csv")
inventory = pd.read_csv(folder + "inventory.csv")

tables = {"sales": sales, "products": products,
          "stores": stores, "inventory": inventory}

# 1. 基本情况
for name, df in tables.items():
    print(f"\n===== {name} =====")
    print("行列数:", df.shape)
    print("缺失值:", df.isna().sum().sum())
    print("重复行:", df.duplicated().sum())
    print(df.dtypes)
    print(df.head(3))

# 2. 日期范围
dates = pd.to_datetime(sales["Date"])
print("\n销售日期:", dates.min(), "到", dates.max())

# 3. 主键和关联检查
print("Sale_ID 重复:", sales["Sale_ID"].duplicated().sum())
print("找不到商品的销售:", (~sales["Product_ID"].isin(products["Product_ID"])).sum())
print("找不到门店的销售:", (~sales["Store_ID"].isin(stores["Store_ID"])).sum())

# 4. 库存组合是否齐全
full = len(stores) * len(products)
print("理论组合数:", full, "实际库存记录:", len(inventory))