# Arti Labs — GitHub Self-hosted Runners

Hướng dẫn cài đặt và vận hành GitHub Actions Runner. Ưu tiên một Linux Native và một Windows Native runner; Docker là tùy chọn.

## Chuẩn bị

```bash
git clone https://github.com/arti-labs/github-runner.git
cd github-runner
```

Lấy phiên bản, SHA-256 đúng hệ điều hành và kiến trúc, registration token tại Organization Settings → Actions → Runners → New self-hosted runner. Chỉ cấp runner cho repository private đáng tin cậy. Không commit token.

## Linux Native

Ubuntu x64, systemd, curl, tar, sudo. Cài Docker Engine riêng nếu cần.

```bash
sudo bash linux/install.sh VERSION SHA256
sudo bash linux/status.sh
```

Thay VERSION và SHA256 bằng giá trị chính thức. Script hỏi token và tạo tài khoản arti-runner. Nếu cần Docker, cấp nhóm docker cho arti-runner, restart service khi Idle và thêm label docker trên GitHub. Quyền Docker tương đương root. Chỉ thêm label deploy khi đã chuẩn bị quyền triển khai phù hợp.

| Tác vụ | Lệnh |
|---|---|
| Start | sudo bash linux/start.sh |
| Stop | sudo bash linux/stop.sh |
| Restart | sudo bash linux/restart.sh |
| Status | sudo bash linux/status.sh |
| Remove | sudo bash linux/uninstall.sh |

Các lệnh quản lý nhận tên runner làm đối số đầu tiên nếu khác arti-linux-01. Cài runner bổ sung bằng đối số thứ ba của install.sh. Gỡ cần removal token; thư mục được giữ lại. Chỉ dừng khi job kết thúc.

## Windows Native

Mở PowerShell Administrator. Cài Git, PowerShell 7, Python và các công cụ build cần thiết vào Machine PATH.

```powershell
.\windows\install.ps1 -RunnerVersion VERSION -ExpectedSha256 SHA256
.\windows\status.ps1
```

Thay VERSION và SHA256 bằng giá trị chính thức. Service dùng NETWORK SERVICE. Dùng -RunnerName và -RunnerDirectory để cài riêng runner khác. Cài nhiều runner bằng install-all.ps1 -Count N -ExpectedSha256 SHA256 -RunnerVersion VERSION.

Quản lý bằng windows/start.ps1, stop.ps1, restart.ps1, status.ps1. Gỡ bằng uninstall.ps1 -RunnerDirectory PATH với removal token. Không xóa thư mục trước khi gỡ đăng ký thành công.

## Docker (tùy chọn)

Giữ Compose tại thư mục gốc để tương thích cài đặt cũ. Sao chép .env.example thành .env, điền token, checksum Linux đúng kiến trúc, phiên bản và DOCKER_GID thực tế. Không dùng Docker Engine production.

```bash
docker compose config --quiet
docker compose build runner-01
docker compose up -d --no-build runner-01
docker compose ps
```

Có thể khởi động runner-02 và runner-03 riêng khi đủ tài nguyên. Sau đăng ký, xóa token khỏi .env và recreate đúng container đã đăng ký. Không dùng down -v. Rebuild image không tự thay binary trong volume.

## Kiểm thử

Repository public này không chạy GitHub-hosted hoặc self-hosted workflow. Kiểm thử hạ tầng tại [runner-tests](https://github.com/arti-labs/runner-tests/actions) (private).

Linux: `runs-on: [self-hosted, linux, x64, native, arti-labs]`

Windows: `runs-on: [self-hosted, windows, x64, native, desktop, arti-labs]`

Kiểm tra script cục bộ trước khi cài mới. Không chạy mã PR chưa được kiểm tra trên runner production.

Xem [bảo mật](docs/security.md), [di chuyển](docs/migration.md), [khắc phục lỗi](docs/troubleshooting.md).
