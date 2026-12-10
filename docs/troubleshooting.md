# Khắc phục lỗi

- Queued: kiểm tra labels, group, quyền repository và Idle.
- Offline: kiểm tra service, _diag, HTTPS outbound.
- Registration deleted: gỡ cấu hình theo hướng dẫn GitHub rồi đăng ký lại; không tự xóa credentials.
- Ninja hoặc PowerShell lỗi dưới Windows Service: dùng ZIP chính thức đã xác minh checksum, giải nén vào Program Files được bảo vệ, thêm Machine PATH, restart service khi Idle và kiểm thử lại. Nếu PATH vẫn cũ, lên lịch reboot.
- Docker permission denied: kiểm tra socket GID và quyền nhóm; không chmod 777 socket.
- Checksum mismatch: dừng cài đặt, tải lại từ GitHub chính thức và đối chiếu SHA-256.
