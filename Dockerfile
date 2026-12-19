FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# Base de fusos IANA para zoneinfo, sem depender do tzdata do sistema da imagem.
RUN pip install --no-cache-dir tzdata

COPY loja/ loja/
COPY dados/ dados/

CMD ["python", "-m", "loja"]
