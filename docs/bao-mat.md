# Bảo mật

Runner quản trị chạy bằng LocalSystem trên web server và có `sudo` trên Ubuntu, vì cài service cần quyền đó. **Ai đẩy được mã lên `main` của repo này thì điều khiển được cả hai máy**, kể cả trang đang chạy trên web server. Điều này gồm cả các ứng dụng GitHub có quyền ghi vào repo, như Claude.

- Repo luôn riêng tư, không thêm cộng tác viên, bật xác thực hai lớp cho tài khoản chủ repo.
- Điều kiện trong workflow chặn việc chạy nhầm, không chặn được người có quyền ghi, vì họ sửa được chính workflow.
- Khóa của mỗi tổ chức chỉ có quyền quản lý runner, không đọc được mã. Mỗi lượt chạy chỉ nhận khóa của tổ chức đã chọn. Token đăng ký xin lúc chạy, hết hạn sau 1 giờ và được che trong log.
- Khóa SSH nằm trên web server, chỉ SYSTEM và Administrators đọc được, không lưu trên GitHub.
- Muốn cắt ngay: dừng service `quan-tri` trên web server, thu hồi hai khóa trên GitHub, xóa `/etc/sudoers.d/runner-admin` trên Ubuntu.

Các runner trên cùng máy không cách ly với nhau: trên Ubuntu chúng dùng chung Docker Engine (nhóm `docker` tương đương root), trên Windows dùng chung NETWORK SERVICE. Runner `deploy` là LocalSystem và ở cấp tổ chức, nên mọi repo riêng tư trong tổ chức đều gọi được nhãn của nó. Không cho repo công khai dùng nhóm Default và không chạy pull request của người lạ.
