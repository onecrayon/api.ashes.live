FROM python:3.13.18 AS development_build

# This is only available at build, and is a required variable
ARG ENV
# We need to map to the host system's user/group to ensure that anything in the container that
#  writes to the shared volume doesn't end up mapping it to the host's root user. To do this,
#  we have to pass through the numeric user and group IDs and setup a container-side home
#  directory to ensure things that write caches to home don't fail
ARG UID
ARG GID

RUN groupadd --gid "${GID}" dev \
 && useradd --uid "${UID}" --gid "${GID}" --create-home --shell /bin/bash dev

# These provide default environment variable definitions; can be overridden at runtime through
#  `-e` commandline argument or env_file
ENV ENV=${ENV} \
  # Local dev:dev usergroup
  HOME=/home/dev \
  PATH="/home/dev/.local/bin:${PATH}" \
  # python:
  PYTHONFAULTHANDLER=1 \
  PYTHONUNBUFFERED=1 \
  PYTHONHASHSEED=random \
  PYTHONPATH="${PYTHONPATH}:/code" \
  # pip:
  PIP_NO_CACHE_DIR=off \
  PIP_DISABLE_PIP_VERSION_CHECK=on \
  PIP_DEFAULT_TIMEOUT=100 \
  # poetry:
  POETRY_VERSION=2.5.2 \
  POETRY_VIRTUALENVS_CREATE=false \
  POETRY_CACHE_DIR='/var/cache/pypoetry'

# System deps:
RUN apt-get update \
  && apt-get install --no-install-recommends -y \
    bash \
    build-essential \
    curl \
    gettext \
    git \
    libpq-dev \
    wget \
    make \
  # Cleaning cache:
  && apt-get autoremove && apt-get clean && rm -rf /var/lib/apt/lists/* \
  # Update setuptools so that pytest-cov works
  && pip install --upgrade setuptools \
  # Installing `poetry` package manager:
  # https://github.com/python-poetry/poetry
  && pip install "poetry==$POETRY_VERSION" && poetry --version

# Copy only requirements, to cache them in docker layer (volume is not available on build)
WORKDIR /code
COPY ./poetry.lock ./pyproject.toml /code/

# Project initialization:
RUN echo "$ENV" \
  && poetry install --no-root --no-interaction --no-ansi \
    $(if [ "$ENV" = 'production' ]; then echo '--only main'; fi) \
  # Cleaning poetry installation's cache for production:
  && if [ "$ENV" = 'production' ]; then rm -rf "$POETRY_CACHE_DIR"; fi

# This is a special case used as a code entrypoint:
COPY ./docker/gunicorn.sh /
RUN chmod +x '/gunicorn.sh'

USER dev


# The following stage is only for production deployments.
# (The development_build sets things up for a full local stack; this step
# copies in the code so we don't need volumes)
FROM development_build AS production_build
# Setting up proper permissions:
RUN groupadd -r web && mkdir -p /home/web \
  && useradd -d /home/web -r -g web web \
  && chown web:web -R /code && chown web:web -R /home/web
# Running as non-root user:
USER web
COPY --chown=web:web ./alembic.ini /code/
COPY --chown=web:web ./api /code/api
COPY --chown=web:web ./email_templates /code/email_templates
COPY --chown=web:web ./migrations /code/migrations
