# Étape build 
FROM python:3.13-slim AS build

WORKDIR /app
COPY requirements.txt .
RUN pip install --prefix=/install --no-cache-dir -r requirements.txt

# Image finale
FROM python:3.13-slim

ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION} \
    VINCITASKS_DB=/tmp/vincitasks.db \
    PYTHONPATH=/app

# Utilisateur non root
RUN adduser --system --uid 10001 appuser

WORKDIR /app

# Copier uniquement le résultat de l'étape build
COPY --from=build /install /usr/local
# Copier le code applicatif
COPY app/ ./app/
COPY wsgi.py .

USER 10001

EXPOSE 8000

HEALTHCHECK --interval=10s --timeout=3s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/health')"

CMD ["gunicorn", "-b", "0.0.0.0:8000", "wsgi:app"]