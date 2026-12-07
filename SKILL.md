# Dựng trợ lý gọi WhatsApp JARVIS trên Hermes

## Khi nào dùng skill này

- Dùng skill này khi dựng mới hoặc dựng lại từ đầu hệ thống gọi thoại hai chiều
  qua WhatsApp trên Hermes, trên một máy hoặc máy ảo mới chưa có gì.
- Đừng dùng skill này cho vận hành hằng ngày. Vận hành hằng ngày (gọi lại đến
  khi nghe, quét nhóm 17h, kiểm tra 21h, báo trực nhật) thuộc skill
  `tro-ly-goi-whatsapp-hermes`.
- Người đọc skill này là một Muse khác trên máy mới, chưa biết gì về quá trình
  cũ. Làm đúng thứ tự các mục dưới đây, từ 1 tới 10, rồi mới gọi test.
- Mọi secret đều do người dùng cung cấp qua secure entry. Không bao giờ ghi giá
  trị secret vào skill, vào log, hay vào chat. Chỉ ghi tên biến.

## 1. Tổng quan và trạng thái cuối đã kiểm chứng

- Hệ thống gồm Hermes Agent làm não và plugin `hermes-whatsapp-voice` làm
  đường thoại. Bot gọi từ số WhatsApp riêng của bot tới số WhatsApp của chủ,
  nói tiếng Việt bằng giọng Charon, xưng tên JARVIS, xưng hô "thưa ngài".
- Phiên bản đã kiểm chứng: Hermes Agent v0.23.6, plugin
  `hermes-whatsapp-voice` v0.2.2, text model `gemini-3.5-flash-lite`,
  voice model mặc định `gemini-3.8-live`.
- Số chủ (chỉ gọi số này, plugin không có tham số đích): +84 902223730
  (`84902223730`).
- Số bot (số WhatsApp riêng, SIM và điện thoại phụ do người dùng giữ):
  +84 917299084 (`84917299084`). Tài khoản bot: user `122467569946810`.
  Thiết bị sidecar đang sống: `:5`, `pn='84917299084:5@s.whatsapp.net'`,
  `lid='122467569946810:5@lid'`, prekeys 811.
- Sidecar API: `127.0.0.1:8796`. Gateway API: `127.0.0.1:8642`.
- Hai cuộc gọi thoại hai chiều thật đã thành công trên bản build-turn4:
  - Test 10, ID `665ae5bac127`, 09:43:15 ngày 2026-12-07, 43 giây, nghe máy
    09:43:32, cúp máy 09:44:15, `first_audio_ms` 1601, `reply_ms` [55, 0, 121].
  - Test 11, ID `92a7104b3d6e`, 11:12:19 ngày 2026-12-07, 29 giây, nghe máy
    11:12:25, cúp máy 11:12:54, `first_audio_ms` 1209, `reply_ms` [112, 60].
  - Cả hai đều có dòng log `TURN: media channel open
    (DTLS+SCTP+DataChannel)` và người dùng xác nhận nghe rõ JARVIS nói.
  - Chi tiết đầy đủ trong `references/01-trang-thai-da-kiem-chung.md`.
- Thư mục làm việc cho mọi log vận hành: `~/workspace/hermes-install/`.
  Log pair có dạng `whatsapp-pair-live<N>.log`, log sidecar có dạng
  `serve-live<N>.log`, log mỗi cuộc gọi có dạng `test-call-<N>.log`.

## 2. Cài Hermes, plugin và cấu hình Gemini, JARVIS

- Tải installer Hermes tại `https://hermes-agent.nousresearch.com/install.sh`
  về `/tmp`, đọc hết file rồi mới chạy. Đừng pipe trực tiếp từ mạng vào shell
  mà không đọc. Bản cài đã kiểm chứng: Hermes v0.23.6, thư mục cài
  `~/.hermes/hermes-agent`, lệnh `~/.local/bin/hermes`.
