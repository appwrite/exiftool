# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183

FROM golang:1.27-trixie@sha256:0265811751813d84b20ece57dc7af6c2f9832595c5e8dc3d138f05aca9f9bf28 AS builder
ARG VERSION=dev
ARG COMMIT=unknown
ADD --checksum=sha256:5f4c81d34ad406538c2871ad72dbfceb5d9b412b2f16cbbeb4d712d270846667 \
    https://cpan.metacpan.org/authors/id/E/EX/EXIFTOOL/Image-ExifTool-13.55.tar.gz /tmp/exiftool.tgz
RUN mkdir -p /opt/exiftool \
    && tar -xzf /tmp/exiftool.tgz --strip-components=1 -C /opt/exiftool \
       Image-ExifTool-13.55/exiftool Image-ExifTool-13.55/lib Image-ExifTool-13.55/README

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -trimpath \
    -ldflags="-s -w -X main.version=${VERSION} -X main.commit=${COMMIT}" \
    -o /out/exiftool-server ./cmd/exiftool-server

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
RUN apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends curl perl \
    && rm -rf /var/lib/apt/lists/*
COPY --from=builder /out/exiftool-server /usr/local/bin/exiftool-server
COPY --chmod=0555 healthcheck.sh /usr/local/bin/healthcheck
COPY --from=builder /opt/exiftool /opt/exiftool
WORKDIR /opt
ENV ADDR=:8080 \
    EXIFTOOL_PATH=/opt/exiftool/exiftool
USER 65532:65532
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=15s --retries=3 \
  CMD ["healthcheck"]
ENTRYPOINT ["/usr/local/bin/exiftool-server"]
