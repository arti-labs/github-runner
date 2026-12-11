# Chuẩn bị cài native runner

## Windows

1. Kiểm tra bản có sẵn và đường dẫn trước khi cài thêm. Git, Node/npm, Python thực tế cho All Users, PowerShell 7, CMake, Ninja, FFmpeg/FFprobe phải truy cập được qua Machine PATH.
2. PowerShell 7 và Ninja dùng ZIP chính thức, SHA-256 được đối chiếu tự động trước giải nén vào Program Files. Không dùng Ninja qua WinGet Links hoặc User PATH.
3. Node MSI 1603: đọc log quanh Return value 3, kiểm tra bản đang cài; có thể dùng ZIP chính thức vào thư mục riêng. Không tự xóa hoặc ghi đè Node đang hoạt động. Workflow dùng setup-node để chọn phiên bản dự án.
4. Python không được trỏ Windows Store alias. Dùng npm.cmd để tránh nhầm npm.ps1/Execution Policy.
5. Cài MSVC x64/x86 Build Tools và Windows SDK bằng Visual Studio Installer; CMake cài độc lập. Xác minh chữ ký installer.
6. FFmpeg dùng BtbN GitHub Releases nếu nguồn Gyan.dev lỗi; ghi rõ release/asset/build GPL, SHA-256 và ngày tải, không coi nightly là stable đã ghim.
7. Kiểm tra Smart App Control/Code Integrity và chạy EXE build smoke test. Khi bị chặn, đọc Microsoft-Windows-CodeIntegrity/Operational. Không tự tắt Defender, Memory Integrity hoặc chính sách bảo vệ.
8. Hoàn tất Machine PATH trước khi đăng ký service. Preflight chạy dưới administrator chỉ là bước đầu; phải chạy smoke test dưới NETWORK SERVICE trong runner-tests.

Script không tự cài dependencies hay thay đổi chính sách bảo mật của máy. Mỗi download phải dừng khi HTTP, mã thoát, checksum hoặc chữ ký sai. Chỉ in thành công sau hậu kiểm. Không coi việc in Get-FileHash là đã xác minh.

## Ubuntu 24.04 LTS / Hyper-V

Chuẩn bị systemd, Python 3, curl, tar, git, Node/npm, PowerShell, Python venv, C/C++ build tools, pkg-config/libssl-dev, CMake, Ninja, FFmpeg và Xvfb theo nhu cầu workflow. Pin phiên bản dependencies theo dự án; kiểm tra binary dưới tài khoản dịch vụ.

Tạo arti-runner riêng, không thêm vào nhóm sudo. Cài Docker Engine, Compose plugin và Buildx trong Ubuntu CI VM. Nếu chọn label docker, quản trị viên chủ động cấp nhóm docker cho arti-runner sau khi chấp nhận quyền tương đương root; kiểm tra docker info và hello-world bằng runuser/sudo -u dưới tài khoản đó. Installer không sửa group hoặc firewall.

Cấu hình log rotation, build-cache GC và giới hạn download/upload theo tài nguyên VM; kiểm tra cấu hình daemon trước restart. Không áp dụng thay đổi lên Docker Desktop Production.

Probe deploy phải kiểm tra chỉ đọc đúng đường dẫn/quyền/đích triển khai dự kiến dưới arti-runner và trả lỗi nếu chưa đủ quyền. Không dùng nó để triển khai hoặc cấp sudo. Quyền Production vẫn cần nghiệm thu riêng.

Thư mục runner riêng cho từng tên; chown đúng arti-runner. Đăng ký bằng runuser; svc.sh chạy qua sudo từ đúng thư mục. Không clone identity hoặc dùng --replace để chiếm runner đang hoạt động.