- Đặt provider và model bằng lệnh, đừng sửa file tay khi có lệnh:
  - `hermes config set model.provider gemini`
  - `hermes config set model.default gemini-3.5-flash-lite`
  - `hermes config set tts.provider gemini`
  - Kiểm chứng bằng `hermes config show`.
- Đừng dùng `gemini-2.5-flash` làm text model. Nó trả HTTP 404 với người dùng
  mới. Model đang chạy là `gemini-3.5-flash-lite`.
- Cài plugin thoại:
  - `hermes plugins install hermes-whatsapp-voice`
  - Hoặc theo runbook của plugin:
    `hermes plugins install ashwanthbalakrishnan5/hermes-whatsapp-voice --enable --yes-deps`
  - Phiên bản đã kiểm chứng: 0.2.2, pinned SHA `562572e4`, yêu cầu
    Hermes >= 0.21.6. Repo: `https://github.com/ashwanthbalakrishnan5/hermes-whatsapp-voice`.
  - Đừng dùng plugin `whatsapp-agent-platform`. Nó đi qua API chính thức của
    Meta, cần key riêng, không phải luồng linked-device này.
- Đặt cấu hình plugin thoại:
  - `hermes config set plugins.entries.hermes-whatsapp-voice.settings.owner_number 84902223730`
  - `hermes config set plugins.entries.hermes-whatsapp-voice.settings.languages vi-VN`
  - `hermes config set plugins.entries.hermes-whatsapp-voice.settings.speech_language vi-VN`
  - `hermes config set plugins.entries.hermes-whatsapp-voice.settings.voice Charon`
  - `hermes config set plugins.entries.hermes-whatsapp-voice.settings.assistant_name JARVIS`
  - `hermes config set plugins.entries.hermes-whatsapp-voice.settings.voice_instructions "Speak Vietnamese. Speak calmly, formally and precisely like JARVIS, a courteous British butler assistant. Address the user as 'thưa ngài'. Keep replies short, clear and direct. Report status first, then the next step."`
  - Giữ mặc định: `voice_model` là `gemini-3.8-live` (không đặt trong config),
    `max_call_minutes` là 15, `ring_timeout_seconds` là 45.
- Giữ `display.language` là `en`. Hermes không có locale `vi`. Tiếng Việt cho
  cuộc gọi đặt ở phía plugin (`languages` và `speech_language`), không phải ở
  display language.
- Ghi khóa Gemini vào `~/.hermes/.env`, cả hai biến cùng một giá trị:
  `GOOGLE_API_KEY` và `GEMINI_API_KEY`. Người dùng đưa khóa qua secure entry.
  Kiểm chứng bằng `hermes config check`, cả hai biến phải hiện đã đặt.
- Bật API server trong `~/.hermes/.env`: `API_SERVER_ENABLED=true` và một
  `API_SERVER_KEY` tự sinh. Không ghi giá trị key vào đâu khác.
- Thêm vào `~/.hermes/config.yaml`:
  - `security.fake_ip_ranges: ["198.18.0.0/15"]`
  - `whatsapp: group_policy: allowlist`
  - Chưa đặt `group_allow_from` vì chưa có GROUP_JID thật. Chỉ đặt khi người
    dùng đưa JID nhóm thật.
- Chạy gateway bằng `nohup` vì systemd user service không chạy được trên máy
  này (`Failed to connect to bus`):
  - `nohup hermes gateway run > ~/workspace/hermes-install/gateway-bg.log 2>&1 &`
  - Kiểm chứng: `curl -s http://127.0.0.1:8642/health` phải trả
    `{"status": "ok", "platform": "hermes-agent", "version": "0.23.6"}`.

## 3. Sửa transport WhatsApp: TLS trực tiếp hỏng, dùng forwarder qua proxy

