# StudyMate

Ứng dụng Flutter hỗ trợ sinh viên tìm bạn học phù hợp, lập nhóm, xem giờ rảnh chung, nhận gợi ý phòng và đặt phòng học trống.

## Mục lục

- [Bài toán](#bài-toán)
- [Tính năng](#tính-năng)
- [Công nghệ](#công-nghệ)
- [Kiến trúc](#kiến-trúc)
- [Yêu cầu môi trường](#yêu-cầu-môi-trường)
- [Cài đặt và chạy](#cài-đặt-và-chạy)
- [Cấu hình URL mock API](#cấu-hình-url-mock-api)
- [Tài khoản mẫu](#tài-khoản-mẫu)
- [Chạy kiểm thử](#chạy-kiểm-thử)
- [Quy trình Git](#quy-trình-git)
- [Thành viên và module](#thành-viên-và-module)
- [Tài liệu liên quan](#tài-liệu-liên-quan)

## Bài toán

Sinh viên thường tìm bạn học và phòng trống rời rạc qua mạng xã hội hoặc hỏi trực tiếp, dẫn đến mất thời gian, dễ đặt trùng phòng, khó thống nhất khung giờ rảnh và tình trạng đặt phòng nhưng không đến. StudyMate gom toàn bộ quy trình này vào một ứng dụng thống nhất từ khâu ghép đôi đến check-in phòng học.

## Tính năng

**Chức năng bắt buộc:**

1. **Tài khoản và hồ sơ**: đăng ký, đăng nhập, giữ phiên, hồ sơ học tập (khoa, lớp, trình độ, mục tiêu, môn đang học) và giờ rảnh theo 5 ca mỗi ngày.
2. **Tìm bạn và match score**: xếp hạng bạn học theo điểm 0–100 (môn chung, giờ rảnh chung, mục tiêu, trình độ), lọc theo môn, xem chi tiết điểm từng tiêu chí.
3. **Nhóm học**: tạo nhóm, mời thành viên, nhận/từ chối lời mời, rời nhóm, trưởng nhóm xóa thành viên, xem giờ rảnh chung của cả nhóm.
4. **Phòng và đặt phòng**: xem danh sách phòng, lịch trống theo ngày/ca, đặt phòng, hủy phòng, chống đặt trùng bằng transaction và unique index, lịch tuần; `MANAGER` thêm/sửa phòng và duyệt/từ chối yêu cầu.
5. **Gợi ý phòng**: xếp hạng phòng theo sức chứa, thiết bị và ca trống trùng giờ rảnh chung của nhóm.
6. **Thông báo trong ứng dụng**: thông báo lời mời nhóm, kết quả duyệt phòng, nhắc check-in và số lượng chưa đọc.
7. **Ghi chú buổi học**: tạo, xem, sửa, xóa ghi chú theo từng nhóm thông qua `NotesStorage`.

**Chức năng nâng cao:** 8. **Check-in và điểm uy tín**: check-in trong khoảng 15 phút trước đến 15 phút sau giờ bắt đầu ca; quá hạn chuyển `NO_SHOW`, trừ 10 điểm uy tín (dưới 50 điểm tạm khóa đặt phòng). 9. **Dashboard cho MANAGER**: thống kê tỷ lệ lấp đầy theo phòng, ca cao điểm, số yêu cầu chờ duyệt với biểu đồ cột vẽ bằng `Container`. 10. **Giao diện sáng và tối**: chuyển đổi và lưu lựa chọn chế độ hiển thị.

## Công nghệ

| Thành phần               | Công nghệ                                                             |
| ------------------------ | --------------------------------------------------------------------- |
| Ngôn ngữ, framework      | Dart, Flutter                                                         |
| Nền tảng chạy            | Chrome (Flutter Web)                                                  |
| Quản lý trạng thái       | `setState`, `ChangeNotifier` + `ListenableBuilder`, `provider`        |
| Điều hướng               | `Navigator`, `MaterialPageRoute`                                      |
| Mạng                     | `http`                                                                |
| Cơ sở dữ liệu            | `sqflite`, `path`, `sqflite_common_ffi_web`                           |
| Lưu trữ key-value & file | `shared_preferences`, `path_provider`, `dart:io` (conditional import) |
| Tiện ích                 | `intl`, `crypto`                                                      |
| Kiểm thử                 | `flutter_test`, `sqflite_common_ffi`                                  |

## Kiến trúc

Ứng dụng áp dụng mô hình **MVVM** theo hướng feature-first với luồng dữ liệu một chiều: `View -> ViewModel (ChangeNotifier) -> Repository -> Service`.

```text
lib/
├── core/                  # Theme, hằng số, cấu hình URL, SQLite helper, validator, widget chung
└── features/
    ├── auth/              # Đăng nhập, đăng ký, hồ sơ, giờ rảnh, giao diện sáng/tối
    ├── matching/          # Tìm bạn, match score (Strategy), giờ rảnh chung
    ├── group/             # Nhóm học, lời mời, ghi chú buổi học (NotesStorage)
    ├── notification/      # Thông báo trong ứng dụng
    ├── room/              # Phòng học, đặt phòng, duyệt, lịch tuần, check-in
    └── insight/           # Gợi ý phòng, dashboard thống kê cho MANAGER
```

## Yêu cầu môi trường

- **Flutter SDK**: Flutter 3.47.2 (stable), cả nhóm dùng cùng phiên bản này, không chạy flutter upgrade
- **IDE**: Visual Studio Code (kèm extension Flutter/Dart)
- **Trình duyệt**: Google Chrome

## Cài đặt và chạy

1. Clone repository về máy:
   ```bash
   git clone https://github.com/AnhKhoa06/studymate-flutter.git
   cd studymate_flutter
   ```
2. Cài đặt các thư viện phụ thuộc:
   ```bash
   flutter pub get
   ```
3. Khởi tạo file WebAssembly cho SQLite trên web (chỉ cần chạy nếu thư mục `web/` chưa có `sqflite_sw.js` và `sqlite3.wasm`):
   ```bash
   dart run sqflite_common_ffi_web:setup
   ```
4. Chạy ứng dụng trên Chrome:
   ```bash
   flutter run -d chrome
   ```

## Cấu hình URL mock API

Danh mục phòng và sinh viên mẫu được lưu tại `mock_api/db.json`. Đường dẫn raw GitHub URL được cấu hình trong `lib/core/`. Khi chạy lần đầu hoặc kéo để làm mới, ứng dụng gọi HTTP GET tới URL này và lưu vào SQLite (repository GitHub cần đặt ở chế độ Public).

## Tài khoản mẫu

Các tài khoản sinh viên và quản lý mẫu trong `mock_api/db.json` sử dụng chung mật khẩu mặc định phục vụ demo:

- **Mật khẩu mặc định**: `StudyMate@2026` _(chỉ dùng để demo nội bộ)_

| Vai trò | Họ và tên | Email |
|---|---|---|
| `MANAGER` | Nguyễn Quản Lý | `manager@studymate.edu.vn` |
| `STUDENT` | Lê Anh Khoa | `khoa.la@studymate.edu.vn` |
| `STUDENT` | Huỳnh Ngọc Khương | `khuong.hn@studymate.edu.vn` |
| `STUDENT` | Trần Ngọc Huy | `huy.tn@studymate.edu.vn` |
| `STUDENT` | Bùi Hoàng Lịch | `lich.bh@studymate.edu.vn` |
| `STUDENT` | Huỳnh Ngọc Khang | `khang.hn@studymate.edu.vn` |

## Chạy kiểm thử

Kiểm tra phân tích tĩnh và chạy toàn bộ bộ test (bao gồm unit test, repository test với `sqflite_common_ffi` và widget test):

```bash
flutter analyze
flutter test
```

## Quy trình Git

1. Tạo nhánh mới từ `main` theo quy ước `feature/<module>-<mo-ta>`.
2. Commit theo chuẩn `feat(module): ...`, `fix(module): ...`, `test: ...`, `docs: ...`.
3. Chạy `flutter analyze` và `flutter test` trước khi đẩy code.
4. Tạo pull request vào `main` và tự merge sau khi mọi kiểm tra đều đạt.

## Thành viên và module

| Module                 | Nội dung phụ trách                                                                   | Thành viên                |
| ---------------------- | ------------------------------------------------------------------------------------ | ------------------------- |
| 1. Nền tảng và bảo mật | Khung dự án, theme, điều hướng, SQLite web, đồng bộ JSON, tài khoản, hồ sơ, sáng/tối | Lê Anh Khoa (Nhóm trưởng) |
| 2. Matching            | Tìm bạn, match score (Strategy), giờ rảnh chung                                      | Huỳnh Ngọc Khương         |
| 3. Nhóm và thông báo   | Nhóm học, lời mời, thông báo, ghi chú buổi học (`NotesStorage`)                      | Trần Ngọc Huy             |
| 4. Phòng và đặt phòng  | Danh sách phòng, đặt/hủy, chống trùng, duyệt, lịch tuần, check-in, `NO_SHOW`         | Bùi Hoàng Lịch            |
| 5. Gợi ý và thống kê   | Gợi ý phòng cho nhóm, dashboard thống kê                                             | Huỳnh Ngọc Khang          |

## Tài liệu liên quan

- [Đề xuất hệ thống (PROPOSAL)](docs/PROPOSAL.md)
- [Hướng dẫn kỹ thuật cho AI Agent (AGENTS)](AGENTS.md)
- [Bảng phân công và theo dõi tiến độ (phan-cong)](phan-cong.md)
