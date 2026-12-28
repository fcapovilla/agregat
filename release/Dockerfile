# ./Dockerfile

# Extend from the official Elixir image
# OTP 25 keeps compatibility with the pinned Ecto 3.7 dependencies.
FROM elixir:1.14-otp-25

# Bullseye is EOL and its security repo no longer serves package files,
# so only the main repo is used (it still carries all needed packages).
RUN find /etc/apt -name '*.list' -exec sed -i '/debian-security/d' {} + && \
  apt-get update && \
  apt-get install -y postgresql-client curl && \
  apt-get install -y build-essential && \
  apt-get install -y erlang-dev erlang-public-key

# Install hex package manager
# By using --force, we don’t need to type “Y” to confirm the installation
RUN mix local.hex --force
RUN mix local.rebar --force

ENV MIX_ENV=prod
ENV PORT=4000

# Create app directory and copy the Elixir projects into it
RUN mkdir /app
COPY . /app
WORKDIR /app

# Compile the project
RUN mix deps.get --only prod
RUN mix compile
RUN mix phx.digest.clean --all

# OTP 25 cannot validate GitHub's certificate chain, so dart-sass is
# fetched with curl and pre-placed where the dart_sass package looks for
# it, skipping its own download. Keep the version in sync with
# config/config.exs.
RUN curl -fsSL https://github.com/sass/dart-sass/releases/download/1.43.4/dart-sass-1.43.4-linux-x64.tar.gz -o /tmp/dart-sass.tgz && \
  tar -xzf /tmp/dart-sass.tgz -C /tmp dart-sass/sass && \
  mkdir -p /app/_build && \
  mv /tmp/dart-sass/sass /app/_build/sass && \
  chmod +x /app/_build/sass && \
  rm /tmp/dart-sass.tgz

RUN mix assets.deploy

CMD ["/app/release/entrypoint.sh"]
