# Runner dùng chung cho mọi tổ chức

Một runner quản trị trên web server Windows tạo, liệt kê và gỡ GitHub runner cho các tổ chức, trên chính máy đó và trên máy Ubuntu. Cần thêm runner thì chạy workflow **Quan ly runner**, hoặc nhắn Claude chạy giúp.

**Repo này phải để riêng tư.** Runner quản trị có toàn quyền trên hai máy; workflow tự bỏ qua nếu repo công khai, nếu người chạy không phải chủ repo, hoặc nếu chạy từ nhánh khác `main`.

| File | Việc |
|---|---|
| `setup.ps1` | Cài runner quản trị và nối máy Ubuntu, chạy tay một lần |
| `.github/workflows/quan-ly-runner.yml` | Nút chạy trên GitHub |
| `manage.ps1` | Kiểm tra yêu cầu, xin token ngắn hạn, gọi script cài, xác nhận runner đã online |
| `windows/runner.ps1`, `linux/runner.sh` | Tạo, liệt kê, gỡ trên từng máy |
| `config/runners.json` | Tổ chức, tiền tố, nhãn, phiên bản runner kèm mã SHA-256 |

Bắt đầu từ [hướng dẫn](docs/huong-dan.md). Xem thêm [bảo mật](docs/bao-mat.md), [Hyper-V](hyper-v/README.md).

## Loại runner

| Loại | Máy | Nhãn | Tài khoản |
|---|---|---|---|
| `build` | Ubuntu | tên tổ chức, `native` `ci` `integration` `build` `docker` `deploy` `ci-server` | `<tiền tố>-runner`, dùng được Docker |
| `build` | Windows | tên tổ chức, `native` `ci` `build` `ci-server` `desktop` | NETWORK SERVICE, không dùng được Docker |
| `deploy` | Windows | chỉ nhãn bạn đặt, ví dụ `web-server` | LocalSystem, dùng được Docker, toàn quyền trên máy |

Runner nào cũng có thêm nhãn trùng tên mình. GitHub tự thêm `self-hosted`, hệ điều hành và `X64`. Tên bắt đầu bằng tiền tố của tổ chức, ví dụ `wbm-linux-01`.

## Kiểm thử

```bash
pwsh tests/manage.ps1                              # không đụng tới máy
sudo I_AM_DISPOSABLE=1 bash tests/linux.sh         # chỉ chạy trong máy ảo hoặc container bỏ đi được
```

Bộ script trước ngày 28/12/2026, gồm cả phần chạy bằng Docker, nằm trong lịch sử ở commit `5b164d4`.
