# Banking ELT Pipeline

Pipeline ELT: `PostgreSQL source → BigQuery banking_raw (Bronze) → BigQuery banking_clean (Silver) → data quality checks`.

Đây là bản restructure "chuẩn production" của `Lesson_6_Lab_production`: logic ETL
được tách khỏi entrypoint và đóng gói thành package `etl/` cài được qua `pyproject.toml`,
có unit test thuần (không cần DB) trong `tests/`.

## 1. Cấu trúc folder

```text
lesson6/
├── pyproject.toml              # khai báo package + dependencies (Python ≥ 3.11)
├── requirements.txt            # pip fallback (nội dung giống pyproject.toml)
├── .env                        # biến môi trường thực tế (KHÔNG commit lên git)
├── etl/                        # package chứa toàn bộ logic ETL
│   ├── settings.py             # đọc .env → config dict, PROJECT_ROOT
│   ├── tables.py               # khai báo SOURCE_TABLES (11 bảng) + METADATA_COLUMNS
│   ├── clients.py              # connect Postgres/BigQuery, helper table_id, run_sql_file
│   ├── schema.py               # raw_schema() = business cols + 5 metadata cols
│   ├── watermark.py            # đọc/ghi watermark theo từng source table
│   ├── hashing.py              # json_value(), stable_record_hash()
│   ├── extract.py              # bước 02: extract Postgres → enrich metadata → load raw BQ
│   ├── load.py                 # bước 01: tạo dataset/table trên BigQuery
│   ├── transform.py            # bước 03: MERGE raw → clean
│   └── checks.py               # bước 04: data quality checks
├── sql/
│   ├── 00_create_bronze_tables.sql   # DDL Bronze (banking_raw): 11 bảng + metadata cols
│   ├── 01_create_clean_tables.sql    # DDL Silver (banking_clean): dim + fact tables
│   ├── 02_merge_dimensions.sql       # MERGE dim_* từ raw → clean
│   ├── 03_merge_facts.sql            # MERGE fact_* từ raw → clean
│   ├── 04_checks.sql                 # data quality checks SQL
│   └── analytics/
│       └── 01_part1_queries.sql      # 10 câu query nghiệp vụ (Part 1 bài tập)
├── scripts/                    # entrypoint CLI mỏng, chỉ gọi etl.*.run()
│   ├── 00_check_connection.py
│   ├── 01_init_bigquery.py
│   ├── 02_load_raw.py
│   ├── 03_transform_clean.py
│   ├── 04_check_result.py
│   ├── run_pipeline.py         # chạy 01→02→03→04 liên tiếp
│   └── run_manual_sql.py       # chạy tay .sql trong tests/manual_sql (debug)
└── tests/
    ├── test_extract.py         # unit test build_extract_query, to_dataframe
    ├── test_hashing.py         # unit test json_value, stable_record_hash
    └── manual_sql/             # .sql debug watermark trên BigQuery thật
        ├── 01_create_table_watermark.sql
        └── 02_upsert_watermark.sql
```

**Nguyên tắc tổ chức:**

- `etl/` chứa *logic* — import được, test được, không phụ thuộc CLI.
- `scripts/` là các *entrypoint* mỏng (vài dòng) gọi `etl.*.run()`. Chạy đúng thứ tự `00→01→02→03→04`.
- `tests/` chạy với `pytest` mà **không cần** kết nối Postgres hay BigQuery.
- `sql/` phân tách rõ Bronze DDL (`00_`), Silver DDL (`01_`), transform (`02_`, `03_`), checks (`04_`), analytics riêng.

---

## 2. Yêu cầu môi trường

| Thành phần | Phiên bản tối thiểu |
|---|---|
| Python | 3.11 |
| google-cloud-bigquery | 3.25.0 |
| pandas | 2.2.2 |
| psycopg[binary] | 3.2.1 |
| pyarrow | 16.1.0 |
| python-dotenv | 1.0.1 |
| pytest *(dev)* | ≥ 8.0 |

---

## 3. Cài đặt môi trường local

```bash
# 1. Di chuyển vào thư mục project
cd /home/ace/var/www/de/lesson6

# 2. Tạo và kích hoạt virtual environment
python3 -m venv .venv
source .venv/bin/activate        # Linux/macOS
# .venv\Scripts\activate         # Windows

# 3. Cài package etl + toàn bộ dependencies (bao gồm pytest)
pip install -e ".[dev]"

# 4. Xác nhận cài thành công
python -c "import etl; print('etl package OK')"
```

> **Lưu ý:** `pip install -e ".[dev]"` cài `etl/` ở chế độ **editable** — sửa code trong
> `etl/` không cần cài lại, `import etl` từ bất kỳ đâu (kể cả `scripts/`) đều thấy code mới.

