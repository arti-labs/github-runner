# Phase 12 — thay đổi và nghiệm thu

## Phạm vi code

- Inventory đúng 2 Linux + 2 Windows, checksum theo nền tảng, labels tập trung.
- Installer chặn cài dở, kiểm tra checksum trước giải nén, nhập token kín, kiểm tra service sau đăng ký.
- Windows desktop bắt buộc; label bổ sung không thể loại bỏ label chuẩn.
- Linux Docker được kiểm tra dưới arti-runner; deploy cần probe chỉ đọc trước đăng ký.
- Quản lý native mặc định qua service/SSH; Docker legacy có profile và kiểm tra Engine ID riêng.
- Kiểm tra tĩnh cục bộ, không thêm workflow vào public repository.

Không tự sửa labels của runner đã đăng ký. Đối chiếu/cập nhật trên GitHub trong bước vận hành riêng; local .runner không phải nguồn labels hiện tại.

## Nghiệm thu trên runner-tests private (chưa tự chạy)

1. Chạy scripts/validate.ps1 trong checkout.
2. Kiểm tra 4 runner đúng tên, account, Auto/enabled, Running/active, labels và GitHub Idle.
3. Chạy riêng từng runner 01/02: cần label định tuyến duy nhất tạm thời, hoặc cách chọn có kiểm soát; tên runner không tự trở thành label.
4. Windows: kiểm tra Machine PATH dưới NETWORK SERVICE, C++ configure/build/execute, PowerShell, Git Bash, Node/Python, Ninja, FFmpeg, desktop/installer.
5. Linux: Docker/Compose/Buildx, Xvfb và dependencies dưới arti-runner.
6. Chạy đồng thời 4 job; không coi _work riêng là cách ly bảo mật.
7. Docker E2E dùng project name theo repository/run_id/run_attempt/job, cổng riêng hoặc động, network/volume riêng, cleanup chỉ tài nguyên của job. Không dùng system prune trong job chia sẻ Engine.
8. Kiểm tra firewall E2E, Electron, Playwright, Sandbox timeout và quyền Production riêng; không cấp sudo tổng quát để vượt lỗi.
9. Thử stop/restart sau khi drain lịch; trạng thái busy phải chặn trước thay đổi. Reboot có kế hoạch để xác minh mạng, PATH và service tự lên.

Kết quả 5/5 Linux và 7/7 Windows trong hội thoại là kiểm thử trước đây, không thay cho nghiệm thu bản code Phase 12. Chỉ đánh dấu Phase 12 hoàn tất sau khi các kiểm tra môi trường liên quan đạt.