- Triệu chứng: TLS trực tiếp tới `web.whatsapp.com` và `g.whatsapp.net` lỗi
  `WRONG_VERSION_NUMBER` (middlebox trả plain HTTP). Qua egress CONNECT proxy
  thì bắt tay TLS 1.3 và websocket 101 thành công. Nhưng whatsapp-rust không
  đọc biến proxy nên cứ đi đường trực tiếp và pair thất bại.
- Đừng dùng socat để forward. Socat làm hỏng TLS với client không phải curl.
- Dùng forwarder Python TCP trong `scripts/py-forward2.py`. Nó lắng nghe trên
  một IP local cổng 443, mở CONNECT tới đích qua egress proxy lấy từ biến
  `HTTPS_PROXY`, rồi relay byte thô cả hai chiều. TLS đi xuyên suốt, SNI giữ
  nguyên. Cách chạy: `py-forward2.py <target_host> <listen_ip>`.
- Chạy đủ 5 forwarder, mỗi cái một tiến trình nền:
  - `web.whatsapp.com` trên `127.0.0.2`
  - `g.whatsapp.net` trên `127.0.0.3`
  - `generativelanguage.googleapis.com` trên `127.0.0.4`
  - `mmg.whatsapp.net` trên `127.0.0.5`
  - `mmg-fallback.whatsapp.net` trên `127.0.0.6`
- Mọi lệnh sidecar và pair đều phải chạy trong namespace có `/etc/hosts` ghi đè
  các host trên về IP forwarder. Dùng `unshare -rm` và bind-mount file hosts
  đã sửa. Xem `scripts/serve-launcher.sh` (ghi đè 3 host) và
  `scripts/send-launcher.sh` (ghi đè cả 5 host). Đừng chạy sidecar ngoài
  namespace này, nó sẽ lại đi TLS trực tiếp và lỗi.
- Kiểm chứng forwarder sống bằng `ps` và bằng việc pair hoặc serve nối được
  WhatsApp. Chi tiết trong `references/02-transport-va-gemini-live.md`.

## 4. Sửa Gemini Live: forwarder, tin CA của proxy, vá tungstenite

- Triệu chứng đầu: gọi test lỗi `voice model unavailable: connecting to
  Gemini Live: IO error: received corrupt message of type InvalidContentType`.
  Nguyên nhân không phải tên model. Model `gemini-3.8-live` tồn tại và hỗ trợ
  `bidiGenerateContent` (đã kiểm chứng bằng list-models qua proxy). Nguyên
  nhân là transport: sidecar nối thẳng `wss://generativelanguage.googleapis.com`
  bằng tokio-tungstenite, không qua proxy, nên TLS chạm middlebox.
- Sửa 1: thêm forwarder `127.0.0.4` cho `generativelanguage.googleapis.com`
  và ghi đè host này trong `serve-launcher.sh` như mục 3.
- Sửa 2: sau sửa 1, lỗi mới là `invalid peer certificate: UnknownIssuer`.
  Egress proxy MITM TLS (issuer "Hatch Sandbox Egress CA"), hệ thống tin CA
  này (`/etc/ssl/certs/hatch-egress-ca.pem`) nhưng rustls webpki roots của
  sidecar thì không. Sửa trong `sidecar/Cargo.toml`: đổi feature của
  tokio-tungstenite từ `rustls-tls-webpki-roots` sang
  `rustls-tls-native-roots` và thêm dep `rustls-native-certs = "0.8"`.
  Cài Rust bằng rustup trước vì máy chưa có cargo hay rustc. Build release
  lần này mất 20m46s.
