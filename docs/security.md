# Bảo mật

Chỉ cấp Runner Group cho repository private đáng tin cậy, không chạy PR chưa kiểm tra. NETWORK SERVICE không phải sandbox; hai Windows runner chia sẻ hệ điều hành với Production. Hai Linux runner chia sẻ user và Docker Engine trong VM, không cách ly bảo mật với nhau.

Docker group/socket tương đương root. Không mount socket Production, không cấp sudo ALL, không chmod 777. Không mở inbound Internet, không lưu PAT quản trị trên runner. Token đăng ký/removal được nhập kín, xóa biến sau sử dụng; không log hoặc commit token. Binary runner vẫn cần truyền token cho config qua process arguments trong thời gian ngắn; chỉ quản trị viên đáng tin cậy được truy cập máy.

Bảo vệ credentials, workspace và backup. Program Files/tool binaries chỉ quản trị viên được sửa; tài khoản service cần đọc/chạy công cụ và ghi đúng workspace. Không tự tắt Defender, Smart App Control hoặc Memory Integrity.

Chặn lịch chạy mới trước stop/restart/uninstall và đợi job kết thúc. Kiểm tra GitHub busy có cửa sổ race, không thay thế draining. CLI đọc organization runners chỉ nằm trên máy quản trị với quyền tối thiểu cần thiết.

Label deploy không cấp quyền; probe chỉ đọc và kiểm thử deployment thực tế là hai bước riêng. Giữ quyền Production chưa xác minh ở trạng thái chưa nghiệm thu.
