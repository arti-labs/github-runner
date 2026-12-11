# Khắc phục lỗi

| Dấu hiệu | Kiểm tra và hướng xử lý |
|---|---|
| Windows Queued | So khớp toàn bộ runs-on, runner group, quyền repository, Idle; desktop bắt buộc trên cả 01 và 02 |
| Offline | Service, _diag, HTTPS outbound, đồng hồ hệ thống |
| Registration deleted / mất credentials | Kiểm tra đăng ký GitHub rồi gỡ/đăng ký lại có chủ đích; không xóa credentials để thử |
| SSH không hiểu alias | ssh -G, tên config thay vì config.txt, host key và ssh-agent; giữ entry SSH khác |
| VM đổi IP | Dùng NIC quản trị IP tĩnh; Internet DHCP không phải IP quản trị |
| Không đổi được MAC | VM phải Off; thực hiện sau khi job kết thúc |
| Linux Permission denied | Chuyển đúng user/ngữ cảnh trước cd; config.sh dưới arti-runner, svc.sh dưới root |
| PowerShell MSI Access Denied | ZIP đã xác minh vào Program Files, Machine PATH |
| Ninja lỗi dưới service | Bỏ phụ thuộc WinGet Links; dùng ZIP đã xác minh, test dưới NETWORK SERVICE |
| Node MSI 1603 | Đọc log, kiểm tra bản hiện có; portable riêng nếu cần, không suy luận chắc chắn nguyên nhân do Code Integrity |
| Bash sai | Windows ưu tiên pwsh; dùng C:\\Program Files\\Git\\bin\\bash.exe rõ ràng, không nhầm System32 bash của WSL |
| EXE bị chặn | Xem CodeIntegrity/Operational và chính sách Smart App Control; không tự tắt bảo vệ |
| FFmpeg HTTP 503 | Dùng asset BtbN có checksum, ghi rõ nightly/GPL nếu áp dụng |
| Checksum lỗi nhưng vẫn in OK | Gói thao tác thành script, ErrorActionPreference=Stop và kiểm tra LASTEXITCODE cho native command; chỉ báo OK sau hậu kiểm |
| Service PATH cũ | Hoàn tất Machine PATH trước đăng ký; restart khi drained; nếu vẫn cũ lên lịch reboot |
| Docker permission denied | Xác định đúng CI Engine/socket GID và group; không chmod 777, không cấp sudo ALL |
| Deploy probe thất bại | Hoàn thiện quyền theo đích thật; không dùng probe giả để đăng ký label |
| *-all thất bại giữa chừng | Có thể một số service đã đổi trạng thái; status từng runner trước khi chạy lại |

Docker E2E cần sudo/firewall, xung đột tài nguyên chạy song song, Electron, Playwright và Sandbox timeout vẫn là các mục cần nghiệm thu. Không ghi là đã khắc phục chỉ dựa vào các test cơ bản.