- Sửa 3: sau sửa 2, lỗi mới là `WebSocket protocol error: No "Connection:
  upgrade" header`. Bắt tay thô qua forwarder trả `HTTP/1.1 101 Switching
  Protocols` với `Connection: upgrade, close`. Proxy MITM thêm `, close`.
  Tungstenite 0.28 kiểm tra Connection header bằng so sánh bằng tuyệt đối
  với "Upgrade" nên từ chối. RFC 6455 chỉ yêu cầu header CHỨA token
  "Upgrade". Sửa bằng cách vendor tungstenite 0.28.0 rồi vá hàm
  `verify_response` trong `src/handshake/client.rs` thành kiểm tra theo token
  (`split(',').any(|t| t.trim().eq_ignore_ascii_case("Upgrade"))`), và thêm
  vào `sidecar/Cargo.toml`:
  - `[patch.crates-io]`
  - `tungstenite = { path = "<đường dẫn tới bản đã vá>" }`
  - Bản đã vá nằm sẵn trong skill tại `vendor/tungstenite-0.28.0-patched/`.
    Đổi `path` cho đúng chỗ đặt skill trên máy mới. Build sau vá mất 13m15s.
- Sau cả 3 sửa, Gemini Live nối được, không còn lỗi voice model. Chi tiết
  trong `references/02-transport-va-gemini-live.md`.

## 5. Pairing đúng cách: nhập mã, xác minh 3 điều kiện, khởi động ngay

- Tạo mã bằng launcher trong namespace forwarder:
  `scripts/pair-launcher.sh`, tức là
  `hermes whatsapp-voice pair --phone +84917299084` trong namespace có
  `/etc/hosts` ghi đè. Đừng dùng script pair nào khác hardcode số cũ.
- Nhập mã 8 ký tự bằng cách "Link with phone number" trên ĐIỆN THOẠI BOT
  (+84 917299084): WhatsApp, Thiết bị đã liên kết, Liên kết thiết bị, chọn
  liên kết bằng số điện thoại thay vì quét QR.
- Mã sống 179 giây. QR chỉ sống 19 đến 59 giây và xoay liên tục. Ảnh QR gửi
  qua chat là ảnh tĩnh, cũ trong vòng 1 phút. Đừng gửi QR qua chat, đừng bảo
  người dùng quét QR cũ. Chỉ tạo mã mới khi người dùng xác nhận đang cầm máy
  bot trong tay. Đừng tạo mã mới trong khi người dùng còn cầm mã cũ.
- Một dòng "Linked" trong log KHÔNG có nghĩa là link thành công. Link chỉ
  thật khi đủ cả 3 điều kiện:
  1. Log pair có dòng `AccountSync: Updated own device list`.
  2. File `~/.hermes/plugin-data/hermes-whatsapp-voice/whatsapp.db` khoảng
     286.720 bytes, bảng `device` có `lid` và `pn` đã điền, bảng `prekeys`
     có 811 dòng.
  3. `hermes whatsapp-voice status` hiện `logged_in: true`.
  - Chạy `scripts/check-link.sh <đường dẫn log pair>` để kiểm tra cả 3.
    Script này chỉ đọc, không ghi DB.
- Khởi động sidecar TRONG VÀI GIÂY sau khi AccountSync xuất hiện. Dùng
  `scripts/watch-pair.sh`: nó thăm log pair mỗi 2 giây, thấy AccountSync thì
  chờ 2 giây, kiểm tra DB, rồi chạy `serve-launcher.sh` ngay. Khoảng trống
  khoảng 45 giây giữa link và sidecar nối đã làm thiết bị `:2` và `:4` chết
  ngay sau khi link, dù mọi dấu hiệu pair đều hoàn hảo.
- Coi mỗi link là "quý". Chuẩn bị xong hết mọi thứ rồi mới gọi. Chỉ gọi 1
  cuộc test duy nhất cho tới khi xác minh được cuộc gọi đó. Đừng gọi nhiều
  lần liên tiếp khi chưa xác minh.
- Nếu sidecar bị server từ chối lúc nối với `401 device_removed`, thiết bị đã
  chết phía server. Sao lưu DB sang `whatsapp.db.<lý do>-<ngày>` rồi mới xóa
  và pair lại. Đừng bao giờ xóa DB mà không sao lưu.
