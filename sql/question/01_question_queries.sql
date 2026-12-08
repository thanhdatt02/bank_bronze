-- =============================================================
-- Phần 1 — SQL Analytics Queries
-- Dataset: banking_raw (Bronze / source mirror)
-- Thay {project} và {raw_dataset} bằng giá trị thực tế. hoặc trực tiếp tên bẳng nếu dùng sql trực tiếp
-- Ví dụ: `my-project.banking_raw.customers` hoặc `public.customers`
-- =============================================================

-- ─────────────────────────────────────────────────────────────
-- Câu 1: Khách hàng ở Hà Nội, sắp xếp created_at giảm dần
-- ─────────────────────────────────────────────────────────────
SELECT
    customer_code,
    full_name,
    city,
    customer_segment
FROM `{project}.{raw_dataset}.customers`
WHERE city like '%Ha Noi%'
ORDER BY created_at DESC;


-- ─────────────────────────────────────────────────────────────
-- Câu 2: Đếm giao dịch theo status (GROUP BY + COUNT)
-- ─────────────────────────────────────────────────────────────
SELECT
    status,
    COUNT(*) AS so_luong
FROM `{project}.{raw_dataset}.transactions`
GROUP BY status
ORDER BY so_luong DESC;


-- ─────────────────────────────────────────────────────────────
-- Câu 3: Top 20 giao dịch amount cao nhất + branch_name
--         (JOIN + CTE + Window Function)
-- ─────────────────────────────────────────────────────────────
WITH ranked_tx AS (
    SELECT
        t.transaction_reference,
        t.amount,
        t.branch_id,
        t.transaction_time,
        ROW_NUMBER() OVER (ORDER BY t.amount DESC) AS rn
    FROM `{project}.{raw_dataset}.transactions` t
)
SELECT
    r.transaction_reference,
    r.amount,
    b.branch_name,
    r.transaction_time
FROM ranked_tx r
LEFT JOIN `{project}.{raw_dataset}.branches` b
    ON b.branch_id = r.branch_id
WHERE r.rn <= 20
ORDER BY r.amount DESC;


-- ─────────────────────────────────────────────────────────────
-- Câu 4: Tổng amount SUCCESS theo khách hàng (chủ tài khoản nguồn)
--         JOIN nhiều bảng + GROUP BY, top 10
-- ─────────────────────────────────────────────────────────────
SELECT
    c.customer_code,
    c.full_name,
    SUM(t.amount) AS tong_amount
FROM `{project}.{raw_dataset}.transactions` t
JOIN `{project}.{raw_dataset}.accounts` a
    ON a.account_id = t.source_account_id
JOIN `{project}.{raw_dataset}.customers` c
    ON c.customer_id = a.customer_id
WHERE t.status = 'SUCCESS'
GROUP BY
    c.customer_code,
    c.full_name
ORDER BY tong_amount DESC
LIMIT 10;


-- ─────────────────────────────────────────────────────────────
-- Câu 5: Transaction có > 2 lần đổi trạng thái
--         + chuỗi trạng thái theo thứ tự thời gian
-- ─────────────────────────────────────────────────────────────
WITH change_counts AS (
    SELECT
        transaction_id,
        COUNT(*) AS so_lan_doi
    FROM `{project}.{raw_dataset}.transaction_status_history`
    GROUP BY transaction_id
    HAVING COUNT(*) > 2
),
history_detail AS (
    SELECT
        h.transaction_id,
        h.old_status,
        h.new_status,
        h.event_time
    FROM `{project}.{raw_dataset}.transaction_status_history` h
    INNER JOIN change_counts cc
        ON cc.transaction_id = h.transaction_id
)
SELECT
    transaction_id,
    old_status,
    new_status,
    event_time
FROM history_detail
ORDER BY
    transaction_id,
    event_time;


-- ─────────────────────────────────────────────────────────────
-- Câu 6: Số khách hàng mỗi phân khúc customer_segment
-- ─────────────────────────────────────────────────────────────
SELECT
    customer_segment,
    COUNT(*) AS so_khach_hang
FROM `{project}.{raw_dataset}.customers`
GROUP BY customer_segment
ORDER BY so_khach_hang DESC;


-- ─────────────────────────────────────────────────────────────
-- Câu 7: Top 10 chi nhánh có nhiều tài khoản ĐANG MỞ nhất
-- ─────────────────────────────────────────────────────────────
SELECT
    b.branch_name,
    b.city,
    COUNT(a.account_id) AS so_tai_khoan
FROM `{project}.{raw_dataset}.accounts` a
JOIN `{project}.{raw_dataset}.branches` b
    ON b.branch_id = a.branch_id
WHERE a.account_status = 'ACTIVE'
GROUP BY
    b.branch_name,
    b.city
ORDER BY so_tai_khoan DESC
LIMIT 10;


-- ─────────────────────────────────────────────────────────────
-- Câu 8: Tỷ lệ giao dịch thất bại theo kênh
-- ─────────────────────────────────────────────────────────────
SELECT
    ch.channel_name,
    COUNT(*)                                                      AS tong_giao_dich,
    COUNTIF(t.status = 'FAILED')                                  AS so_that_bai,
    ROUND(
        SAFE_DIVIDE(COUNTIF(t.status = 'FAILED'), COUNT(*)) * 100,
        2
    )                                                             AS ty_le_that_bai_pct
FROM `{project}.{raw_dataset}.transactions` t
JOIN `{project}.{raw_dataset}.channels` ch
    ON ch.channel_id = t.channel_id
GROUP BY ch.channel_name
ORDER BY ty_le_that_bai_pct DESC;


-- ─────────────────────────────────────────────────────────────
-- Câu 9: Mỗi ngày trong 30 ngày gần nhất: số GD + tổng giá trị
-- ─────────────────────────────────────────────────────────────
SELECT
    DATE(transaction_time) AS ngay_giao_dich,
    COUNT(*)               AS so_giao_dich,
    SUM(amount)            AS tong_gia_tri
FROM `{project}.{raw_dataset}.transactions`
WHERE transaction_time >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 30 DAY)
GROUP BY ngay_giao_dich
ORDER BY ngay_giao_dich DESC;


-- ─────────────────────────────────────────────────────────────
-- Câu 10: Top 5 ngành hàng (merchant_category) SUCCESS
-- ─────────────────────────────────────────────────────────────
SELECT
    m.merchant_category,
    SUM(t.amount) AS tong_gia_tri_thanh_cong,
    COUNT(*)      AS so_giao_dich
FROM `{project}.{raw_dataset}.transactions` t
JOIN `{project}.{raw_dataset}.merchants` m
    ON m.merchant_id = t.merchant_id
WHERE t.status = 'SUCCESS'
GROUP BY m.merchant_category
ORDER BY tong_gia_tri_thanh_cong DESC
LIMIT 5;
