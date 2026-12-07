# 06. Lỗi cũ, không lặp lại

Checklist này tóm tắt mọi lỗi đã trả giá bằng thời gian thật trong hai ngày
2026-12-06 và 2026-12-07. Đọc kỹ trước khi làm bất kỳ bước nào trong SKILL.md.

## Số điện thoại

- Số bot đúng duy nhất: +84 917299084 (`84917299084`).
- Số +84 367479602 là số cũ đã bỏ. Đừng dùng.
- Số +84 909201344 là số sai. Mã tạo cho số này bị từ chối vì máy nhập mã
  đăng nhập WhatsApp bằng số khác. Đừng dùng.
- Đừng dùng script pair nào hardcode số cũ. Bản `pair-launcher.sh` trong
  skill này dùng số đúng.
- Số chủ: +84 902223730 (`84902223730`). Plugin chỉ gọi số này, không có
  tham số đích.

## Pairing

- Tin dòng "Linked" trong log khi chưa đủ 3 điều kiện xác minh (AccountSync,
  DB có lid và pn với prekeys 811, status `logged_in: true`). Đã bị lừa
  nhiều lần, cả link giả.
- Quét QR cũ trong chat. QR chỉ sống 19 đến 59 giây.
- Tạo mã mới trong khi người dùng còn cầm mã cũ. Mã cũ không mở được bundle
  mới.
- Tạo mã khi người dùng chưa cầm máy bot. Mã sống có 179 giây.
- Khởi động sidecar chậm sau khi link. Chậm khoảng 45 giây đã làm thiết bị
  `:2` và `:4` chết ngay sau khi link.
- Gọi test khi chưa chuẩn bị xong, hoặc gọi nhiều lần liên tiếp. Thiết bị
  `:1` và `:3` bị WhatsApp gỡ với `401 device_removed` ngay lúc đặt cuộc gọi.
- Xóa DB mà không sao lưu. Luôn sao lưu trước.

## Transport và Gemini Live

- Chạy sidecar ngoài namespace forwarder. TLS trực tiếp lỗi
  `WRONG_VERSION_NUMBER`.
- Dùng socat để forward TLS. Socat làm hỏng TLS.
- Đổ lỗi cho tên model khi Gemini Live lỗi. Model `gemini-3.8-live` tồn tại
  và hỗ trợ `bidiGenerateContent`. Lỗi là transport, xem SKILL.md mục 4.
- Dùng `gemini-2.5-flash` làm text model. Nó trả HTTP 404 với người dùng mới.
- Quên vá tungstenite sau khi sửa CA. Proxy trả `Connection: upgrade,
  close` và tungstenite gốc từ chối bắt tay.

## TURN và media stack

- Forward STUN, RTP và RTCP thô qua TURN thay vì DTLS cộng SCTP cộng
  DataChannel. Đây là lỗi build-turn3, làm mất tiếng ở cuộc gọi 9 dù TURN
  và Gemini đều chạy. Xem SKILL.md mục 7.
- Lấy nhầm mục STUN-only (không có `username`) khi fetch ICE credentials.
  Phải chọn mục có `username`.
- Lấy cache ICE credentials cũ mà không kiểm tra hạn. Cache trên 20 giờ sẽ
  làm cuộc gọi sau lỗi hẳn.
- Nghĩ `first_audio_ms` chứng minh tiếng tới máy. Nó chỉ ghi lúc Gemini tạo
  ra audio. Cuộc gọi 7 và 9 đều có `first_audio_ms` nhưng người dùng không
  nghe thấy gì.

## Tin nhắn thoại

- Chạy send-voice song song với serve. Nó thay thế kết nối của sidecar đang
  chạy (`Conflict (Replaced)`).
- Coi tin nhắn thoại là thay thế cho cuộc gọi. Người dùng đã nói rõ bắt buộc
  phải là cuộc gọi thật.
- Quên đặt `HWV_DATA_DIR` khi chạy send-voice. Lỗi `HWV_DATA_DIR is not set`.

## Vận hành

- Bỏ qua việc kiểm tra `logged_in: true` trước khi gọi test.
- Pair lại khi status đã `logged_in: true` sau khi máy khởi động lại.
  Thiết bị `:5` sống sót qua restart, không cần pair lại.
- Quên khởi động forwarder media 127.0.0.5 và 127.0.0.6 sau khi máy khởi
  động lại. Bản `rebuild-infra.sh` gốc thiếu hai forwarder này. Bản trong
  skill này đã gồm đủ 5.
