FROM python:3.12-slim

WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1
ENV PYTHONPATH=/app/src
ENV PORT=8080
ENV PIP_DISABLE_PIP_VERSION_CHECK=1
ENV PIP_ROOT_USER_ACTION=ignore

COPY app/requirements.lock /tmp/requirements.lock

RUN pip install --no-cache-dir -r /tmp/requirements.lock

COPY app /app
COPY tools /app/tools
COPY templates_draft /app/templates_draft

RUN pip install --no-cache-dir --no-deps .

EXPOSE 8080
CMD ["sh", "-c", "uvicorn fichas.main:app --host 0.0.0.0 --port ${PORT}"]
