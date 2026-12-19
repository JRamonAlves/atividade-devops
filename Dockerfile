FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

COPY loja/ loja/
COPY dados/ dados/

CMD ["python", "-m", "loja"]
