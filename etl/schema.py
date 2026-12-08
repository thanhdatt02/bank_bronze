from google.cloud import bigquery

from .clients import table_id

# Metadata columns appended to every Bronze (raw) table
_METADATA_SCHEMA = [
    bigquery.SchemaField("_source_system",  "STRING",    mode="NULLABLE"),
    bigquery.SchemaField("_source_table",   "STRING",    mode="NULLABLE"),
    bigquery.SchemaField("_ingestion_time", "TIMESTAMP", mode="NULLABLE"),
    bigquery.SchemaField("_batch_id",       "STRING",    mode="NULLABLE"),
    bigquery.SchemaField("_record_hash",    "STRING",    mode="NULLABLE"),
]


def raw_schema(table):
    """
    Build BigQuery schema for a Bronze raw table.
    = business columns (from tables.py) + metadata columns.
    """
    schema = []
    for column_name, column_type in table["columns"].items():
        schema.append(bigquery.SchemaField(column_name, column_type, mode="NULLABLE"))
    schema.extend(_METADATA_SCHEMA)
    return schema


def create_raw_table(client, config, table):
    raw_dataset = config["bigquery"]["raw_dataset"]
    bq_table = bigquery.Table(
        table_id(config, raw_dataset, table["name"]),
        schema=raw_schema(table),
    )
    client.create_table(bq_table, exists_ok=True)
