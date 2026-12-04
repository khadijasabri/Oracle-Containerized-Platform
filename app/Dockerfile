FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
# Unprivileged user; no credential is stored in the image
RUN useradd --no-create-home --uid 10001 appuser
USER appuser
CMD ["python", "app.py"]
