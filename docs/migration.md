# Di chuyển và sao lưu

Đợi job kết thúc, dừng runner và VM trước khi sao lưu. Dùng Hyper-V Move-VMStorage hoặc export/import theo hướng dẫn Microsoft. Giữ nguyên đường dẫn Windows runner nếu thay ổ; kiểm tra ACL, service và Machine PATH. Không chạy hai bản sao cùng identity. Nếu mất credentials, gỡ đăng ký cũ và đăng ký mới. Không xóa volume Docker tùy tiện. Kiểm tra Idle và chạy lại runner-tests sau di chuyển.
