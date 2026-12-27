# GPU image for the Dripd AI service. Models download on first start into /models:
# mount a volume there so restarts don't fetch them again.
FROM pytorch/pytorch:2.5.1-cuda12.4-cudnn9-runtime

WORKDIR /srv
COPY pyproject.toml ./
COPY dripd_ai ./dripd_ai
RUN pip install --no-cache-dir '.[models]'

ENV HF_HOME=/models/hf \
    U2NET_HOME=/models/u2net \
    PYTHONUNBUFFERED=1

EXPOSE 8000
# One worker: the models live in GPU memory once.
CMD ["uvicorn", "dripd_ai.api:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "1"]
