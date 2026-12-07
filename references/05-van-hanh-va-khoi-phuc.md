# 05. Vận hành và khôi phục

## Kiểm tra nhanh mỗi ngày

- `hermes whatsapp-voice status` phải hiện `logged_in: true`,
  `hermes_connected: true`, `ok: true`, version 0.2.2.
- `curl -s http://127.0.0.1:8642/health` phải trả
  `{"status": "ok", "platform": "hermes-agent", "version": "0.23.6"}`.
- `ps` phải thấy 5 tiến trình `py-forward2.py`, 1 gateway và 1 sidecar.
- Sidecar thỉnh thoảng tự ngắt và nối lại websocket WhatsApp (log ghi
  `Transport disconnected` rồi `connected to WhatsApp`). Đó là hành vi bình
  thường, không phải lỗi, miễn là nó nối lại được.

## Gọi test

- Chỉ gọi khi người dùng xác nhận sẵn sàng nghe máy ngay.
- `hermes whatsapp-voice call "<lý do kiểm tra bằng tiếng Việt>"`.
- Ghi log vào `~/workspace/hermes-install/test-call-<N>.log`.
- Xem lại: `hermes whatsapp-voice calls` (transcript, end reason, metrics).
- Tiêu chí thành công: log sidecar có dòng `TURN: media channel open
  (DTLS+SCTP+DataChannel)` VÀ người dùng xác nhận nghe thấy JARVIS nói.
  `first_audio_ms` một mình không đủ.
- Gọi lại tối đa theo nhịp của người dùng, không gọi dồn dập. Mỗi link là
  "quý": chỉ gọi 1 cuộc test duy nhất cho tới khi xác minh được.

## Khôi phục sau khi máy ảo khởi động lại

- Dấu hiệu: không còn tiến trình nào; log gateway ghi lần chạy trước thoát
  không sạch (ví dụ `Previous gateway life ... exited UNCLEANLY`); log
  sidecar dừng đột ngột giữa chừng. Đã xảy ra thật lúc khoảng 10:32 ngày
  2026-12-07 (lần chạy gateway trước dừng ở 03:32:30 UTC).
- Chạy `scripts/rebuild-infra.sh`: khởi động lại 5 forwarder và gateway,
  rồi kiểm tra health gateway. Bản trong skill này đã gồm cả 2 forwarder
  media 127.0.0.5 và 127.0.0.6 mà bản gốc thiếu.
- Chạy `scripts/serve-launcher.sh` để khởi động lại sidecar.
- Kiểm tra status `logged_in: true` trước khi gọi. Thiết bị `:5` đã sống
  sót qua lần khởi động lại ngày 2026-12-07 vì DB còn nguyên vẹn. Đừng pair
  lại khi status đã `logged_in: true`.
- Forwarder media 127.0.0.6 đôi khi cần khởi động tay riêng sau khi máy
  khởi động lại. Kiểm tra bằng `ps` và khởi động lại bằng đúng mẫu lệnh
  trong `rebuild-infra.sh` nếu nó thiếu.

## Tin nhắn thoại (send-voice)

- Chỉ là đường dự phòng qua TCP (upload lên `mmg.whatsapp.net`). Người dùng
  đã nói rõ bắt buộc phải là cuộc gọi thật.
- Pipeline TTS: Gemini `gemini-2.5-flash-preview-tts` ra PCM 24kHz, rồi
  ffmpeg sang Opus OGG 48kHz mono. Lệnh ffmpeg chính xác chưa được ghi lại
  trong log. Ghi rõ là chưa kiểm chứng, đừng đoán cờ ffmpeg.
- Gửi bằng `scripts/send-launcher.sh send-voice <đường dẫn file ogg>
  [số giây]`. Script đặt `HWV_DATA_DIR` trỏ tới thư mục dữ liệu sidecar.
  Cần cả 5 forwarder chạy.
- Đã gửi thành công:
  - Tin 1: 23:24:43 ngày 2026-12-06, ID `3EB055CEF63AF2194A494C`, 14,1 giây,
    file `~/workspace/hermes-install/voice-msg/voice.ogg` (58.135 bytes).
    Nội dung: JARVIS báo đường gọi thoại bị chặn ở phía máy chủ nên gửi tin
    nhắn thoại để người dùng nghe giọng.
  - Tin 2: 00:02:14 ngày 2026-12-07, ID `3EB0234ED250CE0680166B`, 5,5 giây,
    file `~/workspace/hermes-install/voice-msg/voice2.ogg` (21.894 bytes).
- Đừng bao giờ chạy send-voice song song với serve. Nó mở kết nối thứ hai
  tới cùng session và thay thế kết nối của sidecar đang chạy
  (`Conflict (Replaced)`). Sau khi gửi xong phải khởi động lại sidecar.
  Lần gửi đầu tiên lỗi `HWV_DATA_DIR is not set` vì thiếu biến này.

## Sao lưu

- Trước khi xóa DB để pair lại, sao lưu sang
  `~/workspace/hermes-install/whatsapp.db.<lý do>-<ngày>`. Các bản sao lưu
  thật: `whatsapp.db.wrong-phone-20261206`,
  `whatsapp.db.incomplete-2230-20261206`,
  `whatsapp.db.removed-device2-20261206`,
  `whatsapp.db.device3-before-retest-20261207`,
  `whatsapp.db.device3-dead-20261207`,
  `whatsapp.db.device4-dead-20261207`,
  `whatsapp.db.fake-link-0640-20261207`.
- Trước khi thay binary sidecar, sao lưu binary cũ. Các bản sao lưu thật:
  `hermes-wa-voice.orig`, `hermes-wa-voice.patched-tungstenite`,
  `hermes-wa-voice.pre-turn`, `hermes-wa-voice.pre-turn3`,
  `hermes-wa-voice.pre-turn4`.
- Trước khi sửa `~/.hermes/config.yaml`, sao lưu (bản thật:
  `~/.hermes/config.yaml.bak-20261206-103532`).
