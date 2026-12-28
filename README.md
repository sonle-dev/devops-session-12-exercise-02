# Bài tập 2: Tối ưu Timeout cho Proxy

* **Môn học:** [BE-105] DevOps
* **Session:** 12 - Hệ thống kiến thức Session 10, 11
* **Học viên:** sonledev

## 1. Nguyên nhân lỗi 504

Báo cáo cần khoảng 90 giây, nhưng Nginx mặc định chỉ chờ Backend 60 giây (`proxy_read_timeout 60s`). Hết 60 giây chưa nhận được gì, Nginx ngắt kết nối và trả `504 Gateway Time-out`, dù Spring Boot vẫn đang làm việc bình thường.

## 2. Cấu hình sau khi sửa

File [`api.example.com.conf`](api.example.com.conf):

```nginx
server {
    listen 80;
    server_name api.example.com;

    location /api/export/ {
        proxy_pass http://localhost:8080;

        proxy_connect_timeout 10s;
        proxy_send_timeout    120s;
        proxy_read_timeout    120s;

        proxy_set_header Host              $host;
        proxy_set_header X-Real-IP         $remote_addr;
        proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

Áp dụng: `sudo nginx -t && sudo systemctl reload nginx`

## 3. Ý nghĩa các thông số

| Chỉ thị | Mặc định | Đặt | Ý nghĩa |
| :--- | :--- | :--- | :--- |
| `proxy_read_timeout` | 60s | **120s** | Thời gian chờ tối đa giữa **hai lần nhận dữ liệu** từ Backend. Đây là chỉ thị sửa lỗi 504 trong bài |
| `proxy_send_timeout` | 60s | 120s | Thời gian chờ tối đa giữa hai lần gửi dữ liệu đến Backend. Có ích khi request có body lớn |
| `proxy_connect_timeout` | 60s | 10s | Thời gian chờ **mở kết nối** đến Backend |

* `proxy_read_timeout` không phải tổng thời gian của request. Nếu Backend cứ gửi dữ liệu đều đặn thì đồng hồ được tính lại từ đầu mỗi lần.
* `proxy_connect_timeout` **không cần** tăng lên 120 giây: Backend xử lý chậm vẫn nhận kết nối ngay. Để ngắn giúp phát hiện sớm khi Backend không phản hồi.
* Chỉ đặt trong `location /api/export/`. Nếu tăng cho toàn hệ thống, khi Backend bị treo thì mọi request đều giữ kết nối 2 phút, dễ làm cạn tài nguyên.

## 4. Lưu ý thêm

* Mỗi lớp trên đường đi đều có timeout riêng: trình duyệt hoặc thư viện gọi API, CDN, load balancer, Spring Boot. Lớp nào ngắn nhất sẽ ngắt trước.
* Với báo cáo rất lâu, cách bền hơn là xử lý nền: API trả về mã công việc ngay, người dùng hỏi trạng thái rồi tải file khi xong.

* Nếu `localhost` trên máy chủ ứng với cả IPv4 và IPv6, Nginx coi là hai Backend: hết thời gian chờ ở địa chỉ thứ nhất, nó gửi lại request `GET` sang địa chỉ thứ hai. Khi chạy thử trường hợp này, cấu hình cũ báo 504 sau 120 giây thay vì 60, và báo cáo bị yêu cầu xử lý hai lần. Viết `proxy_pass http://127.0.0.1:8080;` để tránh.

## 5. Kiểm tra

`./test.sh` dựng một Backend giả lập xử lý đúng 90 giây, gọi song song qua cấu hình cũ và cấu hình mới (mất khoảng 95 giây). Kết quả chạy thật: [`test-output.txt`](test-output.txt).

| Cấu hình | Kết quả |
| :--- | :--- |
| Cũ | HTTP 504 sau khoảng 60 giây |
| Mới | HTTP 200 sau khoảng 90 giây |

Backend là bản giả lập, không phải ứng dụng Spring Boot thật.
