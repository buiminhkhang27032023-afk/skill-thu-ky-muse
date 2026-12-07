# 03. Pairing: cách đúng và các lần link giả

## Cách pair đã kiểm chứng

- Lệnh: `hermes whatsapp-voice pair --phone +84917299084`, chạy trong
  namespace forwarder bằng `scripts/pair-launcher.sh`.
- Trên điện thoại bot (+84 917299084): WhatsApp, Thiết bị đã liên kết, Liên
  kết thiết bị, chọn liên kết bằng số điện thoại thay vì quét QR, nhập mã 8
  ký tự.
- Mã sống 179 giây. Ví dụ mã `3V1R4RP8` tạo lúc 08:46:18, hết hạn khoảng
  08:49:17 ngày 2026-12-07. Log pair ghi rõ `(valid 179s)`.
- QR chỉ sống 19 đến 59 giây và xoay liên tục. Ảnh QR gửi qua chat là ảnh
  tĩnh, cũ trong vòng 1 phút. Người dùng đã quét ảnh QR cũ nhiều lần trên
  Android và nhận lỗi không liên kết được.

## Ba điều kiện link thật

Link chỉ thật khi đủ cả ba. Kiểm tra bằng `scripts/check-link.sh`:

1. Log pair có dòng `AccountSync: Updated own device list`, ví dụ:
   `[2026-12-07T01:48:44Z INFO Client/AccountSync] Updated own device list
   from account_sync: 2 devices (user: 122467569946810)`.
2. DB `~/.hermes/plugin-data/hermes-whatsapp-voice/whatsapp.db` khoảng
   286.720 bytes, bảng `device` có `lid` và `pn` đã điền (ví dụ
   `lid='122467569946810:5@lid'`, `pn='84917299084:5@s.whatsapp.net'`), bảng
   `prekeys` có 811 dòng. Kiểm tra bằng sqlite3 chỉ đọc:
   `SELECT lid,pn FROM device` và `SELECT COUNT(*) FROM prekeys`.
3. `hermes whatsapp-voice status` hiện `logged_in: true`.

## Vì sao dòng "Linked" không đủ

- Cơ chế mã pair (đọc từ source plugin): mã 8 ký tự gắn với số `--phone`.
  Server định tuyến theo số điện thoại và không bao giờ thấy mã. Nhập mã
  trên điện thoại đăng nhập bằng số khác thì phía server im lặng hoàn toàn:
  0 dòng "Linked", 0 dòng AccountSync, DB trống.
- Đã bị lừa nhiều lần: log hiện "Linked" nhưng 0 AccountSync, DB 4K hoặc
  245.760 bytes, `lid` và `pn` trống, prekeys 0. Các lần như vậy: HPNA4LG7,
  VHW3KWRL, E8RWY3YZ, 4VEW7BRP, 8JAMV2A4, NA5HVLDN.
- Mã tạo cho số sai +84 909201344 (3B3DWV7J, 33A6L4EA, Q3Q9WFZ6, H3TZJTLR)
  đều hết hạn với 0 "Linked". Ảnh chụp màn hình của người dùng cho thấy mã
  H3TZ-JTLR nhập đúng từng ký tự nhưng WhatsApp báo "Không liên kết được
  thiết bị — Kiểm tra để đảm bảo đã nhập đúng số điện thoại trên thiết bị
  của bạn hoặc nhận mã mới." Nguyên nhân: máy nhập mã không đăng nhập bằng
  số đó. Sau đó người dùng xác nhận số bot đúng là +84 917299084.
- Lần link bằng số chính của chủ (+84 902223730, mã QT8J23LJ): link thật
  nhưng sai máy. DB có dòng device `pn='84902223730:2@s.whatsapp.net'`,
  push_name 'Thang'. Phiên đó đã sao lưu và xóa theo yêu cầu người dùng.

## Khởi động sidecar ngay sau AccountSync

- `scripts/watch-pair.sh` thăm log pair mỗi 2 giây. Thấy AccountSync thì
  chờ 2 giây, kiểm tra DB, rồi chạy `serve-launcher.sh` ngay, sau đó chờ
  15 giây và ghi status vào log watcher.
- Khoảng trống khoảng 45 giây giữa link và sidecar nối đã làm thiết bị `:2`
  (link 22:33:42, sidecar khởi động 22:34:12, 22:34:40, 22:35:29, cả 3 lần
  bị 401) và `:4` (link 08:40:35, sidecar khởi động 08:41:20 và 08:41:58,
  cả 2 lần bị 401, vị trí "rva") chết ngay sau khi link. Người dùng kiểm tra
  máy bot và xác nhận thiết bị đã biến mất khỏi danh sách Thiết bị đã liên kết.
- Lần link `:5` (mã 3V1R4RP8): watcher khởi động sidecar chỉ 3 giây sau
  AccountSync (08:48:44 tới 08:48:47) và sidecar nối được. Giả thuyết khởi
  động ngay đã được chứng thực.
- Nếu pair kết thúc mà không có AccountSync, watcher thoát 1 và ghi "pair
  process ended, no AccountSync (fake link or expired)".

## Thiết bị bị gỡ lúc gọi

- Thiết bị `:1` sống nhiều giờ, bị gỡ 2 giây sau khi bấm gọi test 6 lúc
  22:19:49 (`stream:error 401 conflict device_removed`).
- Thiết bị `:3` sống nhiều giờ, bị gỡ 2 giây sau khi bấm gọi test 8 lúc
  01:18:28, dù TURN đã chạy thật. Khởi động lại sidecar với DB nguyên vẹn
  cũng bị 401, thiết bị `:3` đã chết phía server.
- Kết luận điều tra: WhatsApp thực thi chống client không chính thức phía
  server, kích hoạt lúc đặt cuộc gọi VoIP. Không phải do người dùng gỡ, không
  phải lỗi TURN hay DTLS. Thiết bị `:5` là thiết bị đầu tiên sống sót sau
  một cuộc gọi.
- Vì vậy: mỗi link là "quý". Chuẩn bị xong hết rồi mới gọi, chỉ gọi 1 cuộc
  test duy nhất cho tới khi xác minh được. Đừng chạy send-voice song song
  với serve.
- Nếu sidecar bị 401 lúc nối: sao lưu DB sang
  `whatsapp.db.<lý do>-<ngày>` rồi mới xóa và pair lại.