---

## 4. Cấu hình `.env`

File `.env` đã có sẵn với các giá trị mẫu. Cập nhật các giá trị sau cho phù hợp môi trường:

```bash
# ── Source Database (PostgreSQL) ─────────────────────────────
PIPELINE_NAME=banking_bigquery_elt
SOURCE_DB_HOST=136.110.39.148
SOURCE_DB_PORT=15432
SOURCE_DB_NAME=core_banking
SOURCE_DB_USER=de_source_exporter
SOURCE_DB_PASSWORD=<mật_khẩu_thực_tế>

# ── Google BigQuery ───────────────────────────────────────────
# Đường dẫn tuyệt đối đến file service account JSON
GOOGLE_APPLICATION_CREDENTIALS=/home/ace/Downloads/citric-shine-515514-m7-b79d4e78936a.json
BQ_PROJECT_ID=<google_cloud_project_id>
BQ_LOCATION=asia-southeast1

# ── BigQuery Datasets ─────────────────────────────────────────
BQ_RAW_DATASET=banking_raw        # Bronze layer
BQ_CLEAN_DATASET=banking_clean    # Silver layer
BQ_OPS_DATASET=banking_ops        # Watermarks

# ── Bảo mật ───────────────────────────────────────────────────
HASH_SALT=<chuỗi_ngẫu_nhiên_dài_ít_nhất_32_ký_tự>
SOURCE_SYSTEM=CORE_BANKING
```

> **Lấy `BQ_PROJECT_ID`:** Mở Google Cloud Console → chọn project → copy Project ID.
> Nếu file service account JSON đã có trường `project_id`, có thể để `BQ_PROJECT_ID` trống.

---

## 5. Chạy test local (không cần DB)

Unit test kiểm tra logic thuần — **không cần** kết nối Postgres hay BigQuery:

```bash
# Chạy toàn bộ test suite
pytest

# Chạy kèm output chi tiết
pytest -v

# Chạy một file cụ thể
pytest tests/test_extract.py -v
pytest tests/test_hashing.py -v
```

Kết quả mong đợi:

```
tests/test_extract.py::test_build_extract_query_without_watermark_selects_everything PASSED
tests/test_extract.py::test_build_extract_query_with_watermark_filters_newer_rows    PASSED
tests/test_extract.py::test_to_dataframe_keeps_declared_column_order                 PASSED
tests/test_hashing.py::test_json_value_converts_non_json_native_types                PASSED
tests/test_hashing.py::test_stable_record_hash_ignores_key_order_and_extra_columns   PASSED
tests/test_hashing.py::test_stable_record_hash_changes_when_tracked_value_changes    PASSED

6 passed in X.XXs
```

**Test bao phủ những gì:**

| File test | Hàm được test | Điểm kiểm tra |
|---|---|---|
| `test_extract.py` | `build_extract_query()` | Không có `WHERE` khi watermark = None; có `WHERE updated_at > ...` khi có watermark |
| `test_extract.py` | `to_dataframe()` | Thứ tự cột giữ nguyên theo khai báo trong `tables.py` |
| `test_hashing.py` | `json_value()` | Chuyển đổi đúng `date`, `datetime`, `Decimal` sang string |
| `test_hashing.py` | `stable_record_hash()` | Hash không phụ thuộc thứ tự key; thay đổi giá trị → hash khác |

---

## 6. Kiểm tra kết nối thực tế

Sau khi cấu hình `.env`, kiểm tra kết nối tới cả hai hệ thống:

```bash
python scripts/00_check_connection.py
```

Kết quả mong đợi:

```
Checking PostgreSQL source connection...
PostgreSQL OK. transactions=<số_dòng>
Checking BigQuery connection...
BigQuery OK. project=<project_id> result=1
```

Nếu lỗi PostgreSQL — kiểm tra `SOURCE_DB_HOST`, `SOURCE_DB_PASSWORD`, tường lửa.  
Nếu lỗi BigQuery — kiểm tra `GOOGLE_APPLICATION_CREDENTIALS`, quyền `roles/bigquery.dataEditor`.

---

## 7. Chạy pipeline đầy đủ

```bash
python scripts/run_pipeline.py
```

Lệnh này chạy lần lượt 4 bước:

```
$ python scripts/01_init_bigquery.py   # tạo datasets + tables (Bronze DDL + Silver DDL)
$ python scripts/02_load_raw.py        # extract Postgres → load vào banking_raw (Bronze)
$ python scripts/03_transform_clean.py # MERGE raw → banking_clean (Silver)
$ python scripts/04_check_result.py    # data quality checks (duplicate, null key, reconcile)
```

Hoặc chạy từng bước riêng lẻ:

