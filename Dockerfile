# syntax=docker/dockerfile:1

# ── Build ─────────────────────────────────────────────────────────────────────
# rust-version in Cargo.toml is 1.92. The build stage needs a C toolchain for
# ring; the official Rust slim image already ships one.
FROM rust:1.92-slim-bookworm AS builder

WORKDIR /build

COPY Cargo.toml Cargo.lock ./
COPY crates ./crates

# Keep the registry and target directories between builds. The binary is copied
# out inside the same layer because the target cache mount is not kept afterwards.
RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/build/target \
    cargo build --release --locked --bin oci-arm-catcher \
 && cp target/release/oci-arm-catcher /usr/local/bin/oci-arm-catcher

# ── Runtime ───────────────────────────────────────────────────────────────────
FROM debian:bookworm-slim AS runtime

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --create-home --uid 1000 --shell /usr/sbin/nologin catcher \
 && install -d -o catcher -g catcher /config

COPY --from=builder /usr/local/bin/oci-arm-catcher /usr/local/bin/oci-arm-catcher
COPY docker/entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod 0755 /usr/local/bin/docker-entrypoint.sh

# The OCI config and SSH public key are expected under $HOME (see the README):
#   $HOME/.oci/config   -> /home/catcher/.oci/config
#   $HOME/.ssh/*.pub    -> /home/catcher/.ssh/*.pub
# The .env file is read from the working directory.
ENV HOME=/home/catcher \
    OCI_ARM_CATCHER_NO_UPDATE_CHECK=1

WORKDIR /config
USER catcher

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["run"]
