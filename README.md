# Skill Thư ký Muse — hermes-whatsapp-voice-setup

> **Skill Thư ký Muse** — skill này thuộc bộ skill của Thư ký Muse (trợ lý AI
> Muse), đóng gói toàn bộ quy trình đã kiểm chứng để dựng trợ lý gọi thoại
> JARVIS qua WhatsApp trên Hermes Agent, trong một máy ảo sandbox mà UDP bị chặn
> hoàn toàn và TLS trực tiếp tới WhatsApp/Google bị middlebox phá. Đọc xong skill
> này, một Muse khác trên máy mới phải dựng được hệ thống gọi được như hai cuộc
> gọi test 10 và 11 đã thành công ngày 2026-12-07.

Đọc [SKILL.md](SKILL.md) trước. Nó là playbook chính, đi đúng thứ tự thực hiện.

## Bố cục

- `SKILL.md` — playbook chính, 11 mục theo đúng thứ tự làm, kèm mục
  "LỖI CŨ — KHÔNG LẶP LẠI".
- `skill.yaml` — mô tả skill.
- `scripts/` — các script đã chạy thành công thật, chỉ thay đường dẫn
  `/home/hatch` bằng `$HOME` và tham số hoá tên log. Xem ghi chú trong từng file.
  - `py-forward2.py` — forwarder TCP qua egress CONNECT proxy.
  - `serve-launcher.sh` — chạy sidecar trong namespace có `/etc/hosts` ghi đè.
  - `pair-launcher.sh` — tạo mã pair cho số bot đúng `+84917299084`.
  - `watch-pair.sh` — khởi động sidecar trong vài giây sau AccountSync.
  - `rebuild-infra.sh` — dựng lại forwarder + gateway sau khi máy khởi động lại.
  - `send-launcher.sh` — chạy lệnh một lần (send-voice) trong namespace forwarder.
  - `check-link.sh` — kiểm tra 3 điều kiện link thật (mới viết cho skill này,
    đã test chỉ đọc trên trạng thái thật).
- `vendor/tungstenite-0.28.0-patched/` — bản tungstenite 0.28.0 đã vá
  (kiểm tra Connection header theo token, xem `references/02-transport-va-gemini-live.md`).
- `references/` — ghi chú chi tiết từng mảng, trích từ log thật:
  - `01-trang-thai-da-kiem-chung.md` — trạng thái cuối + hai cuộc gọi thành công.
  - `02-transport-va-gemini-live.md` — forwarder, MITM CA, vá tungstenite.
  - `03-pairing.md` — pairing đúng cách và các lần link giả.
  - `04-turn-va-build-turn4.md` — TURN Cloudflare, lỗi build-turn3, cách sửa build-turn4.
  - `05-van-hanh-va-khoi-phuc.md` — vận hành hằng ngày, khôi phục sau restart, send-voice.
  - `06-loi-cu-khong-lap-lai.md` — checklist lỗi cũ.

## Quan hệ với skill tro-ly-goi-whatsapp-hermes

Skill `tro-ly-goi-whatsapp-hermes` (cùng thư mục custom-skills) lo vận hành hằng
ngày: gọi lại đến khi nghe, quét nhóm 17h đăng Reels, kiểm tra 21h, báo trực
nhật, cảnh báo lỗi quảng cáo. Skill này chỉ lo DỰNG hệ thống gọi thoại cho chạy
được. Dùng skill này trước, rồi mới dùng skill kia để vận hành.

## Quy tắc sắt

- Không ghi bất kỳ secret nào vào skill: không khóa Gemini, không TURN API
  Token, không Turn Token ID, không proxy credentials, không API_SERVER_KEY.
  Mọi secret đều do người dùng cung cấp qua secure entry, chỉ ghi tên biến.
- Chỗ nào chưa kiểm chứng thì ghi rõ "chưa kiểm chứng", không đoán.
