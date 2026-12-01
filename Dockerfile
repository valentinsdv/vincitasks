# Étape build 
FROM python:3.12-slim AS build

WORKDIR /app
COPY requirements.txt .
RUN pip install --prefix=/install --no-cache-dir -r requirements.txt

# Image finale
FROM python:3.12-slim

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