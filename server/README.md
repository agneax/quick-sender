# Quick Sender Signaling Server

Lightweight WebSocket signaling server for WebRTC (`/v1/ws`), built with Rust and Axum.

## Run Locally

```bash
cargo run --package server
```

## Run Tests

```bash
cargo test --package server
```

## Docker

```bash
docker build -t quick-sender-server -f server/Dockerfile .
docker run -p 8080:8080 quick-sender-server
```