- Chi tiết và lịch sử các lần link giả trong `references/03-pairing.md`.

## 6. VoIP và TURN: UDP bị chặn, chỉ còn TURN-over-TCP

- UDP bị chặn hoàn toàn ở mức seccomp của sandbox. Bằng chứng: `sendto()` UDP
  tới relay Meta, tới 8.8.8.8:53, thậm chí tới 127.0.0.1 loopback đều trả
  `PermissionError [Errno 1] Operation not permitted`. UDP IPv6, raw socket
  và `io_uring_setup` cũng bị chặn như vậy. `/proc/self/status` hiện
  `Seccomp: 2` và `NoNewPrivs: 1`. `unshare` không giúp.
- whatsapp-rust dùng UDP cứng cho VoIP (DTLS-over-UDP) và không có tùy chọn
  TCP hay TURN. Vì vậy cuộc gọi không bao giờ có tiếng khi chạy trực tiếp từ
  máy này. Triệu chứng `dtls handshake timeout` chỉ là hệ quả: gói tin không
  bao giờ rời khỏi máy.
- Cách duy nhất đã kiểm chứng: TURN-over-TCP qua Cloudflare Realtime. Cổng
  TURN TLS 5349 đi qua được egress proxy.
- Lấy thông tin TURN: Dashboard Cloudflare, Realtime, TURN Server, Create.
  Sao lại hai giá trị hiện ra: Turn Token ID và API Token. API Token chỉ hiện
  một lần duy nhất. Người dùng cung cấp qua secure entry.
- Lưu hai giá trị đó vào file `turn.conf` trong thư mục dữ liệu của sidecar
  (`~/.hermes/plugin-data/hermes-whatsapp-voice/turn.conf`), chmod 600, dạng:
  - `TURN_KEY_ID=<Turn Token ID>`
  - `TURN_KEY_API_TOKEN=<API Token>`
  - Đừng ghi hai giá trị này vào bất kỳ file nào khác, log nào hay chat nào.
- Giá: 1.000 GB đầu mỗi tháng miễn phí, sau đó 0,05 USD mỗi GB. Một cuộc gọi
  thoại chỉ tốn vài MB.
- Sidecar lấy ICE credentials bằng POST tới
  `https://rtc.live.cloudflare.com/v1/turn/keys/{key_id}/credentials/generate-ice-servers`
  với Bearer là API Token. Phản hồi có `iceServers` là LIST 2 mục: mục [0]
  là STUN-only, không có `username`; mục [1] là TURN, có `username` và
  `credential`. Phải chọn mục CÓ `username`. Lấy `.first()` sẽ lấy nhầm mục
  STUN-only, rơi về cache cũ và cuộc gọi sau khi cache hết hạn sẽ lỗi.
- Sidecar nối TURN qua biến `HTTPS_PROXY` (CONNECT), thử
  `turn.cloudflare.com:5349` TLS rồi `3478` TCP.
- Kiểm chứng TURN mà không cần gọi: `generate-ice-servers` trả 201 và có URL
  `turns:443`; CONNECT qua proxy và STUN Binding OK trên các cổng 443, 5349,
  3478, 80 của `turn.cloudflare.com`.

## 7. Build-turn4: phần quan trọng nhất, đừng lặp lại lỗi build-turn3

- Lỗi cũ (build-turn3): `turn.rs` thay toàn bộ media stack của WhatsApp bằng
  một ống TURN "câm". Nó forward các datagram STUN, RTP và RTCP thô của
  CallEngine thẳng tới cổng UDP của relay Meta. SAI. Cổng đó chỉ nói DTLS,
  không bao giờ nói STUN hay RTP thô.
- Vì sao sai: media WhatsApp là DTLS cộng SCTP cộng DataChannel (stream 0,
  thương lượng trước). CallEngine chỉ phát ra STUN, RTP và RTCP, không có code
  DTLS nào. Stack DTLS, SCTP và DataChannel nằm ở transport, tức là
  `RelayStack` trong `src/voip/transport/native.rs` của whatsapp-rust. Ống
  TURN câm đã thay mất stack đó.
