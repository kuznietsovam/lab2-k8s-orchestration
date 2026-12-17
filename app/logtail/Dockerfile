FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1
WORKDIR /srv
COPY logtail.py .
RUN useradd -u 10001 -m app
USER 10001
EXPOSE 8080
CMD ["python", "logtail.py"]
