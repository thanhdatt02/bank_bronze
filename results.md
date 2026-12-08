## 1. Cài đặt môi trường local

```bash
# 1. Di chuyển vào thư mục project
cd /path_project

# 2. Tạo và kích hoạt virtual environment
python3 -m venv .venv
source .venv/bin/activate        # Linux/macOS
# .venv\Scripts\activate         # Windows

# 3. Cài package etl + toàn bộ dependencies (bao gồm pytest)
pip install -e ".[dev]"

# 4. Xác nhận cài thành công
python -c "import etl; print('etl package OK')"
```
---

## 2. chay main.py de tao va day data len bigquery
```bash
python main.py
```


![alt text](image.png)

### data tren BigQuery

![alt text](image-1.png)

![alt text](image-2.png)