- Bằng chứng bằng probe (qua TURN tới relay 57.144.51.57:3478, peer của gọi 9):
  - STUN Binding thô thì có trả lời: 32 byte Data indication `0101`.
  - STUN Allocate thô thì im lặng hoàn toàn trong 5 giây. Allocate chỉ được
    trả lời BÊN TRONG DataChannel, sau DTLS và SCTP.
  - DTLS ClientHello tự chế thì nhận về 15 byte DTLS alert (`15 fe fd ...`).
    Relay nói DTLS và trả lời ClientHello.
  - Hệ quả: gói đầu tiên của engine là STUN Allocate, đi ra thô và bị relay
    vứt. Engine chờ mãi phản hồi Allocate, ICE không bao giờ hoàn tất, không
    có RTP nào chảy. Không có lỗi nào hiện ra vì TURN Allocate và
    CreatePermission là phía Cloudflare và đều thành công.
- Cách đúng (build-turn4): vendor `RelayStack` sans-IO của upstream cùng các
  helper DTLS và SCTP từ whatsapp-rust `src/voip/transport/native.rs`
  (rev 135e1ae) thành module mới `sidecar/src/media_stack.rs`, chạy trên ống
  TURN thay vì UDP socket. Data indication từ TURN đưa vào
  `stack.handle_datagram`, output của `stack.poll_transmit` gửi đi dạng TURN
  Send indication, `stack.poll_inbound` thành sự kiện `PacketReceived`.
  `connect_to` chỉ trả về khi media channel đã mở (trần 12 giây, backend cho
  20 giây). Vòng lặp driver dùng `read_stun_msg` không timeout vì timeout
  12 giây cũ có thể giết một cuộc gọi khỏe trong khoảng lặng inbound trên
  12 giây.
- Sửa luôn lỗi fetch ICE credentials như mục 6: duyệt `iceServers` tìm mục có
  `username`.
- Thay đổi trong `sidecar/Cargo.toml` so với bản gốc (xem file
  `Cargo.toml.orig` trong thư mục làm việc để đối chiếu):
  - Thêm dep: `async-channel`, `async-trait`, `bytes`, `hmac`, `md-5`,
    `rustls` 0.23 (ring, tls12), `rustls-native-certs` 0.8, `sha1`,
    `tokio-rustls` 0.26.
  - Thêm dep media stack, đúng phiên bản whatsapp-rust dùng:
    `rtc-datachannel`, `rtc-dtls`, `rtc-sctp`, `rtc-shared`, tất cả
    `=0.21.0-beta.2`.
  - Đổi feature của tokio-tungstenite từ `rustls-tls-webpki-roots` sang
    `rustls-tls-native-roots` (mục 4).
  - Thêm `[patch.crates-io]` trỏ tungstenite tới bản đã vá (mục 4).
  - whatsapp-rust giữ nguyên: git `https://github.com/oxidezap/whatsapp-rust`,
    rev `135e1aebf9d62c06da17ae4516a90554a472c60e`, features `["voip"]`.
- Build trong thư mục sidecar
  (`~/.hermes/plugins/hermes-whatsapp-voice/sidecar`):
  - `cargo build --release`
  - Đã kiểm chứng: exit 0, `Finished release profile [optimized] in 7m 42s`,
    0 lỗi, 4 warning không ảnh hưởng (unused mut và dead code).
  - Binary mới: 36.275.640 bytes, md5 `b614fc7532a125c02c7bcea483cbdcb2`.
