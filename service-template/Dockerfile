FROM python:3.11-slim

WORKDIR /app

# Install dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy application
COPY app.py healthcheck.py ./

# Create non-root user
RUN useradd -m -u 1000 processor && \
    chown -R processor:processor /app

USER processor

# Health check using our script
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD python healthcheck.py

ENTRYPOINT ["python", "-u", "app.py"]