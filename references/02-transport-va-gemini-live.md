# 02. Transport WhatsApp và Gemini Live

## Vấn đề: TLS trực tiếp hỏng

- TLS trực tiếp tới `web.whatsapp.com` và `g.whatsapp.net` lỗi
  `WRONG_VERSION_NUMBER`. Một middlebox trả plain HTTP thay vì TLS.
- Qua egress CONNECT proxy, `web.whatsapp.com` bắt tay TLS 1.3 và websocket
  101 thành công. Nhưng whatsapp-rust không đọc biến proxy nên cứ đi đường
  trực tiếp. Triệu chứng: pair lỗi `Failed to connect: failed to open
  transport`, timeout socket 30 giây, không tạo QR.
- Cùng lỗi với `generativelanguage.googleapis.com:443`: TLS trực tiếp lỗi
  `WRONG_VERSION_NUMBER` (kiểm chứng bằng openssl và python ssl, cả có và
  không có ALPN). Curl chạy được chỉ vì curl dùng biến `HTTPS_PROXY`.
- Log gốc: `~/workspace/hermes-install/fix-transport.log`.

## Cách sửa: forwarder Python TCP

- File `scripts/py-forward2.py` trong skill này. Nó lắng nghe trên
  `<listen_ip>:443`, mở `CONNECT <target>:443` qua egress proxy lấy từ biến
  môi trường `HTTPS_PROXY` (rồi `https_proxy`, `HTTP_PROXY`, `http_proxy`),
  kèm header `Proxy-Authorization: Basic` nếu proxy URL có user và password,
  rồi relay byte thô cả hai chiều bằng hai thread. Không ghi log secret.
- 5 forwarder (xem SKILL.md mục 3). Chạy bằng `nohup python3
  py-forward2.py <target> <listen_ip> > <log> 2>&1 &`.
- Socat đã thử và làm hỏng TLS với client không phải curl. Đừng dùng socat.
- Mọi lệnh sidecar và pair chạy trong namespace `unshare -rm` với file
  `/etc/hosts` đã ghi đè được bind-mount. Xem `scripts/serve-launcher.sh`
  và `scripts/send-launcher.sh`.

## Gemini Live: ba lần sửa liên tiếp

### Sửa 1: forwarder cho Gemini

- Sidecar `gemini.rs` dùng tokio-tungstenite nối thẳng tới
  `wss://generativelanguage.googleapis.com/ws/...`, không hỗ trợ proxy.
  Lỗi: `voice model unavailable: connecting to Gemini Live: IO error:
  received corrupt message of type InvalidContentType`.
- Sửa: thêm forwarder 127.0.0.4 và ghi đè host trong `serve-launcher.sh`.
- Log: `~/workspace/hermes-install/fix-voice-model.log`.

### Sửa 2: tin CA của proxy (UnknownIssuer)

- Sau sửa 1, lỗi mới: `invalid peer certificate: UnknownIssuer`. Egress
  proxy MITM TLS với issuer "Hatch Sandbox Egress CA, O=Hatch". Hệ thống tin
  CA này (`/etc/ssl/certs/hatch-egress-ca.pem`) nhưng sidecar dùng
  tokio-tungstenite với feature `rustls-tls-webpki-roots` (chỉ roots Mozilla,
  bỏ qua system store).
- Sửa trong `sidecar/Cargo.toml`:
  - `tokio-tungstenite = { version = "0.28", features =
    ["rustls-tls-native-roots"] }` (thay cho `rustls-tls-webpki-roots`)
  - Thêm dep `rustls-native-certs = "0.8"`.
- Máy chưa có cargo hay rustc nên cài Rust bằng rustup trước.
- Build release mất 20m46s, binary mới 34,7 MB. Binary gốc được sao lưu tại
  `~/workspace/hermes-install/hermes-wa-voice.orig`.

### Sửa 3: vá tungstenite, kiểm tra Connection header theo token

- Sau sửa 2, lỗi mới: `WebSocket protocol error: No "Connection: upgrade"
  header`. Bắt tay thô qua forwarder 127.0.0.4 trả `HTTP/1.1 101 Switching
  Protocols` với `Upgrade: websocket` và `Connection: upgrade, close`.
  Proxy MITM thêm `, close` vào header Connection.
- Tungstenite 0.28, hàm `verify_response` trong `src/handshake/client.rs`,
  yêu cầu giá trị header Connection bằng tuyệt đối "Upgrade"
  (`eq_ignore_ascii_case`). RFC 6455 mục 4.1 bước 3 chỉ yêu cầu header CHỨA
  một token "Upgrade", nên kiểm tra nghiêm ngặt này sai với giá trị đa token.
- Sửa: vendor tungstenite 0.28.0, thay đoạn kiểm tra đó bằng kiểm tra theo
  token. Đoạn code đã vá (trong `vendor/tungstenite-0.28.0-patched/src/handshake/client.rs`):

```rust
if !headers
    .get("Connection")
    .and_then(|h| h.to_str().ok())
    .map(|h| h.split(',').any(|t| t.trim().eq_ignore_ascii_case("Upgrade")))
    .unwrap_or(false)
{
    return Err(Error::Protocol(ProtocolError::MissingConnectionUpgradeHeader));
}
```

- Thêm vào `sidecar/Cargo.toml`:
  - `[patch.crates-io]`
  - `tungstenite = { path = "<đường dẫn tới bản đã vá>" }`
- Build sau vá mất 13m15s. Từ cuộc gọi test 6 trở đi, Gemini Live nối được
  và không còn lỗi voice model.
