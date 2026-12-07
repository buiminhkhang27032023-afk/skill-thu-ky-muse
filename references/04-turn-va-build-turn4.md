# 04. TURN Cloudflare và build-turn4

## UDP bị chặn hoàn toàn

- Bằng chứng (log `~/workspace/hermes-install/fix-voip-relay.log`):
  `sendto()` UDP tới relay Meta, tới 8.8.8.8:53, thậm chí tới 127.0.0.1
  loopback đều trả `PermissionError [Errno 1] Operation not permitted`.
  UDP IPv6, raw socket và `io_uring_setup` cũng bị chặn như vậy.
  `/proc/self/status` hiện `Seccomp: 2`, 4 filter, `NoNewPrivs: 1`.
  `unshare` không giúp. iptables và nft không dùng được.
- whatsapp-rust (rev 135e1ae) dùng UDP cứng cho VoIP (DTLS-over-UDP, SCTP,
  DataChannel) và không có tùy chọn TCP hay TURN. Vì vậy cuộc gọi không bao
  giờ có tiếng khi chạy trực tiếp từ máy này.
- Mở thêm TCP trực tiếp cũng không giúp: UDP vẫn bị seccomp chặn và relay
  Meta chỉ nói DTLS-over-UDP.
- Log các cuộc gọi 6 và 7: `dtls handshake timeout` sau 8 lần retransmit.
  Đó chỉ là triệu chứng: gói tin không bao giờ rời khỏi máy.

## TURN Cloudflare Realtime

- Dashboard Cloudflare, Realtime, TURN Server, Create. Sao lại hai giá trị:
  Turn Token ID và API Token. API Token chỉ hiện một lần duy nhất.
- Giá: 1.000 GB đầu mỗi tháng miễn phí, sau đó 0,05 USD mỗi GB. Một cuộc gọi
  thoại chỉ tốn vài MB.
- Lưu vào `turn.conf` trong thư mục dữ liệu sidecar
  (`~/.hermes/plugin-data/hermes-whatsapp-voice/turn.conf`), chmod 600:
  - `TURN_KEY_ID=<Turn Token ID>`
  - `TURN_KEY_API_TOKEN=<API Token>`
- Sidecar đọc `turn.conf` lúc khởi động (`turn.rs`, hàm đọc config). Thiếu
  một trong hai giá trị thì lỗi `turn.conf is missing TURN_KEY_ID or
  TURN_KEY_API_TOKEN`.
- Sidecar lấy ICE credentials bằng POST tới
  `https://rtc.live.cloudflare.com/v1/turn/keys/{key_id}/credentials/generate-ice-servers`
  với Bearer là API Token. Đã kiểm chứng: trả 201, URL có `turns:443`.
- Bẫy fetch ICE credentials: phản hồi có `iceServers` là LIST 2 mục. Mục
  [0] là STUN-only, không có `username`. Mục [1] là TURN, có `username` và
  `credential`. Code cũ lấy `.first()` nên lấy nhầm mục STUN-only, báo
  `no username in iceServers` và rơi về cache 8 giờ tuổi. Cache còn hiệu
  lực nên Allocate vẫn thành công, nhưng sau khi cache hết hạn (trên 20 giờ)
  cuộc gọi sau sẽ lỗi hẳn. Code mới duyệt list tìm mục có `username`
  (`turn.rs`, quanh dòng 378).
- Sidecar nối TURN qua biến `HTTPS_PROXY` (CONNECT), thử
  `turn.cloudflare.com:5349` TLS rồi `3478` TCP.
- Kiểm chứng TURN mà không cần gọi: CONNECT qua proxy và STUN Binding OK
  trên các cổng 443 TLS, 5349 TLS, 3478 TCP, 80 TCP của
  `turn.cloudflare.com`. Log: `~/workspace/hermes-install/fix-turn.log`.
  File kiểm chứng Python: `turn_lib.py` và `turn_test.py` trong thư mục làm
  việc (đã sửa lỗi HMAC MESSAGE-INTEGRITY: input HMAC phải loại trừ header
  của thuộc tính MI).

## Lỗi build-turn3: ống TURN "câm"

- `turn.rs` bản build-turn3 thay toàn bộ `RelayMediaChannel` của
  whatsapp-rust bằng một ống TURN chỉ forward datagram thô của CallEngine
  (STUN, RTP, RTCP) thẳng tới cổng UDP của relay Meta.
- SAI: cổng UDP của relay Meta chỉ nói DTLS. Gói đầu tiên engine gửi là
  STUN Allocate, đi ra thô và bị relay vứt. Engine chờ mãi phản hồi
  Allocate, ICE không bao giờ hoàn tất, không có RTP nào chảy. Không có lỗi
  nào hiện ra vì TURN Allocate và CreatePermission là phía Cloudflare và
  đều thành công.
