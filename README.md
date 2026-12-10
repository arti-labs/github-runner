# Arti Labs — GitHub Self-hosted Runners

Hướng dẫn cài đặt, sử dụng và vận hành GitHub Actions Self-hosted Runner trên Windows 11.

**Mô hình:** 3 Linux Docker Runner (Docker Desktop + WSL2) và 3 Windows Native Runner (Windows Service). Tối đa 6 job đồng thời nếu đủ tài nguyên. Repository: https://github.com/arti-labs/github-runner

> README chỉ hướng dẫn thao tác. Xem trực tiếp Dockerfile, compose.yml, entrypoint.sh, các script PowerShell và workflow trong repository khi cần xem mã nguồn.

## 1. Yêu cầu

- Windows 11, PowerShell và Git.
- Docker Desktop sử dụng Linux containers và WSL2; Docker Compose V2.
- Quyền quản lý Runner của Organization arti-labs.
- Kết nối Internet outbound HTTPS/TCP 443; không cần mở port inbound.

Mở Docker Desktop → Settings → General → bật WSL 2 based engine. Có thể bật khởi động Docker Desktop khi đăng nhập Windows.

Kiểm tra môi trường:

~~~powershell
docker version
docker compose version
wsl --status
docker run --rm hello-world
~~~

Clone lần đầu:

~~~powershell
cd D:\projects
git clone https://github.com/arti-labs/github-runner.git
cd github-runner
~~~

Nếu đã clone, cập nhật:

~~~powershell
cd D:\projects\github-runner
git pull origin main
~~~

## 2. Cài 3 Linux Docker Runner

### Bước 1 — Kiểm tra Docker socket

~~~powershell
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock alpine stat -c '%g' /var/run/docker.sock
~~~

Ghi lại kết quả cho biến DOCKER_GID (máy được cấu hình trước đó trả về 0).

### Bước 2 — Lấy Registration Token

Truy cập https://github.com/organizations/arti-labs/settings/actions/runners → New self-hosted runner → Linux → x64. Sao chép chuỗi sau tham số --token trong phần Configure.

Token thường hết hạn sau một giờ. Không chia sẻ hoặc commit token.

### Bước 3 — Tạo .env

~~~powershell
Copy-Item .env.example .env
notepad .env
~~~

Điền GITHUB_URL, RUNNER_VERSION, RUNNER_TOKEN, RUNNER_GROUP, RUNNER_LABELS và DOCKER_GID theo mẫu. Kiểm tra phiên bản runner tại https://github.com/actions/runner/releases.

### Bước 4 — Build và chạy

~~~powershell
docker compose config --quiet
docker compose build runner-01
docker compose up -d --no-build
docker compose ps
docker compose logs -f
~~~

Chỉ build runner-01 vì các container dùng chung image. Xác nhận 3 runner sau ở trạng thái Idle trên trang GitHub:

| Runner | Môi trường |
|---|---|
| arti-runner-01 | Linux Docker |
| arti-runner-02 | Linux Docker |
| arti-runner-03 | Linux Docker |

Khi cả ba runner đã đăng ký, có thể đặt RUNNER_TOKEN thành chuỗi rỗng trong .env rồi tạo lại container:

~~~powershell
docker compose up -d --no-build --force-recreate
~~~

**Không chạy docker compose down -v**, vì lệnh này xóa volume chứa dữ liệu đăng ký.

## 3. Cài 3 Windows Native Runner

Windows Runner chạy trực tiếp trên host qua Windows Service, không nằm trong Docker.

### Bước 1 — Lấy token

Tại https://github.com/organizations/arti-labs/settings/actions/runners → New self-hosted runner → Windows → x64. Sao chép Registration Token. Nếu dùng phiên bản khác mặc định của script, truyền tham số RunnerVersion tương ứng.

### Bước 2 — Cài đặt hàng loạt

Mở PowerShell **Run as administrator**:

~~~powershell
cd D:\projects\github-runner
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\windows\install-all.ps1 -Count 3
~~~

Nhập Registration Token khi được yêu cầu. Nếu cần xác minh ZIP, cung cấp checksum chính thức qua tùy chọn ExpectedSha256. Script hỗ trợ cài nhiều runner và bỏ qua runner đã đăng ký sau khi kiểm tra service.

| Runner | Thư mục cài đặt |
|---|---|
| arti-windows-01 | D:\actions-runner\arti-windows-01 |
| arti-windows-02 | D:\actions-runner\arti-windows-02 |
| arti-windows-03 | D:\actions-runner\arti-windows-03 |

Nếu muốn cài riêng:

~~~powershell
.\windows\install.ps1 -RunnerName arti-windows-02 -RunnerDirectory 'D:\actions-runner\arti-windows-02'
~~~

### Bước 3 — Kiểm tra dịch vụ

~~~powershell
Get-Service 'actions.runner.arti-labs.arti-windows-*'
.\windows\status.ps1 -RunnerName arti-windows-01
~~~

Xác nhận ba runner Windows ở trạng thái Idle trên GitHub. Không tự xóa file đăng ký nếu service báo lỗi.

## 4. Kiểm thử bằng GitHub Actions

