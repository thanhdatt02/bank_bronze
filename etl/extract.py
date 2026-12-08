import hashlib
import json
import uuid
from datetime import datetime, timezone

import pandas as pd
from google.cloud import bigquery

from .clients import connect_bigquery, connect_postgres, table_id
from .schema import raw_schema
from .settings import load_config
from .tables import SOURCE_TABLES
from .watermark import get_watermark, set_watermark


def build_extract_query(table, last_watermark):
    columns = ", ".join(table["columns"].keys())
    watermark = table["watermark"]

    if last_watermark is None:
        return f"SELECT {columns} FROM {table['name']} ORDER BY {watermark}"

    return f"SELECT {columns} FROM {table['name']} WHERE {watermark} > '{last_watermark}' ORDER BY {watermark}"


def to_dataframe(table, rows):
    column_names = list(table["columns"].keys())
    return pd.DataFrame(rows, columns=column_names)


def _stable_hash(row_dict: dict) -> str:
    """SHA-256 hash of a row (sorted keys → deterministic)."""
    serialised = json.dumps(row_dict, sort_keys=True, default=str)
    return hashlib.sha256(serialised.encode()).hexdigest()


def enrich_with_metadata(dataframe: pd.DataFrame, table: dict, config: dict, batch_id: str) -> pd.DataFrame:
    """
    Thêm metadata columns vào DataFrame trước khi load lên Bronze (raw) layer.

    Columns được thêm:
      _source_system  : tên hệ thống nguồn (CORE_BANKING)
      _source_table   : tên bảng nguồn
      _ingestion_time : thời điểm load (UTC)
      _batch_id       : UUID của lần chạy pipeline
      _record_hash    : SHA-256 của toàn bộ business columns (dùng để detect thay đổi)
    """
    if dataframe.empty:
        for col in ("_source_system", "_source_table", "_ingestion_time", "_batch_id", "_record_hash"):
            dataframe[col] = pd.Series(dtype="object")
        return dataframe

    now = datetime.now(tz=timezone.utc)
    business_cols = list(table["columns"].keys())

    dataframe = dataframe.copy()
    dataframe["_source_system"]  = config.get("source_system", "CORE_BANKING")
    dataframe["_source_table"]   = table["name"]
    dataframe["_ingestion_time"] = now
    dataframe["_batch_id"]       = batch_id
    dataframe["_record_hash"]    = dataframe[business_cols].apply(
        lambda row: _stable_hash(row.to_dict()), axis=1
    )
    return dataframe


def load_to_bigquery_raw(client, config, table, dataframe):
    if dataframe.empty:
        return

    schema = raw_schema(table)
    job_config = bigquery.LoadJobConfig(
        write_disposition=bigquery.WriteDisposition.WRITE_APPEND,
        schema=schema,
    )
    load_job = client.load_table_from_dataframe(
        dataframe[[field.name for field in schema]],
        table_id(config, config["bigquery"]["raw_dataset"], table["name"]),
        job_config=job_config,
    )
    load_job.result()


def run():
    config = load_config()
    client = connect_bigquery(config)
    batch_id = str(uuid.uuid4())       # UUID duy nhất cho mỗi lần chạy pipeline

    print(f"Starting raw load. batch_id={batch_id}")

    with connect_postgres(config) as source_conn:
        for table in SOURCE_TABLES:
            last_watermark = get_watermark(client, config, table["name"])
            sql = build_extract_query(table, last_watermark)
            rows = list(source_conn.execute(sql).fetchall())

            dataframe = to_dataframe(table, rows)
            dataframe = enrich_with_metadata(dataframe, table, config, batch_id)
            load_to_bigquery_raw(client, config, table, dataframe)

            new_watermark = last_watermark
            if rows:
                new_watermark = rows[-1][table["watermark"]]
                set_watermark(client, config, table["name"], new_watermark)

            print(f"  raw.{table['name']}: {len(rows)} rows | watermark {last_watermark} -> {new_watermark}")

    print("Raw load complete.")


if __name__ == "__main__":
    run()
