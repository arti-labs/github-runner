# Cấu hình native runners

runners.json là nguồn dùng chung cho PowerShell và Linux. Giữ đúng hai tên mỗi nền tảng, tài khoản và root chuẩn. Tham số đường dẫn của installer Windows chỉ dành cho cài đặt tùy chỉnh; khi dùng phải truyền cùng đường dẫn cho các lệnh riêng, không dùng *-all vốn lấy root từ inventory.

Không chứa token. Checksum bootstrap 2.338.2 được lấy từ digest GitHub Release theo đúng asset linux-x64 và win-x64. Khi đổi phiên bản, cập nhật cả hai checksum rồi chạy validate; không tự lấy latest.

Linux đọc inventory bằng Python 3 và xuất giá trị đã shell-quote. Windows bắt buộc desktop; tham số RunnerLabels chỉ bổ sung. Không gắn native cho Docker legacy.