```bash
python scripts/01_init_bigquery.py
python scripts/02_load_raw.py
python scripts/03_transform_clean.py
python scripts/04_check_result.py
```

**Ý nghĩa từng bước:**

| Bước | Script | Module | Việc làm |
|---|---|---|---|
| 01 | `01_init_bigquery.py` | `etl/load.py` | Tạo 3 dataset + Bronze tables (từ `sql/00_create_bronze_tables.sql`) + Silver tables (`sql/01_create_clean_tables.sql`) + bảng watermarks |
| 02 | `02_load_raw.py` | `etl/extract.py` | Extract từng bảng Postgres theo watermark, gắn metadata (`_batch_id`, `_record_hash`, ...), append vào `banking_raw` |
| 03 | `03_transform_clean.py` | `etl/transform.py` | Chạy `MERGE` SQL để upsert vào `banking_clean` (dim + fact) |
| 04 | `04_check_result.py` | `etl/checks.py` | Kiểm tra duplicate key, null FK, row count reconciliation. FAIL → exit code ≠ 0 |

---

## 8. Chạy lần thứ hai (incremental)

```bash
python scripts/run_pipeline.py
```

Pipeline dùng **watermark** để chỉ lấy data mới:

- **Lần đầu**: watermark = `None` → `SELECT ... FROM table ORDER BY updated_at` (toàn bộ).
- **Lần tiếp theo**: watermark = timestamp cuối → `SELECT ... WHERE updated_at > '<watermark>' ORDER BY updated_at`.

Watermark được lưu trong `banking_ops.watermarks` và cập nhật ngay sau bước 02.

> **Lưu ý:** Nếu bước 04 FAIL, watermark đã bị ghi và không tự lùi. Xem `tests/manual_sql/02_upsert_watermark.sql` để reset watermark thủ công khi cần.

---

## 9. BigQuery datasets sau khi chạy

| Dataset | Mục đích | Bảng |
|---|---|---|
| `banking_raw` | **Bronze** — append-only, mirror source | 11 bảng: `branches`, `customers`, `products`, `accounts`, `channels`, `transaction_types`, `currencies`, `merchants`, `cards`, `transactions`, `transaction_status_history` |
| `banking_clean` | **Silver** — dimensional model, merge idempotent | `dim_date`, `dim_customer`, `dim_account`, `dim_branch`, `dim_channel`, `dim_transaction_type`, `dim_currency`, `dim_merchant`, `fact_transaction`, `fact_transaction_status_event` |
| `banking_ops` | **Ops** — metadata pipeline | `watermarks` |

**Bronze schema (mỗi bảng raw):** business columns từ source + 5 metadata columns:

| Metadata column | Kiểu | Mô tả |
|---|---|---|
| `_source_system` | STRING | Hệ thống nguồn (`CORE_BANKING`) |
| `_source_table` | STRING | Tên bảng nguồn |
| `_ingestion_time` | TIMESTAMP | Thời điểm load vào BQ (UTC) |
| `_batch_id` | STRING | UUID của lần chạy pipeline |
| `_record_hash` | STRING | SHA-256 toàn bộ business columns |

---

## 10. Debug watermark thủ công

Khi cần kiểm tra hoặc reset watermark trực tiếp trên BigQuery:

```bash
python scripts/run_manual_sql.py
```

Chạy các file SQL trong `tests/manual_sql/`:
- `01_create_table_watermark.sql` — tạo lại bảng watermarks.
- `02_upsert_watermark.sql` — set/reset watermark cho một bảng cụ thể.

---

## 11. Kiểm tra kết nối source bằng psql

```bash
psql "postgresql://de_source_exporter:<password>@136.110.39.148:15432/core_banking" \
  -c "SELECT count(*) FROM transactions;"
```

User `de_source_exporter` chỉ có quyền `SELECT`. Không dùng admin user trong môi trường production.

---

## 12. Thứ tự học gợi ý

1. Đọc `etl/tables.py` → hiểu 11 source tables và schema.
2. Đọc `etl/extract.py` → hiểu watermark + metadata enrichment.
3. Đọc `sql/00_create_bronze_tables.sql` → hiểu Bronze DDL.
4. Đọc `etl/transform.py` + `sql/02_merge_dimensions.sql` + `sql/03_merge_facts.sql` → hiểu MERGE idempotent.
5. Chạy `pytest -v` → xem test thuần logic không cần DB.
6. Chạy pipeline lần 1, query `banking_raw.*` → thấy data + metadata columns.
7. Chạy pipeline lần 2 → thấy raw append thêm, clean không duplicate.
8. Query `banking_ops.watermarks` trước/sau để thấy mốc `updated_at` nhích lên.
9. Chạy `sql/analytics/01_part1_queries.sql` trên BigQuery Console → thực hành 10 câu query nghiệp vụ.
