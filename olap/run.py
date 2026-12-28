"""Выполняет OLAP-запросы к хранилищу и сохраняет результаты в olap/results/*.csv."""

import csv
from pathlib import Path

import clickhouse_connect

HERE = Path(__file__).parent


def main() -> None:
    client = clickhouse_connect.get_client(host="localhost", port=18123, username="dwh", password="dwh")
    out_dir = HERE / "results"
    out_dir.mkdir(exist_ok=True)
    for sql_file in sorted(HERE.glob("*.sql")):
        result = client.query(sql_file.read_text(encoding="utf-8"))
        out = out_dir / f"{sql_file.stem}.csv"
        with out.open("w", newline="", encoding="utf-8") as f:
            writer = csv.writer(f)
            writer.writerow(result.column_names)
            writer.writerows(result.result_rows)
        print(f"\n== {sql_file.name} ({len(result.result_rows)} строк) -> {out.relative_to(HERE.parent)}")
        for row in result.result_rows[:40]:
            print("  ", " | ".join(str(v) for v in row))


if __name__ == "__main__":
    main()
