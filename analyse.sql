-- Maven Toys 连锁玩具店销售与库存分析（MySQL 8）
-- 使用顺序：执行第 0 节建库 -> 运行 02_load.py 导入数据 -> 依次执行第 1 节及以后

-- ========== 0. 建库 ==========
CREATE DATABASE IF NOT EXISTS maven;
USE maven;

-- ========== 1. 主键与索引（导入后执行一次） ==========
ALTER TABLE sales ADD PRIMARY KEY (Sale_ID), ADD INDEX idx_date (Date);
ALTER TABLE products ADD PRIMARY KEY (Product_ID);
ALTER TABLE stores ADD PRIMARY KEY (Store_ID);
ALTER TABLE inventory ADD PRIMARY KEY (Store_ID, Product_ID);

-- ========== 2. 销售明细视图 ==========
CREATE OR REPLACE VIEW v_sales AS
SELECT s.Sale_ID, s.Date, s.Store_ID, s.Product_ID, s.Units,
       p.Product_Name, p.Product_Category,
       st.Store_Name, st.Store_City, st.Store_Location,
       s.Units * p.Product_Price AS revenue,
       s.Units * (p.Product_Price - p.Product_Cost) AS profit
FROM sales s
JOIN products p ON s.Product_ID = p.Product_ID
JOIN stores st ON s.Store_ID = st.Store_ID;

-- ========== 3. 经营概况与趋势 ==========
-- 3.1 同期对比（两年均取 1-9 月）
SELECT YEAR(Date) AS yr,
       SUM(Units) AS units,
       ROUND(SUM(revenue), 2) AS revenue,
       ROUND(SUM(profit), 2) AS profit,
       ROUND(SUM(profit) / SUM(revenue), 4) AS margin
FROM v_sales
WHERE MONTH(Date) <= 9
GROUP BY yr;

-- 3.2 月度趋势与环比
WITH m AS (
  SELECT DATE_FORMAT(Date, '%Y-%m') AS ym,
         SUM(revenue) AS revenue, SUM(profit) AS profit
  FROM v_sales
  GROUP BY ym
)
SELECT ym, revenue, profit,
       ROUND(revenue / LAG(revenue) OVER (ORDER BY ym) - 1, 4) AS mom
FROM m
ORDER BY ym;

-- 3.3 各品类利润同比
SELECT Product_Category,
       SUM(CASE WHEN YEAR(Date) = 2022 THEN profit ELSE 0 END) AS profit_2022,
       SUM(CASE WHEN YEAR(Date) = 2023 THEN profit ELSE 0 END) AS profit_2023
FROM v_sales
WHERE MONTH(Date) <= 9
GROUP BY Product_Category
ORDER BY profit_2023 DESC;

-- ========== 4. 商品下钻 ==========
-- 4.1 各商品利润变化（从下降到增长）
SELECT Product_Category, Product_Name,
       SUM(IF(YEAR(Date) = 2022, Units, 0))  AS units_2022,
       SUM(IF(YEAR(Date) = 2023, Units, 0))  AS units_2023,
       SUM(IF(YEAR(Date) = 2022, profit, 0)) AS profit_2022,
       SUM(IF(YEAR(Date) = 2023, profit, 0)) AS profit_2023,
       ROUND(SUM(profit) / SUM(revenue), 3)  AS margin
FROM v_sales
WHERE MONTH(Date) <= 9
GROUP BY Product_Category, Product_Name
ORDER BY SUM(IF(YEAR(Date) = 2023, profit, -profit));

-- 4.2 Colorbuds 月销量与在售门店数
SELECT DATE_FORMAT(Date, '%Y-%m') AS ym,
       SUM(Units) AS units,
       COUNT(DISTINCT Store_ID) AS selling_stores
FROM v_sales
WHERE Product_Name = 'Colorbuds'
GROUP BY ym
ORDER BY ym;

-- 4.3 Colorbuds 当前库存
SELECT COUNT(*) AS stock_records,
       SUM(i.Stock_On_Hand = 0) AS zero_stock_stores,
       SUM(i.Stock_On_Hand) AS total_stock
FROM inventory i
JOIN products p ON i.Product_ID = p.Product_ID
WHERE p.Product_Name = 'Colorbuds';

-- ========== 5. 库存分析 ==========
-- 假设：按近 30 天日均销量；可售天数 <7 缺货风险，7-30 正常，>30 积压
CREATE OR REPLACE VIEW v_stock AS
WITH d AS (
  SELECT Store_ID, Product_ID, SUM(Units) / 30 AS daily_units
  FROM sales
  WHERE Date > (SELECT DATE_SUB(MAX(Date), INTERVAL 30 DAY) FROM sales)
  GROUP BY Store_ID, Product_ID
)
SELECT st.Store_ID, st.Store_Name, p.Product_ID, p.Product_Name,
       COALESCE(i.Stock_On_Hand, 0) AS stock,
       COALESCE(d.daily_units, 0) AS daily_units,
       COALESCE(i.Stock_On_Hand, 0) / d.daily_units AS days_cover,
       COALESCE(i.Stock_On_Hand, 0) * p.Product_Cost AS stock_cost,
       CASE
         WHEN d.daily_units IS NULL THEN '滞销'
         WHEN COALESCE(i.Stock_On_Hand, 0) / d.daily_units < 7 THEN '缺货风险'
         WHEN COALESCE(i.Stock_On_Hand, 0) / d.daily_units <= 30 THEN '正常'
         ELSE '积压'
       END AS stock_status
FROM stores st
CROSS JOIN products p
LEFT JOIN inventory i
  ON i.Store_ID = st.Store_ID AND i.Product_ID = p.Product_ID
LEFT JOIN d
  ON d.Store_ID = st.Store_ID AND d.Product_ID = p.Product_ID
WHERE d.daily_units IS NOT NULL OR i.Stock_On_Hand > 0;

-- 5.1 各库存状态汇总
SELECT stock_status,
       COUNT(*) AS combos,
       SUM(stock) AS units,
       ROUND(SUM(stock_cost), 0) AS stock_cost
FROM v_stock
GROUP BY stock_status;