- Cài binary mới:
  - Sao lưu binary cũ trước: `cp` bản đang chạy sang
    `~/workspace/hermes-install/hermes-wa-voice.pre-turn4`.
  - Kill sidecar cũ trước rồi mới copy, vì copy đè file đang chạy sẽ lỗi
    `Text file busy`.
  - `cp sidecar/target/release/hermes-wa-voice ~/.hermes/plugin-data/hermes-whatsapp-voice/bin/hermes-wa-voice`
  - Kiểm chứng md5 của file đã cài khớp với bản build.
  - Khởi động lại sidecar bằng `scripts/serve-launcher.sh` rồi kiểm tra
    `hermes whatsapp-voice status` hiện `logged_in: true`,
    `hermes_connected: true`, `ok: true`, version 0.2.2.
- Chi tiết đầy đủ, gồm code probe và log build, trong
  `references/04-turn-va-build-turn4.md`.

## 8. Gọi test và tiêu chí thành công

- Chỉ gọi test khi người dùng xác nhận sẵn sàng nghe máy ngay. Ghi log mỗi
  cuộc gọi vào `~/workspace/hermes-install/test-call-<N>.log`.
- Lệnh gọi: `hermes whatsapp-voice call "<lý do kiểm tra bằng tiếng Việt>"`.
  Xem lại các cuộc gọi gần nhất: `hermes whatsapp-voice calls`.
- Cuộc gọi thành công khi đủ cả hai điều kiện:
  1. Log sidecar có dòng `TURN: media channel open (DTLS+SCTP+DataChannel)`.
  2. Người dùng xác nhận nghe thấy JARVIS nói.
- `first_audio_ms` một mình KHÔNG chứng minh tiếng tới máy. Nó chỉ ghi lúc
  Gemini tạo ra audio. Các cuộc gọi 7 và 9 đều có `first_audio_ms` nhưng
  người dùng không nghe thấy gì.
- Nếu log có `dtls handshake timeout`, media stack chưa mở được. Nếu log
  không có dòng DTLS nào mà TURN Allocate và permission đều thành công, xem
  lại mục 7: gần chắc là media stack lại bị thay bằng ống thô.
- Nếu sidecar báo `401 device_removed` ngay lúc đặt cuộc gọi, WhatsApp đã gỡ
  thiết bị phía server. Xem mục 5: sao lưu DB, pair lại, và lần sau chỉ gọi
  1 cuộc duy nhất sau khi chuẩn bị xong.

## 9. Khôi phục sau khi máy ảo khởi động lại

- Dấu hiệu máy vừa chết: không còn tiến trình forwarder, gateway hay sidecar
  nào; log gateway ghi lần chạy trước thoát không sạch; log sidecar dừng đột
  ngột giữa chừng. Đã xảy ra thật lúc khoảng 10:32 ngày 2026-12-07.
- Chạy `scripts/rebuild-infra.sh`. Nó khởi động lại 5 forwarder và gateway,
  rồi kiểm tra health gateway.
- Chạy `scripts/serve-launcher.sh` để khởi động lại sidecar.
- Kiểm tra `hermes whatsapp-voice status` hiện `logged_in: true` trước khi
  gọi. Thiết bị `:5` đã sống sót qua lần khởi động lại này vì DB còn nguyên
  vẹn. Đừng pair lại khi status đã `logged_in: true`.
- Nếu status báo sidecar không chạy, đọc log sidecar mới nhất trước khi làm
  gì khác.

## 10. Tin nhắn thoại (send-voice): chỉ là đường dự phòng

- Người dùng đã nói rõ: bắt buộc phải là CUỘC GỌI thật. Tin nhắn thoại không
  thay thế được cuộc gọi. Chỉ dùng send-voice khi cuộc gọi chưa làm được và
  cần chứng minh giọng nói, hoặc khi người dùng đồng ý nhận tin nhắn thoại.