Mở tab [Actions của repository Private runner-tests](https://github.com/arti-labs/runner-tests/actions) để kiểm thử server thật. Cấp quyền Runner Group cho runner-tests trước khi chạy:

- **Test Self-hosted Runners**: chạy 3 job Linux và kiểm tra Docker.
- **Test Windows Runner**: chạy 3 job Windows kiểm tra hệ điều hành và workspace.

Riêng **Validate configuration** chạy tại [Actions của github-runner](https://github.com/arti-labs/github-runner/actions) trên GitHub-hosted runners để kiểm tra cú pháp shell, PowerShell và Docker Compose. Không cấp quyền self-hosted runner cho github-runner khi công khai repository.

Chọn workflow → Run workflow. Kiểm tra từng job có kết quả Success. Trạng thái Idle không đồng nghĩa đã chạy job thành công.

Để sử dụng trong repository khác, cấu hình runs-on theo môi trường:

| Công việc | runs-on |
|---|---|
| Linux/Docker | self-hosted, linux, docker, arti-labs |
| Windows/Desktop | self-hosted, windows, x64, desktop, arti-labs |

Repository phải được Runner Group cấp quyền. Windows Runner cần cài bộ công cụ build thực tế (ví dụ Node.js, Rust, Visual Studio Build Tools, Windows SDK); công cụ phải hoạt động dưới tài khoản Windows Service.

## 5. Quản lý hàng ngày

Mở PowerShell Administrator:

~~~powershell
cd D:\projects\github-runner
~~~

| Tác vụ | Lệnh |
|---|---|
| Xem trạng thái tất cả runner | .\scripts\status-all.ps1 |
| Khởi động tất cả | .\scripts\start-all.ps1 |
| Dừng tất cả | .\scripts\stop-all.ps1 |
| Restart tất cả | .\scripts\restart-all.ps1 |
| Xem container Linux | docker compose ps |
| Xem Linux logs | docker compose logs -f |
| Theo dõi tài nguyên | docker stats |

Quản lý riêng Linux Runner:

~~~powershell
docker compose stop runner-03
docker compose start runner-03
docker compose logs -f runner-03
~~~

Quản lý riêng Windows Runner:

~~~powershell
.\windows\status.ps1 -RunnerName arti-windows-02
.\windows\stop.ps1 -RunnerName arti-windows-02
.\windows\start.ps1 -RunnerName arti-windows-02
.\windows\restart.ps1 -RunnerName arti-windows-02
~~~

**Chỉ dừng hoặc restart khi job đang chạy đã hoàn tất**; script hiện không tự chờ job hoàn thành.

## 6. Mở rộng và gỡ cài đặt

Cài tối đa 5 Windows Runner theo tên mặc định:

~~~powershell
.\windows\install-all.ps1 -Count 5
~~~

Runner đã đăng ký sẽ được kiểm tra; runner mới cần token còn hiệu lực.

Thêm Linux Runner: bổ sung service mới và volume riêng trong compose.yml, sau đó lấy token mới và chạy (ví dụ khi đã khai báo runner-04):

~~~powershell
docker compose up -d --no-build runner-04
~~~

Gỡ Windows Runner: lấy **Removal Token** của runner tương ứng trên GitHub và chạy:

~~~powershell
.\windows\uninstall.ps1 -RunnerDirectory 'D:\actions-runner\arti-windows-02'
~~~

Chỉ xóa thư mục sau khi xác nhận việc gỡ đăng ký thành công.

## 7. Bảo mật và mạng

- Không cần mở cổng inbound, port forwarding hoặc public IP. Runner chủ động kết nối GitHub qua HTTPS/TCP 443.
- Chỉ cấp quyền runner cho repository và workflow đáng tin cậy; hạn chế Runner Groups.
- Linux Runner dùng Docker socket, nên workflow có thể điều khiển Docker Engine. Không mở cổng Docker TCP 2375.
- Windows Runner có quyền của tài khoản service; không chạy job với quyền Administrator.
- Không commit .env, registration token, runner credentials hoặc workspace.
- Các runner dùng chung CPU, RAM, ổ đĩa; đừng chạy quá nhiều build nặng đồng thời.
- Docker Desktop thường phụ thuộc phiên đăng nhập Windows; Windows Services có thể hoạt động trước khi đăng nhập nếu được cấu hình đúng.

## 8. Nâng cấp và sao lưu

Trước khi nâng cấp, hãy đợi job kết thúc, sao lưu cấu hình và kiểm tra phiên bản mới tại https://github.com/actions/runner/releases.

**Linux:** volume hiện mount toàn bộ thư mục actions-runner. Rebuild image có thể không thay được binary trong volume. Không xóa volume tùy tiện; cần lên kế hoạch nâng cấp, gỡ/đăng ký lại khi cần.

**Windows:** kiểm tra phiên bản và cơ chế tự cập nhật chính thức. Nếu phải cài lại, dùng Removal Token để gỡ đăng ký trước khi cài lại.

~~~powershell
cd D:\projects\github-runner
git pull origin main
docker volume ls
~~~

## 9. Khắc phục lỗi

| Triệu chứng | Thao tác |
|---|---|
| Image already exists khi build | docker compose build runner-01; docker compose up -d --no-build |
| Registration Token expired | Lấy token mới từ Organization Runner Settings |
| Docker permission denied | Kiểm tra DOCKER_GID và docker compose exec runner-01 docker info |
| Linux Runner Offline | Kiểm tra Docker Desktop, docker compose ps, docker compose logs --tail 100 runner-01 |
| Windows Runner Offline | Kiểm tra Windows Service, thư mục _diag và kết nối Internet |
| Workflow Queued | Kiểm tra Idle, runs-on labels, Runner Group và runner đang bận |
| Tool build không tìm thấy | Cài dependency và kiểm tra PATH dưới tài khoản chạy job |
| Service Windows không khởi tạo | Kiểm tra log cài đặt, quyền admin và service metadata |

## Tham khảo

- [GitHub Self-hosted Runners](https://docs.github.com/en/actions/hosting-your-own-runners)
- [GitHub Runner Releases](https://github.com/actions/runner/releases)
- [Docker Desktop](https://docs.docker.com/desktop/)
- [Docker Compose](https://docs.docker.com/compose/)

---

**Arti Labs — Self-hosted CI/CD Infrastructure** · https://github.com/arti-labs
