# syntax=docker/dockerfile:1.4

# Use a recent PyTorch devel image. A devel image includes the CUDA
# toolkit and build essentials.
# NOTE: The repo's requirements.txt specifies PyTorch 1.10, but we use a
# modern base image for better performance and security. We ensure
# compatibility by using the PyTorch version from this base image.
FROM pytorch/pytorch:2.3.0-cuda12.1-cudnn8-devel

# Set CUDA_HOME to match the base image
ENV CUDA_HOME=/usr/local/cuda-12.1

# Set matplotlib backend to a non-interactive one to prevent errors in docker
ENV MPLBACKEND=agg

WORKDIR /app

# Copy requirements file first to leverage Docker layer caching.
# This layer will only be rebuilt if requirements.txt changes.
COPY requirements.txt .

# Install Python dependencies from requirements.txt.
# We filter out torch and torchvision as they are already provided by the
# PyTorch base image. This avoids version conflicts and leverages the
# pre-installed, optimized versions from the base image.
RUN grep -vE "torch|torchvision" requirements.txt > /tmp/requirements.txt && \
    pip install --no-cache-dir -r /tmp/requirements.txt && \
    rm /tmp/requirements.txt

# Copy the rest of the application source code.
# By installing dependencies first, we ensure that code changes don't
# trigger a full dependency re-installation, speeding up subsequent builds.
COPY . .

# Create an entrypoint script to run the experiment steps in sequence.
# This script is unchanged from the original logic.
COPY --chmod=755 <<'ENTRYPOINT' /app/entrypoint.sh
#!/usr/bin/env bash
set -euo pipefail

echo ">>> (1/2) Training teacher model (cnn.py)..."
python cnn.py

echo
echo ">>> (2/2) Running C2G-KD experiment (cgan_teacher_final.py)..."
echo "    This involves training a generator per class using the teacher,"
echo "    generating synthetic data, and then training a student model."
echo "    NOTE: This step is computationally intensive and will take a long time."
python cgan_teacher_final.py

echo
echo ">>> Experiment finished."
ENTRYPOINT

# Run the experiment
ENTRYPOINT ["/app/entrypoint.sh"]
