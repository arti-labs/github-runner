# Arti Labs: runner tự vận hành cho GitHub Actions

Cấu hình chuẩn Phase 12: **2 Linux native + 2 Windows native**. Docker container là tùy chọn tương thích cũ, không thuộc bốn runner mặc định.

| Nền tảng | Runner | Tài khoản | Thư mục |
|---|---|---|---|
| Ubuntu 24.04 LTS x64 / Hyper-V | arti-linux-01, arti-linux-02 | arti-runner | /opt/arti-labs/runners/<name> |
| Windows native x64 | arti-windows-01, arti-windows-02 | NT AUTHORITY\\NETWORK SERVICE | D:\\actions-runner\\<name> |

Nguồn cấu hình: [config/runners.json](config/runners.json). Không chứa token. Phiên bản bootstrap 2.338.2 và SHA-256 Linux/Windows được đối chiếu với digest tại [GitHub Release](https://github.com/actions/runner/releases/tag/v2.338.2). Runner vẫn có cơ chế tự cập nhật; cấu hình không ghim phiên bản runtime.

Labels bổ sung:

- Linux: `arti-labs,native,ci,integration,build,docker,deploy,ci-server`.
- Windows: `arti-labs,native,ci,build,ci-server,desktop`. **desktop bắt buộc**, tham số label chỉ bổ sung.
- GitHub tự thêm `self-hosted`, OS và kiến trúc. Label là điều kiện định tuyến, không cấp quyền.

## Chuẩn bị và kiểm tra

Clone repository trên máy quản trị; giới hạn Runner Group Default cho repository private đáng tin cậy. Chuẩn bị dependencies, SSH và quyền theo [cài đặt](docs/setup.md) và [Hyper-V](hyper-v/README.md).

```powershell
.\scripts\validate.ps1
```

Bộ kiểm tra chỉ parse code, kiểm tra inventory/điều kiện chặn và render Compose; không đăng ký runner, build image hay điều khiển service. Cần Python 3, PowerShell, Git Bash và Docker Compose CLI. Có thể chạy trên Linux có pwsh, python3 và bash. Kết quả thực tế của service phải kiểm tra tại [runner-tests](https://github.com/arti-labs/runner-tests/actions) private. Repository public này không có workflow tự chạy.

## Cài Windows mới

PowerShell Administrator trên máy runner, sau khi dependencies đã nằm trong Machine PATH:

```powershell
.\windows\preflight.ps1
.\windows\install-all.ps1
```

Mặc định cài đúng hai runner trong inventory, hỏi registration token riêng từng lần. Cài riêng: `windows/install.ps1 -RunnerName arti-windows-02`. Phiên bản override cần `-RunnerVersion VERSION -ExpectedSha256 SHA256`. Không dùng --replace. Thư mục cài dở không bị ghi đè. Runner có đăng ký được kiểm tra identity, credentials và service; label hiện tại cần đối chiếu trên GitHub.

## Cài Linux mới

Trên Ubuntu, checkout toàn bộ repository. Chuẩn bị arti-runner, Docker Engine riêng và dependencies trước. Không cấp sudo chung cho arti-runner.

```bash
sudo bash linux/preflight.sh
sudo bash linux/install-all.sh /absolute/path/to/deploy-capability-check
```

Probe là script **chỉ đọc**, do quản trị viên cung cấp, chạy thành công dưới arti-runner để xác nhận quyền triển khai đúng đích; không chứa token, không thực hiện deploy. Không cung cấp probe thì installer dừng trước đăng ký label deploy. Không dùng probe giả chỉ trả exit 0.

Cài riêng hoặc override: `sudo bash linux/install.sh VERSION SHA256 arti-linux-02 /absolute/path/to/probe`. Dùng `"" ""` thay VERSION SHA256 để lấy inventory. Installer kiểm tra Docker dưới arti-runner, không tự cấp nhóm docker. Không sao chép thư mục runner khác hoặc credentials.

## Vận hành bốn native runner

Từ PowerShell Administrator trên Windows host, SSH alias arti-ci-linux đã xác minh host key và key nằm trong ssh-agent:

```powershell
.\scripts\status-all.ps1
.\scripts\start-all.ps1
# Sau khi chặn lịch chạy mới và đợi tất cả job kết thúc:
.\scripts\restart-all.ps1 -Drained
.\scripts\stop-all.ps1 -Drained
```

`-Platform linux` hoặc `-Platform windows` giới hạn nền tảng. Stop/restart dùng GitHub CLI trên máy quản trị để kiểm tra busy cho toàn bộ runner được chọn trước khi thay đổi; quyền đọc organization runners phải có sẵn. Không lưu PAT trên runner. SSH dùng sudo của tài khoản quản trị, có thể hỏi mật khẩu qua terminal.

Draining là việc quản trị viên chặn workflow/lịch mới trước khi thao tác; kiểm tra busy không phải khóa nguyên tử. Các thao tác nhiều máy không có rollback tự động; nếu một máy lỗi, đọc thông báo và kiểm tra trạng thái trước khi chạy lại.

Quản lý riêng Windows: `windows/status.ps1 -RunnerName arti-windows-02`; stop/restart/uninstall cần `-Drained`. Quản lý Linux trực tiếp: `sudo bash linux/status.sh arti-linux-02`; stop/restart/uninstall cần đối số thứ hai `--drained`, là xác nhận quản trị viên đã chặn lịch và kiểm tra Idle. Gỡ đăng ký cần removal token; giữ nguyên thư mục để kiểm tra, không tự xóa credentials.

## Docker legacy

Giữ Dockerfile, Compose và entrypoint để tương thích. Profile `legacy` tránh khởi động nhầm bằng Compose mặc định. Đây là **runner container cũ**, khác Docker Engine phục vụ job Linux native.

Copy .env.example thành .env; điền SHA-256 đúng kiến trúc, registration token ngắn hạn và socket GID thực tế. DOCKER_GID=0 trong ví dụ không phải giá trị chuẩn cho mọi máy. Chỉ dùng CI Engine riêng, không dùng Docker Desktop Production.

```powershell
.\scripts\docker-legacy.ps1 -Action config
.\scripts\docker-legacy.ps1 -Action build -ExpectedEngineId APPROVED_CI_ENGINE_ID
.\scripts\docker-legacy.ps1 -Action start -Service runner-01 -ExpectedEngineId APPROVED_CI_ENGINE_ID
```

Build runner-01 trước khi start runner-02/03. Engine ID phải được quản trị viên xác nhận là CI, không lấy Production ID để vượt kiểm tra. Xóa token khỏi .env sau đăng ký và recreate đúng container qua wrapper. Không dùng down -v. Volume chứa binary và identity; rebuild image không tự nâng binary trong volume.

Xem [bảo mật](docs/security.md), [di chuyển](docs/migration.md), [khắc phục lỗi](docs/troubleshooting.md) và [nghiệm thu Phase 12](docs/phase-12.md).