- Cách gửi: tạo file Opus OGG bằng TTS Gemini
  (`gemini-2.5-flash-preview-tts` ra PCM 24kHz, rồi ffmpeg sang Opus OGG
  48kHz mono), rồi chạy trong namespace forwarder:
  - `scripts/send-launcher.sh send-voice <đường dẫn file ogg> [số giây]`
  - Script này đặt `HWV_DATA_DIR` trỏ tới thư mục dữ liệu sidecar. Lần gửi
    đầu tiên lỗi `HWV_DATA_DIR is not set` vì thiếu biến này.
  - Cần cả 5 forwarder chạy, vì upload media đi qua `mmg.whatsapp.net`.
- Đã gửi thành công 2 tin nhắn thoại tới +84 902223730: ID
  `3EB055CEF63AF2194A494C` lúc 23:24:43 ngày 2026-12-06 (14,1 giây) và ID
  `3EB0234ED250CE0680166B` lúc 00:02:14 ngày 2026-12-07 (5,5 giây).
- Đừng bao giờ chạy send-voice song song với serve. Nó mở một kết nối thứ hai
  tới cùng session và thay thế kết nối của sidecar đang chạy
  (`Conflict (Replaced)`). Sau khi gửi xong phải khởi động lại sidecar.
- Lệnh ffmpeg chính xác để chuyển PCM sang Opus OGG chưa được ghi lại trong
  log. Ghi rõ là chưa kiểm chứng, đừng đoán cờ ffmpeg.

## 11. LỖI CŨ, KHÔNG LẶP LẠI

- Dùng sai số bot. Số bot đúng duy nhất là +84 917299084. Số +84 367479602
  là số cũ đã bỏ. Số +84 909201344 là số sai: mã tạo cho số này bị từ chối vì
  máy nhập mã đăng nhập WhatsApp bằng số khác. Đừng dùng `pair-launcher.sh`
  bản cũ hardcode số cũ. Bản trong skill này dùng số đúng.
- Tin dòng "Linked" trong log khi chưa đủ 3 điều kiện xác minh ở mục 5. Đã
  bị lừa nhiều lần, cả link giả.
- Quét QR cũ trong chat, hoặc tạo mã mới trong khi người dùng còn cầm mã cũ.
- Khởi động sidecar chậm sau khi link. Chậm khoảng 45 giây đã làm thiết bị
  `:2` và `:4` chết ngay sau khi link.
- Gọi test khi chưa chuẩn bị xong, hoặc gọi nhiều lần liên tiếp. Thiết bị `:1`
  và `:3` bị WhatsApp gỡ với `401 device_removed` ngay lúc đặt cuộc gọi.
- Forward STUN, RTP và RTCP thô qua TURN thay vì DTLS cộng SCTP cộng
  DataChannel (lỗi build-turn3, xem mục 7).
- Lấy nhầm mục STUN-only khi fetch ICE credentials (mục 6).
- Chạy send-voice song song với serve (mục 10).
- Dùng socat để forward TLS. Socat làm hỏng TLS.
- Chạy sidecar ngoài namespace forwarder. Nó sẽ đi TLS trực tiếp và lỗi
  `WRONG_VERSION_NUMBER`.

## Việc còn mở (chưa làm, đừng tự ý làm)

- Chưa có GROUP_JID thật nên `group_allow_from` trong `~/.hermes/config.yaml`
  chưa đặt. Chỉ đặt khi người dùng đưa JID nhóm thật.
- Biến `HERMES_BOT_NUMBER` trong `~/hermes-tools/.env` vẫn là số cũ
  `84367479602`. Đổi thành `84917299084` khi chạm tới file đó.

## Available connectors

- [Gemini](~/workspace/custom-connectors/custom.gemini/CONNECTOR.md) for the
  Gemini API key that Hermes and the voice plugin share. The key itself is
  never written into this skill.
- Use `muse.connector_search` to find other connectors and `muse.skill_search`
  to find related skills.
- If nothing here fits, look on the web for a maintained API or MCP server
  and set it up with [Custom Connectors and MCPs](/opt/muse/skills/custom-connector-setup/SKILL.md),
  or build a custom connector.