- Dấu hiệu nhận biết: cuộc gọi 9 (ID 66acc22b25b7, 08:52:29 ngày 2026-12-07)
  có TURN Allocate và permission thành công, Gemini tạo được giọng, nhưng
  log KHÔNG có bất kỳ dòng DTLS hay SCTP nào, và người dùng không nghe thấy
  gì.
- Probe chứng minh (qua TURN tới relay 57.144.51.57:3478, peer của gọi 9):
  - STUN Binding thô: trả về 32 byte Data indication `0101` (Binding
    success). Relay có trả lời STUN trên cổng 3478.
  - STUN Allocate thô: không gì trong 5 giây. Allocate chỉ được trả lời BÊN
    TRONG DataChannel, sau DTLS và SCTP.
  - DTLS ClientHello tự chế: trả về 15 byte DTLS alert (`15 fe fd ...`).
    Relay nói DTLS và trả lời ClientHello. Handshake thật sẽ tiếp tục.

## Cách sửa build-turn4

- Vendor `RelayStack` sans-IO của upstream cùng helper DTLS và SCTP từ
  whatsapp-rust `src/voip/transport/native.rs` (rev 135e1ae) thành module
  mới `sidecar/src/media_stack.rs`. `RelayStack` không sở hữu socket và
  không đọc đồng hồ nên chỉ cần thay phần I/O quanh nó: Data indication từ
  TURN đưa vào `stack.handle_datagram`, output của `stack.poll_transmit`
  gửi đi dạng TURN Send indication, `stack.poll_inbound` thành sự kiện
  `PacketReceived`. Mọi thứ khác (cấu hình DTLS, tham số SCTP, stream 0
  thương lượng trước, độ tin cậy, timer) giữ nguyên của upstream.
- `connect_to` dựng `RelayStack` (local là địa chỉ relayed của TURN, remote
  là relay Meta), spawn media-driver task, chỉ trả về khi media channel mở
  (trần 12 giây, backend trần toàn bộ 20 giây).
- Vòng lặp driver dùng `read_stun_msg` không timeout. Timeout 12 giây cũ có
  thể giết một cuộc gọi khỏe trong khoảng lặng inbound trên 12 giây.
- `TurnRelayTransport` giữ outbound queue và abort handle của driver.
  `send()` làm STUN-priority queueing như upstream. `disconnect()` làm SCTP
  SHUTDOWN và DTLS close_notify lịch sự, chờ tối đa 2 giây.
- Không đổi đường offer và candidate. Lỗi nằm một lớp dưới (không có
  DataChannel nào cả) nên không cần đổi offer.

## Thay đổi Cargo.toml (đối chiếu với Cargo.toml.orig)

- Thêm dep: `async-channel = "2"`, `async-trait = "0.1"`, `bytes = "1"`,
  `hmac = "0.12"`, `md-5 = "0.10"`,
  `rustls = { version = "0.23", default-features = false, features =
  ["ring", "tls12"] }`, `rustls-native-certs = "0.8"`, `sha1 = "0.10"`,
  `tokio-rustls = "0.26"`.
- Thêm dep media stack, đúng phiên bản whatsapp-rust dùng:
  `rtc-datachannel = "=0.21.0-beta.2"`,
  `rtc-dtls = "=0.21.0-beta.2"`,
  `rtc-sctp = "=0.21.0-beta.2"`,
  `rtc-shared = "=0.21.0-beta.2"`.
- Đổi feature tokio-tungstenite từ `rustls-tls-webpki-roots` sang
  `rustls-tls-native-roots`.
- Thêm `[patch.crates-io]` trỏ tungstenite tới bản đã vá trong
  `vendor/tungstenite-0.28.0-patched/`.
- whatsapp-rust giữ nguyên: git
  `https://github.com/oxidezap/whatsapp-rust`, rev
  `135e1aebf9d62c06da17ae4516a90554a472c60e`, features `["voip"]`.

## Build và cài đặt

- Lệnh: `cargo build --release` trong thư mục sidecar
  (`~/.hermes/plugins/hermes-whatsapp-voice/sidecar`).
- Đã kiểm chứng: exit 0, `Finished release profile [optimized] in 7m 42s`,
  0 lỗi, 4 warning không ảnh hưởng (unused mut và dead code).
- Binary mới: 36.275.640 bytes, md5 `b614fc7532a125c02c7bcea483cbdcb2`.
  Log: `~/workspace/hermes-install/build-turn4.log`.
- Cài đặt: sao lưu binary cũ, kill sidecar cũ trước (copy đè file đang chạy
  lỗi `Text file busy`), copy binary mới tới
  `~/.hermes/plugin-data/hermes-whatsapp-voice/bin/hermes-wa-voice`, kiểm
  chứng md5 khớp, khởi động lại sidecar bằng `serve-launcher.sh`.
- Rust toolchain cài bằng rustup vì máy chưa có cargo hay rustc.
